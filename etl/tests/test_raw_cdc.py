import gzip

import psycopg
import pytest

from warehouse_etl import config, db
from warehouse_etl.loader import raw_cdc


def _write(path, rows):
    with gzip.open(path, "wt", encoding="utf-8", newline="") as stream:
        for row in rows:
            stream.write("|".join(str(v) for v in row) + "|\n")


@pytest.fixture
def cfg(tmp_path):
    _write(tmp_path / "region.tbl.gz", [(0, "AFRICA", "c")])
    _write(tmp_path / "nation.tbl.gz", [(0, "ALGERIA", 0, "c")])
    _write(
        tmp_path / "supplier.tbl.gz",
        [(s, f"S{s}", "addr", 0, "ph", "100.50", "c") for s in range(1, 5)],
    )
    _write(
        tmp_path / "customer.tbl.gz",
        [(c, f"C{c}", "addr", 0, "ph", "10.00", "BUILDING", "c") for c in range(1, 13)],
    )
    _write(
        tmp_path / "part.tbl.gz",
        [(p, f"P{p}", "m", "b", "t", 5, "box", "900.00", "c") for p in range(1, 7)],
    )
    _write(
        tmp_path / "partsupp.tbl.gz",
        [(p, 1 + p % 4, 10, "5.00", "c") for p in range(1, 7)],
    )
    _write(
        tmp_path / "orders.tbl.gz",
        [(o, 1 + o % 12, "O", "1000.00", "1996-01-02", "1-URGENT", "clk", 0, "c") for o in range(1, 13)],
    )
    _write(
        tmp_path / "lineitem.tbl.gz",
        [
            (o, 1 + n, 1, n, "5.00", "500.00", "0.05", "0.02", "N", "O",
             "1996-02-01", "1996-01-20", "1996-02-10", "NONE", "AIR", "c")
            for o in range(1, 13)
            for n in (1, 2)
        ],
    )
    return {"tpch": {"scale_mode": "full", "data_dir": str(tmp_path), "base_url": "", "seed": 42}}


def _snapshot(cfg):
    return list(raw_cdc.snapshot_events(raw_cdc.snapshot_images(cfg, {})))


def _mutations(cfg, seed=42):
    return list(raw_cdc.mutate_events(cfg, {}, seed))


def test_snapshot_event_shape(cfg):
    events = _snapshot(cfg)

    assert len(events) == 1 + 1 + 4 + 12 + 6 + 6 + 12 + 24
    order = next(e for e in events if e["kafka_topic"] == "tpch.public.orders")
    assert set(order) == {
        "kafka_topic", "kafka_partition", "kafka_offset", "op", "ts_ms", "message_key", "payload",
    }
    assert order["op"] == "r" and order["kafka_partition"] == 0
    assert order["message_key"] == {"o_orderkey": 1}
    after = order["payload"]["after"]
    assert after["o_custkey"] == 2 and after["o_totalprice"] == "1000.00"
    assert after["o_orderdate"] == 9497  # 1996-01-02 as Debezium epoch days
    offsets = [e["kafka_offset"] for e in events if e["kafka_topic"] == "tpch.public.lineitem"]
    assert offsets == list(range(24))


def test_trailing_pipe_is_stripped(cfg):
    event = next(e for e in _snapshot(cfg) if e["kafka_topic"] == "tpch.public.region")

    assert event["payload"]["after"]["r_comment"] == "c"


def test_mutations_cover_rf1_updates_rf2_and_continue_offsets(cfg):
    events = _mutations(cfg)
    def by(op, topic):
        return [e for e in events if e["op"] == op and e["kafka_topic"] == f"tpch.public.{topic}"]

    assert len(by("c", "orders")) == 10 and len(by("c", "lineitem")) == 30
    assert [len(by("u", t)) for t in ("customer", "supplier", "part", "orders")] == [5, 3, 5, 5]
    assert len(by("d", "orders")) == len(by("t", "orders")) == 3
    assert len(by("d", "lineitem")) == len(by("t", "lineitem")) == 6
    assert all(e["payload"] is None for e in events if e["op"] == "t")
    assert min(e["kafka_offset"] for e in by("c", "orders")) == 12
    for e in by("u", "customer"):
        assert e["payload"]["before"]["c_acctbal"] == "10.00"
        assert e["payload"]["after"]["c_acctbal"] == "110.00"


def test_new_rf1_lineitems_reference_existing_orders_and_partsupp(cfg):
    events = _mutations(cfg)
    new_orders = {e["message_key"]["o_orderkey"] for e in events if e["op"] == "c" and e["kafka_topic"].endswith("orders")}
    lines = [e["payload"]["after"] for e in events if e["op"] == "c" and e["kafka_topic"].endswith("lineitem")]

    assert {line["l_orderkey"] for line in lines} == new_orders
    assert {(line["l_partkey"], line["l_suppkey"]) for line in lines} <= {(p, 1 + p % 4) for p in range(1, 7)}


def test_same_seed_is_deterministic_and_other_seed_differs(cfg):
    assert _mutations(cfg, 7) == _mutations(cfg, 7)
    assert _mutations(cfg, 7) != _mutations(cfg, 8)


@pytest.fixture
def rolled_back_conn():
    try:
        conn = db.connect(config.load()["warehouse"])
        db.query(conn, "SELECT 1 FROM raw_cdc.cdc_events LIMIT 0")
    except RuntimeError:
        pytest.skip("warehouse Postgres with raw_cdc.cdc_events not reachable")
    try:
        with pytest.raises(psycopg.errors.QueryCanceled), conn.transaction():
            yield conn
            raise psycopg.errors.QueryCanceled("rollback")
    finally:
        conn.close()


def test_write_is_idempotent_against_real_postgres(cfg, rolled_back_conn):
    events = _snapshot(cfg)
    rolled_back_conn.execute(
        "DELETE FROM raw_cdc.cdc_events WHERE kafka_topic LIKE 'tpch.public.%'"
    )

    first = raw_cdc.write_events(rolled_back_conn, events)
    second = raw_cdc.write_events(rolled_back_conn, events)

    assert first == {"generated": len(events), "inserted": len(events)}
    assert second == {"generated": len(events), "inserted": 0}
