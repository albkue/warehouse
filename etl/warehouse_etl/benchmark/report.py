"""Render benchmarks/BENCHMARK_REPORT.md from a results JSON. Every number comes from the JSON."""
import json
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[3]
ARCHS = ("staging", "inmon", "kimball", "data_vault")
QUERY_ARCHS = ("inmon", "kimball", "data_vault")


def table(headers: list[str], rows: list[list]) -> str:
    lines = ["| " + " | ".join(headers) + " |", "|" + "|".join("---" for _ in headers) + "|"]
    lines += ["| " + " | ".join(str(c) for c in row) + " |" for row in rows]
    return "\n".join(lines)


def ms(v) -> str:
    return "-" if v is None else f"{v:,.1f}"


def mb(v) -> str:
    return f"{v / 1024 / 1024:,.1f}"


def build_section(result: dict, key: str, title: str) -> str:
    rows = []
    for engine, data in result["engines"].items():
        t = data[key]
        warm = t["warm_by_arch"]
        for arch in ARCHS:
            if arch in warm:
                rows.append([engine, arch, ms(t["cold"]["by_arch"].get(arch)), ms(warm[arch]["median"]), ms(warm[arch]["p95"])])
        total = t["warm_total_ms"]
        rows.append([engine, "**total**", ms(t["cold"]["total_ms"]), ms(total["median"]), ms(total["p95"])])
    n = next(iter(result["engines"].values()))[key]["warm_total_ms"]["n"]
    return f"### {title}\n\nTimes in ms. Warm n={n} (p95 of n=5 equals the max).\n\n" + table(
        ["engine", "architecture", "cold", "warm median", "warm p95"], rows
    )


def query_section(result: dict) -> str:
    out = ["## Query latency (ms, EXPLAIN ANALYZE execution time)\n"]
    for engine, data in result["engines"].items():
        n = data["queries"][0]["architectures"]["inmon"]["warm_exec_ms"]["n"]
        rows = []
        for q in data["queries"]:
            row = [f"{q['id']} {q['name']}"]
            for a in QUERY_ARCHS:
                s = q["architectures"][a]
                row.append(f"{ms(s['cold']['exec_ms'])} / {ms(s['warm_exec_ms']['median'])} / {ms(s['warm_exec_ms']['p95'])}")
            row.append("yes" if q["rows_match"] else "**NO**")
            rows.append(row)
        out.append(f"### {engine}\n\nCell = cold / warm median / warm p95 (warm n={n}).\n")
        out.append(table(["query", "inmon", "kimball", "data_vault", "row counts match"], rows))
        out.append("")
    return "\n".join(out)


def storage_section(result: dict) -> str:
    out = ["## Storage (MB, from pg_table_size / pg_indexes_size; rows are exact counts)\n"]
    for engine, data in result["engines"].items():
        rows = [
            [a, v["tables"], v["views"], f"{v['rows']:,}", mb(v["table_bytes"]), mb(v["index_bytes"]), mb(v["table_bytes"] + v["index_bytes"])]
            for a, v in data["storage"]["per_architecture"].items()
        ]
        out.append(f"### {engine}\n")
        out.append(table(["architecture", "tables", "views", "rows", "table MB", "index MB", "total MB"], rows))
        out.append(f"\nraw_cdc.cdc_events total: {mb(data['storage']['raw_cdc_total_bytes'])} MB\n")
    return "\n".join(out)


def update_delete_section(result: dict) -> str:
    out = ["## Update and delete handling (row counts before and after the mutate batch)\n"]
    for engine, data in result["engines"].items():
        ud = data["update_delete"]
        rows = []
        for arch, after in ud["after_mutate"].items():
            for metric, value in after.items():
                before = ud["before_mutate"][arch][metric]
                rows.append([arch, metric, f"{before:,}", f"{value:,}", f"{value - before:+,}"])
        out.append(f"### {engine}\n")
        out.append(table(["architecture", "metric", "before", "after", "delta"], rows))
        out.append("")
    return "\n".join(out)


