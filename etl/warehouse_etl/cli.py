import argparse
import sys
from pathlib import Path

from warehouse_etl import config, db
from warehouse_etl.benchmark import report as benchmark_report
from warehouse_etl.benchmark import runner as benchmark_runner
from warehouse_etl.ingest import consumer
from warehouse_etl.loader import mutator, raw_cdc, tpch_loader
from warehouse_etl.models import data_vault, inmon, kimball, staging
from warehouse_etl.seeds import tpch_seed
from warehouse_etl.tests import runner as test_runner
from warehouse_etl.transform import dag


PROJECT_ROOT = Path(__file__).resolve().parents[2]


def _print_kpis(kpis: list[dict]) -> None:
    print("\n--- Cross-Architecture TPC-H KPI Parity ---")
    for row in kpis:
        print(
            f"{row['architecture']:<11} | "
            f"orders={str(row['active_order_count']):<6} "
            f"lines={str(row['active_lineitem_count']):<6} "
            f"gross={str(row['gross_extended_price']):<12} "
            f"disc_rev={str(row['discounted_revenue']):<14} "
            f"net_tax={str(row['net_taxed_charge']):<14} "
            f"supply_cost={str(row['total_supply_cost']):<12} "
            f"cust={str(row['active_customer_count']):<5} "
            f"supp={str(row['active_supplier_count']):<5}"
        )


def _build_all_nodes() -> list[dict]:
    return (
        staging.dag_nodes()
        + inmon.dag_nodes()
        + kimball.dag_nodes()
        + data_vault.dag_nodes()
    )


def _cmd_seed(cfg: dict) -> None:
    conn = db.connect(cfg["warehouse"])
    try:
        result, duration_ms = db.measure_ms(lambda: tpch_seed.run(conn))
    finally:
        conn.close()
    print(
        f"[seed] generated={result['total_generated']} "
        f"inserted={result['inserted']} ({duration_ms:.1f} ms)"
    )


def _cmd_build(cfg: dict) -> None:
    conn = db.connect(cfg["warehouse"])
    try:
        results, duration_ms = db.measure_ms(
            lambda: dag.run_dag(conn, _build_all_nodes())
        )
        bi_sql_path = PROJECT_ROOT / "bi" / "powerbi_semantic_views.sql"
        if bi_sql_path.is_file():
            db.query(conn, bi_sql_path.read_text(encoding="utf-8"))
    finally:
        conn.close()
    print(
        f"[build] executed {len(results)} DAG nodes in {duration_ms:.1f} ms:"
    )
    for result in results:
        details = result["details"]
        details_text = ", ".join(
            f"{key}={value}" for key, value in details.items()
        ) if isinstance(details, dict) else ""
        print(
            f"  - {result['name']:<34} "
            f"{result['duration_ms']:7.1f} ms ({details_text})"
        )


def _cmd_test(cfg: dict) -> None:
    conn = db.connect(cfg["warehouse"])
    try:
        result, duration_ms = db.measure_ms(lambda: test_runner.run(conn))
    finally:
        conn.close()
    _print_kpis(result["kpis"])
    print(
        f"\n[test] {result['passed']}/{result['total_assertions']} "
        f"assertions passed ({duration_ms:.1f} ms)"
    )
    if result["failures"]:
        for failure in result["failures"]:
            print(f"FAIL: {failure}", file=sys.stderr)
        raise SystemExit(1)


def _cmd_reset_warehouse(cfg: dict) -> None:
    schemas = (
        "raw_cdc",
        "staging",
        "edw_3nf",
        "marts_inmon",
        "marts_kimball",
        "raw_vault",
        "business_vault",
        "bi",
    )
    conn = db.connect(cfg["warehouse"])
    try:
        for schema in schemas:
            db.query(
                conn,
                f"DROP SCHEMA IF EXISTS {db.quote_ident(schema)} CASCADE;",
            )
        init_path = PROJECT_ROOT / "infra" / "postgres-warehouse" / "01_init.sql"
        if init_path.is_file():
            db.query(conn, init_path.read_text(encoding="utf-8"))
    finally:
        conn.close()
    print("[reset-warehouse] recreated warehouse schemas and raw_cdc.cdc_events")


