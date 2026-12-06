"""Benchmark harness (see benchmarks/PROTOCOL.md). Runs on the HOST: it restarts the
Postgres container and drives dbt in its container through the docker CLI."""
import json
import platform
import subprocess
import time
from datetime import datetime, timezone
from pathlib import Path

from warehouse_etl import db
from warehouse_etl.benchmark import complexity, stats
from warehouse_etl.benchmark.queries import build_queries
from warehouse_etl.loader import raw_cdc
from warehouse_etl.tests import runner as test_runner
from warehouse_etl.transform import dag


PROJECT_ROOT = Path(__file__).resolve().parents[3]
COMPOSE = ["docker", "compose", "-f", str(PROJECT_ROOT / "docker-compose.lite.yml")]
PG_CONTAINER = "warehouse-lite-postgres-dw"
CONTAINERS = (PG_CONTAINER, "warehouse-lite-python-etl", "warehouse-lite-dbt")
ARCHITECTURES = ("inmon", "kimball", "data_vault")
PYTHON_SCHEMAS = {
    "staging": "staging",
    "edw_3nf": "inmon",
    "marts_inmon": "inmon",
    "marts_kimball": "kimball",
    "raw_vault": "data_vault",
    "business_vault": "data_vault",
}
DBT_SCHEMAS = {f"dbt_{name}": arch for name, arch in PYTHON_SCHEMAS.items()}
TRACKS = {
    "python": {"schemas": PYTHON_SCHEMAS, "edw": "edw_3nf", "kim": "marts_kimball", "bv": "business_vault"},
    "dbt": {"schemas": DBT_SCHEMAS, "edw": "dbt_edw_3nf", "kim": "dbt_marts_kimball", "bv": "dbt_business_vault"},
}
DBT_RUN = ["dbt", "build", "--exclude", "resource_type:test"]
DBT_ARCH_DIRS = {"staging": "staging", "inmon": "inmon", "kimball": "kimball", "data_vault": "data_vault"}


# ---------- helpers ----------

def sh(args: list[str], cwd: Path = PROJECT_ROOT) -> str:
    done = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if done.returncode != 0:
        raise RuntimeError(f"command failed ({done.returncode}): {' '.join(args)}\n{done.stdout[-1500:]}\n{done.stderr[-1500:]}")
    return done.stdout


def restart_postgres(cfg: dict) -> None:
    sh(["docker", "restart", PG_CONTAINER])
    for _ in range(90):
        try:
            db.connect(cfg["warehouse"]).close()
            return
        except RuntimeError:
            time.sleep(1)
    raise RuntimeError("Postgres did not come back after restart")


def arch_of_python_node(name: str) -> str:
    return {"staging": "staging", "inmon": "inmon", "kimball": "kimball", "dv": "data_vault"}[name.split(".")[0]]


def arch_of_dbt_path(original_file_path: str) -> str:
    parts = Path(original_file_path).parts
    if parts[0] == "snapshots":
        return "kimball"
    return DBT_ARCH_DIRS[parts[1]]


def reset(cfg: dict) -> None:
    from warehouse_etl import cli

    cli._cmd_reset_warehouse(cfg)
    conn = db.connect(cfg["warehouse"])
    try:
        for schema in DBT_SCHEMAS:
            db.query(conn, f"DROP SCHEMA IF EXISTS {db.quote_ident(schema)} CASCADE;")
    finally:
        conn.close()


def python_build(cfg: dict) -> dict:
    from warehouse_etl import cli

    conn = db.connect(cfg["warehouse"])
    try:
        results = dag.run_dag(conn, cli._build_all_nodes())
    finally:
        conn.close()
    return stats.sum_by_arch([(arch_of_python_node(r["name"]), r["duration_ms"]) for r in results])


def dbt_build() -> dict:
    sh(COMPOSE + ["exec", "-T", "dbt"] + DBT_RUN)
    target = PROJECT_ROOT / "dbt_warehouse" / "target"
    nodes = json.loads((target / "manifest.json").read_text(encoding="utf-8"))["nodes"]
    runs = json.loads((target / "run_results.json").read_text(encoding="utf-8"))["results"]
    items = [
        (arch_of_dbt_path(nodes[r["unique_id"]]["original_file_path"]), r["execution_time"] * 1000.0)
        for r in runs
    ]
    return stats.sum_by_arch(items)


