import pytest

from warehouse_etl.benchmark import complexity, report, runner, stats


def test_p95_is_nearest_rank():
    assert stats.p95(list(range(1, 21))) == 19
    assert stats.p95([5, 1, 3, 2, 4]) == 5  # n=5: p95 is the max


def test_summarize_empty_and_values():
    assert stats.summarize([])["median"] is None
    s = stats.summarize([3.0, 1.0, 2.0])
    assert (s["n"], s["median"], s["min"], s["max"]) == (3, 2.0, 1.0, 3.0)


def test_sum_by_arch_and_cold_warm_split():
    first = stats.sum_by_arch([("inmon", 1.0), ("inmon", 2.0), ("kimball", 4.0)])
    assert first == {"by_arch": {"inmon": 3.0, "kimball": 4.0}, "total_ms": 7.0}
    warm = [stats.sum_by_arch([("inmon", v)]) for v in (10.0, 20.0, 30.0)]

    summary = stats.summarize_timings([first] + warm)

    assert summary["cold"] is first
    assert summary["warm_total_ms"]["median"] == 20.0 and summary["warm_total_ms"]["n"] == 3
    assert summary["warm_by_arch"]["inmon"]["samples"] == [10.0, 20.0, 30.0]


def test_architecture_grouping():
    assert runner.arch_of_python_node("dv.sat_customer") == "data_vault"
    assert runner.arch_of_python_node("staging.stg_orders") == "staging"
    assert runner.arch_of_dbt_path("models/data_vault/stage/stg_dv_orders.sql") == "data_vault"
    assert runner.arch_of_dbt_path("models/inmon/marts/mart_sales.sql") == "inmon"
    assert runner.arch_of_dbt_path("snapshots/snap_customer.sql") == "kimball"


def test_count_loc_skips_blank_lines(tmp_path):
    f = tmp_path / "a.sql"
    f.write_text("select 1\n\n  \nfrom t\n", encoding="utf-8")

    assert complexity.count_loc([f]) == 2


def _timings():
    t = stats.summarize_timings([stats.sum_by_arch([("inmon", 5.0), ("kimball", 6.0)])] * 6)
    return {"full_load": t, "incremental": t, "idempotent_rebuild": t}


def _queries():
    one = {
        "cold": {"exec_ms": 3.0},
        "warm_exec_ms": stats.summarize([1.0] * 5),
        "row_count": 4,
    }
    return [{"id": "Q1", "name": "Pricing", "rows_match": True, "architectures": {a: one for a in report.QUERY_ARCHS}}]


def _engine():
    return {
        **_timings(),
        "queries": _queries(),
        "slowest_plans": [{"query": "Q1", "architecture": "inmon", "median_ms": 1.0, "plan": "Seq Scan"}],
        "storage": {
            "per_architecture": {"inmon": {"tables": 2, "views": 0, "rows": 10, "table_bytes": 1048576, "index_bytes": 2097152}},
            "raw_cdc_total_bytes": 1048576,
        },
        "update_delete": {
            "before_mutate": {"inmon": {"orders_rows": 5}},
            "after_mutate": {"inmon": {"orders_rows": 8}},
        },
    }


def test_report_renders_only_json_values():
    result = {
        "meta": {
            "generated_at": "2026-01-01T00:00:00Z", "scale_mode": "dev", "seed": 42, "warm_samples": 5,
            "query_warm_samples": 5, "git_sha": "abcdef1234567890", "git_dirty": False,
            "host": {"platform": "TestOS", "power_plan": "Balanced"},
            "docker": {"server_version": "1", "ncpu": 16, "mem_total_bytes": 2**34, "other_running_containers": []},
            "container_limits": {"pg": {"memory_bytes": 6 * 2**30, "cpus": 4.0}},
            "postgres": "PostgreSQL 16",
        },
        "gates": {"input": {"rows": 9047, "checksum": "123"}, "python": {"idempotent": True, "assertions": "25/25"}},
        "engines": {"python": _engine(), "dbt": _engine()},
        "complexity": {
            "python": {"dag_nodes": {"inmon": 3}, "loc": {"inmon": 100}},
            "dbt": {"models_and_snapshots": {"inmon": 10}, "loc": {a: {"sql": 1, "yml": 2} for a in (*report.ARCHS, "shared_engine")}},
        },
    }

    text = report.render(result)

    assert "9,047 raw_cdc rows" in text and "+3" in text and "Seq Scan" in text
    assert "| python | **total** |" in text and "1.00x" in text


def test_dbt_update_delete_sql_uses_dbt_schemas():
    sql = runner.update_delete_sql("dbt")

    assert set(sql) == set(runner.update_delete_sql("python"))
    assert "dbt_raw_vault.sat_customer" in sql["data_vault"] and " raw_vault." not in sql["data_vault"]
    assert "dbt_edw_3nf.orders" in sql["inmon"]