def _cmd_load_raw_cdc(cfg: dict, args: list[str]) -> None:
    parser = argparse.ArgumentParser(prog="warehouse-etl load-raw-cdc")
    parser.add_argument("--phase", choices=("snapshot", "mutate", "all"), default="all")
    parser.add_argument("--seed", type=int, default=None)
    opts = parser.parse_args(args)
    raw_cdc.run(cfg, opts.phase, opts.seed)


def _cmd_benchmark(cfg: dict, args: list[str]) -> None:
    parser = argparse.ArgumentParser(prog="warehouse-etl benchmark")
    parser.add_argument("--confirm-reset", action="store_true", help="allow dropping warehouse and dbt_* schemas")
    parser.add_argument("--scale", choices=("dev", "full"), default=None)
    parser.add_argument("--warm", type=int, default=5)
    parser.add_argument("--query-runs", type=int, default=10)
    parser.add_argument("--seed", type=int, default=None)
    parser.add_argument("--skip-dbt", action="store_true")
    opts = parser.parse_args(args)
    if opts.scale:
        cfg["tpch"]["scale_mode"] = opts.scale
    benchmark_runner.run(
        cfg, opts.warm, opts.query_runs, opts.seed, opts.skip_dbt, opts.confirm_reset
    )


def usage() -> str:
    return """Usage: python -m warehouse_etl.cli <command>
Commands:
  seed             Load Phase 1 static TPC-H raw_cdc slice
  build            Execute full Python SQL DAG (staging -> inmon -> kimball -> data_vault)
  transform        Alias for build
  test             Run schema integrity & cross-architecture KPI parity tests
  reset-warehouse  Drop & recreate warehouse schemas cleanly
  load-tpch        [Phase 2] Load aleaugustoplus/tpch-data into Source PostgreSQL
  mutate           [Phase 2] Emit RF1/RF2/SCD2 CDC mutations on Source PostgreSQL
  load-raw-cdc     [LITE] Write seeded synthetic CDC events into raw_cdc without Kafka
                   (--phase snapshot|mutate|all, --seed N)
  ingest           [Phase 3] Consume Kafka CDC micro-batches into raw_cdc
  benchmark        Run the benchmark protocol on the HOST (benchmarks/PROTOCOL.md);
                   needs --confirm-reset; optional --scale --warm --query-runs --seed --skip-dbt
  benchmark-report Render benchmarks/BENCHMARK_REPORT.md from the latest results JSON
  run              [Phase 3] Execute ingest -> build -> test
"""


def main(argv: list[str] | None = None) -> None:
    args = sys.argv[1:] if argv is None else argv
    if not args:
        print(usage())
        raise SystemExit(1)
    command = args[0]
    cfg = config.load()
    if command == "seed":
        _cmd_seed(cfg)
    elif command in ("build", "transform", "snapshot"):
        _cmd_build(cfg)
    elif command == "test":
        _cmd_test(cfg)
    elif command == "reset-warehouse":
        _cmd_reset_warehouse(cfg)
    elif command == "load-tpch":
        tpch_loader.run(cfg)
    elif command == "mutate":
        mutator.run(cfg)
    elif command == "load-raw-cdc":
        _cmd_load_raw_cdc(cfg, args[1:])
    elif command == "ingest":
        consumer.run(cfg)
    elif command == "benchmark":
        _cmd_benchmark(cfg, args[1:])
    elif command == "benchmark-report":
        benchmark_report.run(args[1] if len(args) > 1 else None)
    elif command == "run":
        consumer.run(cfg)
        _cmd_build(cfg)
        _cmd_test(cfg)
    else:
        print(f"Unknown command: {command}", file=sys.stderr)
        print(usage(), file=sys.stderr)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