def build(engine: str, cfg: dict) -> dict:
    return python_build(cfg) if engine == "python" else dbt_build()


def table_counts(conn, schemas) -> dict[str, int]:
    rows = db.query(
        conn,
        """
        SELECT n.nspname || '.' || c.relname AS name,
               (xpath('/row/c/text()', query_to_xml(
                  format('select count(*) as c from %%I.%%I', n.nspname, c.relname), false, true, '')))[1]::text::bigint AS rows
        FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = ANY(%s) AND c.relkind IN ('r', 'p')
        ORDER BY 1
        """,
        (list(schemas),),
    )
    return {r["name"]: r["rows"] for r in rows}


def fingerprint(cfg: dict) -> dict:
    conn = db.connect(cfg["warehouse"])
    try:
        row = db.query(
            conn,
            """
            SELECT COUNT(*)::BIGINT AS rows,
                   COALESCE(SUM(hashtextextended(
                     kafka_topic || '|' || kafka_offset || '|' || COALESCE(op, '') || '|' ||
                     COALESCE(ts_ms::TEXT, '') || '|' || COALESCE(payload::TEXT, ''), 0)::NUMERIC), 0)::TEXT AS checksum
            FROM raw_cdc.cdc_events
            """,
        )[0]
    finally:
        conn.close()
    return {"rows": row["rows"], "checksum": row["checksum"]}


# ---------- gates ----------

def gate_engine(engine: str, cfg: dict) -> dict:
    schemas = TRACKS[engine]["schemas"]
    conn = db.connect(cfg["warehouse"])
    try:
        build(engine, cfg)
        first = table_counts(conn, schemas)
        build(engine, cfg)
        second = table_counts(conn, schemas)
        parity = test_runner.run(conn) if engine == "python" else None
    finally:
        conn.close()
    if engine == "dbt":
        sh(COMPOSE + ["exec", "-T", "dbt", "dbt", "test"])  # includes the python-vs-dbt KPI test
    return {
        "idempotent": first == second,
        "tables_compared": len(first),
        "kpi_failures": parity["failures"] if parity else [],
        "kpis": parity["kpis"] if parity else None,
        "assertions": f"{parity['passed']}/{parity['total_assertions']}" if parity else "dbt test passed",
    }


def run_gates(cfg: dict, engines: list[str], seed: int) -> dict:
    print("[benchmark] gates: reset, load, build both engines, test, idempotency")
    reset(cfg)
    raw_cdc.run(cfg, "all", seed)
    gates = {"input": fingerprint(cfg)}
    for engine in ("python", "dbt"):
        if engine in engines:
            gates[engine] = gate_engine(engine, cfg)
            ok = gates[engine]["idempotent"] and not gates[engine]["kpi_failures"]
            print(f"  gate {engine}: idempotent={gates[engine]['idempotent']} {gates[engine]['assertions']}")
            if not ok:
                raise SystemExit(f"[benchmark] gate failed for {engine}; no timings written")
    return gates


# ---------- build samples ----------