def complexity_section(result: dict) -> str:
    c = result["complexity"]
    rows = []
    for arch in ARCHS + ("shared_engine",):
        py = c["python"]
        dbt = c["dbt"]
        rows.append([
            arch,
            py["dag_nodes"].get(arch, "-"),
            py["loc"].get(arch, "-"),
            dbt["models_and_snapshots"].get(arch, "-"),
            dbt["loc"][arch]["sql"],
            dbt["loc"][arch]["yml"],
        ])
    return "## Complexity (non-blank lines; models counted from the real DAG / dbt manifest)\n\n" + table(
        ["architecture", "python DAG nodes", "python LOC", "dbt models+snapshots", "dbt SQL LOC", "dbt YAML LOC"], rows
    )


def comparison_section(result: dict) -> str:
    engines = result["engines"]
    if "dbt" not in engines:
        return ""
    rows = []
    for key, label in (("full_load", "full load"), ("incremental", "incremental"), ("idempotent_rebuild", "idempotent rebuild")):
        py, dbt = (engines[e][key]["warm_total_ms"]["median"] for e in ("python", "dbt"))
        rows.append([label, ms(py), ms(dbt), f"{dbt / py:.2f}x" if py else "-"])
    return "## Python ETL vs dbt (warm median of total DAG time, ms)\n\n" + table(
        ["step", "python", "dbt", "dbt / python"], rows
    )


def render(result: dict) -> str:
    m = result["meta"]
    gates = result["gates"]
    limits = "; ".join(
        f"{k}: {v['memory_bytes'] / 1024**3:.1f} GiB, {v['cpus']:g} CPU" for k, v in m["container_limits"].items()
    )
    parts = [
        "# Benchmark report",
        f"Generated from a results JSON ({m['generated_at']}) by `warehouse-etl benchmark-report`. Protocol: `PROTOCOL.md`. "
        "Results are relative, not absolute: synthetic offsets, one laptop.",
        "## Run metadata\n\n" + table(
            ["field", "value"],
            [
                ["scale mode", m["scale_mode"]],
                ["seed", m["seed"]],
                ["warm samples (builds / queries)", f"{m['warm_samples']} / {m['query_warm_samples']}"],
                ["git SHA", f"{m['git_sha'][:12]}{' (dirty tree)' if m['git_dirty'] else ''}"],
                ["host", m["host"]["platform"]],
                ["power plan", m["host"]["power_plan"]],
                ["Docker", f"{m['docker']['server_version']}, {m['docker']['ncpu']} CPUs, {m['docker']['mem_total_bytes'] / 1024**3:.1f} GiB"],
                ["container limits", limits],
                ["other containers running", ", ".join(m["docker"]["other_running_containers"]) or "none"],
                ["PostgreSQL", m["postgres"]],
                ["input fingerprint", f"{gates['input']['rows']:,} raw_cdc rows, checksum {gates['input']['checksum']}"],
            ],
        ),
        "## Gates (passed before timing)\n\n" + table(
            ["engine", "idempotent build", "result"],
            [[e, g["idempotent"], g["assertions"]] for e, g in gates.items() if e != "input"],
        ),
        "## Build time\n\n" + "\n\n".join(
            build_section(result, k, t)
            for k, t in (
                ("full_load", "Full load"),
                ("incremental", "Incremental (after mutate)"),
                ("idempotent_rebuild", "Idempotent rebuild (unchanged input)"),
            )
        ),
        comparison_section(result),
        query_section(result),
        storage_section(result),
        update_delete_section(result),
        complexity_section(result),
    ]
    plans = ["## EXPLAIN (ANALYZE, BUFFERS) of the slowest queries\n"]
    for engine, data in result["engines"].items():
        for p in data["slowest_plans"]:
            plans.append(
                f"### {engine} {p['query']} on {p['architecture']} (warm median {ms(p['median_ms'])} ms)\n\n```\n{p['plan']}\n```\n"
            )
    parts.append("\n".join(plans))
    return "\n\n".join(p for p in parts if p) + "\n"


def latest_results(results_dir: Path | None = None) -> Path:
    results_dir = results_dir or PROJECT_ROOT / "benchmarks" / "results"
    files = sorted(p for p in results_dir.glob("*.json") if not p.name.startswith("historical"))
    if not files:
        raise SystemExit(f"no results JSON in {results_dir}")
    return files[-1]


def run(path: str | None = None) -> Path:
    source = Path(path) if path else latest_results()
    out = PROJECT_ROOT / "benchmarks" / "BENCHMARK_REPORT.md"
    out.write_text(render(json.loads(source.read_text(encoding="utf-8"))), encoding="utf-8")
    print(f"[benchmark-report] {source.name} -> {out}")
    return out