UPDATE_DELETE_SQL = {
    "python": {
        "inmon": "SELECT (SELECT COUNT(*) FROM edw_3nf.orders) AS orders_rows, (SELECT COUNT(*) FROM edw_3nf.orders WHERE is_deleted) AS orders_soft_deleted, (SELECT COUNT(*) FROM edw_3nf.lineitem WHERE is_deleted) AS lineitem_soft_deleted, (SELECT COUNT(*) FROM edw_3nf.customer) AS customer_rows",
        "kimball": "SELECT (SELECT COUNT(*) FROM marts_kimball.dim_customer) AS dim_customer_rows, (SELECT COUNT(*) FROM marts_kimball.dim_customer WHERE is_current) AS dim_customer_current, (SELECT COUNT(*) FROM marts_kimball.dim_supplier) AS dim_supplier_rows, (SELECT COUNT(*) FROM marts_kimball.dim_part) AS dim_part_rows, (SELECT COUNT(*) FROM marts_kimball.fact_lineitem) AS fact_lineitem_rows",
        "data_vault": "SELECT (SELECT COUNT(*) FROM raw_vault.sat_customer) AS sat_customer_rows, (SELECT COUNT(*) FROM raw_vault.sat_supplier) AS sat_supplier_rows, (SELECT COUNT(*) FROM raw_vault.sat_part) AS sat_part_rows, (SELECT COUNT(*) FROM raw_vault.sat_orders) AS sat_orders_rows, (SELECT COUNT(*) FROM raw_vault.sat_orders WHERE is_deleted) AS sat_orders_deleted_rows, (SELECT COUNT(*) FROM raw_vault.sat_lineitem WHERE is_deleted) AS sat_lineitem_deleted_rows",
    },
    "dbt": {
        "inmon": "SELECT (SELECT COUNT(*) FROM dbt_edw_3nf.edw_orders) AS orders_rows, (SELECT COUNT(*) FROM dbt_edw_3nf.edw_orders WHERE is_deleted) AS orders_soft_deleted, (SELECT COUNT(*) FROM dbt_edw_3nf.edw_lineitem WHERE is_deleted) AS lineitem_soft_deleted, (SELECT COUNT(*) FROM dbt_edw_3nf.edw_customer) AS customer_rows",
        "kimball": "SELECT (SELECT COUNT(*) FROM dbt_marts_kimball.dim_customer) AS dim_customer_rows, (SELECT COUNT(*) FROM dbt_marts_kimball.dim_customer WHERE is_current) AS dim_customer_current, (SELECT COUNT(*) FROM dbt_marts_kimball.dim_supplier) AS dim_supplier_rows, (SELECT COUNT(*) FROM dbt_marts_kimball.dim_part) AS dim_part_rows, (SELECT COUNT(*) FROM dbt_marts_kimball.fact_lineitem) AS fact_lineitem_rows",
        "data_vault": "SELECT (SELECT COUNT(*) FROM dbt_raw_vault.sat_customer) AS sat_customer_rows, (SELECT COUNT(*) FROM dbt_raw_vault.sat_supplier) AS sat_supplier_rows, (SELECT COUNT(*) FROM dbt_raw_vault.sat_part) AS sat_part_rows, (SELECT COUNT(*) FROM dbt_raw_vault.sat_orders) AS sat_orders_rows, (SELECT COUNT(*) FROM dbt_raw_vault.sat_orders WHERE is_deleted) AS sat_orders_deleted_rows, (SELECT COUNT(*) FROM dbt_raw_vault.sat_lineitem WHERE is_deleted) AS sat_lineitem_deleted_rows",
    },
}


def update_delete_state(cfg: dict, engine: str) -> dict:
    conn = db.connect(cfg["warehouse"])
    try:
        return {a: dict(db.query(conn, sql)[0]) for a, sql in UPDATE_DELETE_SQL[engine].items()}
    finally:
        conn.close()


def build_samples(engine: str, cfg: dict, warm: int, seed: int) -> dict:
    """Sample = reset, snapshot, timed full build, mutate, timed incremental build, timed rebuild."""
    full, incr, rebuild, before_after = [], [], [], None
    for i in range(1 + warm):
        label = "cold" if i == 0 else f"warm {i}/{warm}"
        if i == 0:
            restart_postgres(cfg)
        reset(cfg)
        raw_cdc.run(cfg, "snapshot", seed)
        full.append(build(engine, cfg))
        before = update_delete_state(cfg, engine)
        raw_cdc.run(cfg, "mutate", seed)
        incr.append(build(engine, cfg))
        after = update_delete_state(cfg, engine)
        before_after = {"before_mutate": before, "after_mutate": after}
        rebuild.append(build(engine, cfg))
        print(
            f"  [{engine} {label}] full={full[-1]['total_ms']:.0f} ms "
            f"incremental={incr[-1]['total_ms']:.0f} ms rebuild={rebuild[-1]['total_ms']:.0f} ms"
        )
    return {
        "full_load": stats.summarize_timings(full),
        "incremental": stats.summarize_timings(incr),
        "idempotent_rebuild": stats.summarize_timings(rebuild),
        "update_delete": before_after,
    }


# ---------- queries / storage / complexity ----------

def explain_exec(conn, sql: str) -> dict:
    doc = db.query(conn, f"EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) {sql}")[0]["QUERY PLAN"][0]
    plan = doc["Plan"]
    return {
        "exec_ms": float(doc.get("Execution Time") or 0),
        "plan_ms": float(doc.get("Planning Time") or 0),
        "shared_hit": float(plan.get("Shared Hit Blocks") or 0),
        "shared_read": float(plan.get("Shared Read Blocks") or 0),
    }


def measure_queries(cfg: dict, engine: str, warm: int) -> dict:
    track = TRACKS[engine]
    queries = build_queries(track["edw"], track["kim"], track["bv"])
    restart_postgres(cfg)
    conn = db.connect(cfg["warehouse"])
    try:
        cold, samples, rows = {}, {}, {}
        for q in queries:
            for a in ARCHITECTURES:
                key = (q["id"], a)
                cold[key] = explain_exec(conn, q["sqls"][a])
                rows[key] = len(db.query(conn, q["sqls"][a]))
                samples[key] = []
        for _ in range(warm):
            for q in queries:
                for a in ARCHITECTURES:
                    samples[(q["id"], a)].append(explain_exec(conn, q["sqls"][a])["exec_ms"])
        result = []
        for q in queries:
            archs = {
                a: {
                    "cold": cold[(q["id"], a)],
                    "warm_exec_ms": stats.summarize(samples[(q["id"], a)]),
                    "row_count": rows[(q["id"], a)],
                }
                for a in ARCHITECTURES
            }
            result.append({
                "id": q["id"],
                "name": q["name"],
                "rows_match": len({v["row_count"] for v in archs.values()}) == 1,
                "architectures": archs,
            })
        slowest = sorted(
            ((s["warm_exec_ms"]["median"], q["id"], a) for q in result for a, s in q["architectures"].items()),
            reverse=True,
        )[:3]
        sql_of = {q["id"]: q["sqls"] for q in queries}
        plans = [
            {
                "query": qid,
                "architecture": a,
                "median_ms": med,
                "plan": "\n".join(
                    r["QUERY PLAN"]
                    for r in db.query(conn, f"EXPLAIN (ANALYZE, BUFFERS) {sql_of[qid][a]}")
                ),
            }
            for med, qid, a in slowest
        ]
    finally:
        conn.close()
    return {"queries": result, "slowest_plans": plans}


STORAGE_SQL = """
    SELECT n.nspname AS schema_name, c.relname AS table_name,
           pg_table_size(c.oid)::BIGINT AS table_bytes,
           pg_indexes_size(c.oid)::BIGINT AS index_bytes,
           (xpath('/row/c/text()', query_to_xml(
              format('select count(*) as c from %%I.%%I', n.nspname, c.relname), false, true, '')))[1]::text::bigint AS rows
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = ANY(%s) AND c.relkind IN ('r', 'p')
    ORDER BY 1, 2
"""


def measure_storage(cfg: dict, engine: str) -> dict:
    schemas = TRACKS[engine]["schemas"]
    conn = db.connect(cfg["warehouse"])
    try:
        tables = [dict(r) for r in db.query(conn, STORAGE_SQL, (list(schemas),))]
        views = db.query(
            conn,
            "SELECT n.nspname AS schema_name, COUNT(*)::INT AS views FROM pg_class c "
            "JOIN pg_namespace n ON n.oid = c.relnamespace "
            "WHERE n.nspname = ANY(%s) AND c.relkind = 'v' GROUP BY 1",
            (list(schemas),),
        )
        raw = db.query(conn, "SELECT pg_total_relation_size('raw_cdc.cdc_events')::BIGINT AS b")[0]["b"]
    finally:
        conn.close()
    view_count = {v["schema_name"]: v["views"] for v in views}
    per_arch: dict[str, dict] = {}
    for schema, arch in schemas.items():
        agg = per_arch.setdefault(arch, {"tables": 0, "views": 0, "rows": 0, "table_bytes": 0, "index_bytes": 0})
        agg["views"] += view_count.get(schema, 0)
        for t in tables:
            if t["schema_name"] == schema:
                agg["tables"] += 1
                agg["rows"] += t["rows"]
                agg["table_bytes"] += t["table_bytes"]
                agg["index_bytes"] += t["index_bytes"]
    return {"per_architecture": per_arch, "tables": tables, "raw_cdc_total_bytes": raw}


def measure_complexity() -> dict:
    from warehouse_etl import cli

    nodes: dict[str, int] = {}
    for node in cli._build_all_nodes():
        arch = arch_of_python_node(node["name"])
        nodes[arch] = nodes.get(arch, 0) + 1
    target = PROJECT_ROOT / "dbt_warehouse" / "target" / "manifest.json"
    dbt_models: dict[str, int] = {}
    if target.is_file():
        for node in json.loads(target.read_text(encoding="utf-8"))["nodes"].values():
            if node["resource_type"] in ("model", "snapshot"):
                arch = arch_of_dbt_path(node["original_file_path"])
                dbt_models[arch] = dbt_models.get(arch, 0) + 1
    return {
        "python": {"dag_nodes": nodes, "loc": complexity.python_loc(PROJECT_ROOT)},
        "dbt": {"models_and_snapshots": dbt_models, "loc": complexity.dbt_loc(PROJECT_ROOT)},
    }


# ---------- metadata ----------

def collect_meta(cfg: dict, warm: int, query_runs: int, seed: int) -> dict:
    info = json.loads(sh(["docker", "info", "--format", "{{json .}}"]))
    limits = {}
    for name in CONTAINERS:
        host = json.loads(sh(["docker", "inspect", "--format", "{{json .HostConfig}}", name]))
        limits[name] = {"memory_bytes": host["Memory"], "cpus": host["NanoCpus"] / 1e9}
    conn = db.connect(cfg["warehouse"])
    try:
        pg_version = db.query(conn, "SELECT version() AS v")[0]["v"]
    finally:
        conn.close()
    try:
        power = subprocess.run(["powercfg", "/getactivescheme"], capture_output=True, text=True).stdout.strip()
    except OSError:
        power = None
    return {
        "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "git_sha": sh(["git", "rev-parse", "HEAD"]).strip(),
        "git_dirty": bool(sh(["git", "status", "--porcelain"]).strip()),
        "scale_mode": cfg["tpch"]["scale_mode"],
        "seed": seed,
        "warm_samples": warm,
        "query_warm_samples": query_runs,
        "host": {"platform": platform.platform(), "python": platform.python_version(), "power_plan": power},
        "docker": {
            "server_version": info["ServerVersion"],
            "ncpu": info["NCPU"],
            "mem_total_bytes": info["MemTotal"],
            "other_running_containers": [c for c in sh(["docker", "ps", "--format", "{{.Names}}"]).split() if c not in CONTAINERS],
        },
        "container_limits": limits,
        "postgres": pg_version,
    }


# ---------- entry point ----------

def run(cfg: dict, warm: int = 5, query_runs: int = 10, seed: int | None = None,
        skip_dbt: bool = False, confirm_reset: bool = False) -> dict:
    if not confirm_reset:
        raise SystemExit("[benchmark] resets drop warehouse and dbt_* schemas; re-run with --confirm-reset")
    if warm < 5:
        raise SystemExit("[benchmark] protocol requires at least 5 warm samples")
    seed = cfg["tpch"]["seed"] if seed is None else seed
    engines = ["python"] + ([] if skip_dbt else ["dbt"])
    meta = collect_meta(cfg, warm, query_runs, seed)
    if meta["docker"]["other_running_containers"]:
        print(f"[benchmark] WARNING: other containers running: {meta['docker']['other_running_containers']}")

    gates = run_gates(cfg, engines, seed)
    result: dict = {"meta": meta, "gates": gates, "engines": {}}
    for engine in engines:
        print(f"\n=== engine: {engine} ===")
        data = build_samples(engine, cfg, warm, seed)
        data["storage"] = measure_storage(cfg, engine)
        data.update(measure_queries(cfg, engine, query_runs))
        result["engines"][engine] = data
    result["complexity"] = measure_complexity()

    out = PROJECT_ROOT / "benchmarks" / "results" / (
        f"{meta['generated_at'].replace(':', '')}-{meta['scale_mode']}-seed{seed}.json"
    )
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=2, default=str), encoding="utf-8")
    print(f"\n[benchmark] wrote {out}")
    return result
