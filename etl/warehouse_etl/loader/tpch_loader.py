import gzip
import re
import urllib.request
from pathlib import Path
from collections.abc import Iterator
from typing import Callable

from warehouse_etl import db


TABLE_COLS = {
    "region": ("r_regionkey", "r_name", "r_comment"),
    "nation": ("n_nationkey", "n_name", "n_regionkey", "n_comment"),
    "supplier": (
        "s_suppkey",
        "s_name",
        "s_address",
        "s_nationkey",
        "s_phone",
        "s_acctbal",
        "s_comment",
    ),
    "customer": (
        "c_custkey",
        "c_name",
        "c_address",
        "c_nationkey",
        "c_phone",
        "c_acctbal",
        "c_mktsegment",
        "c_comment",
    ),
    "part": (
        "p_partkey",
        "p_name",
        "p_mfgr",
        "p_brand",
        "p_type",
        "p_size",
        "p_container",
        "p_retailprice",
        "p_comment",
    ),
    "partsupp": (
        "ps_partkey",
        "ps_suppkey",
        "ps_availqty",
        "ps_supplycost",
        "ps_comment",
    ),
    "orders": (
        "o_orderkey",
        "o_custkey",
        "o_orderstatus",
        "o_totalprice",
        "o_orderdate",
        "o_orderpriority",
        "o_clerk",
        "o_shippriority",
        "o_comment",
    ),
    "lineitem": (
        "l_orderkey",
        "l_partkey",
        "l_suppkey",
        "l_linenumber",
        "l_quantity",
        "l_extendedprice",
        "l_discount",
        "l_tax",
        "l_returnflag",
        "l_linestatus",
        "l_shipdate",
        "l_commitdate",
        "l_receiptdate",
        "l_shipinstruct",
        "l_shipmode",
        "l_comment",
    ),
}
LOAD_ORDER = ("region", "nation", "supplier", "customer", "part", "partsupp", "orders", "lineitem")
CHUNK_ROWS = 2000


def strip_trailing_pipe(line: str) -> str:
    return re.sub(r"\|\s*$", "", line)


def split_fields(line: str, ncols: int) -> list[str]:
    fields = line.split("|")
    if len(fields) != ncols:
        raise ValueError(
            f"Expected {ncols} fields, got {len(fields)} in row: {line[:120]}"
        )
    return fields


def parse_row(raw_line: str, ncols: int) -> list[str]:
    return split_fields(strip_trailing_pipe(raw_line), ncols)


def ensure_file(cfg: dict, table: str) -> Path:
    data_dir = Path(cfg["tpch"]["data_dir"])
    path = data_dir / f"{table}.tbl.gz"
    if path.is_file():
        return path
    data_dir.mkdir(parents=True, exist_ok=True)
    url = f"{cfg['tpch']['base_url']}/{table}.tbl.gz"
    print(f"[load-tpch] downloading {url}")
    try:
        urllib.request.urlretrieve(url, path)
    except OSError as exc:
        raise RuntimeError(f"Failed to download {url}") from exc
    return path


def iter_rows(path: Path, ncols: int) -> Iterator[list[str]]:
    with gzip.open(path, "rt", encoding="utf-8", newline="") as stream:
        for line in stream:
            if line.strip():
                yield parse_row(line.rstrip("\r\n"), ncols)


def each_row(path: Path, ncols: int, callback: Callable[[list[str]], None]) -> None:
    for fields in iter_rows(path, ncols):
        callback(fields)


def flush_batch(conn, table: str, rows: list[list[str]]) -> int:
    if not rows:
        return 0
    columns = TABLE_COLS[table]
    columns_sql = ", ".join(db.quote_ident(column) for column in columns)
    values_sql = ",\n".join(
        "(" + ", ".join(db.quote_literal(value) for value in row) + ")"
        for row in rows
    )
    sql = (
        f"INSERT INTO {db.quote_ident(table)} ({columns_sql}) VALUES\n"
        f"{values_sql}\nON CONFLICT DO NOTHING;"
    )
    return db.query(conn, sql).affected_rows


def load_table(conn, cfg: dict, table: str, accept=None) -> int:
    path = ensure_file(cfg, table)
    ncols = len(TABLE_COLS[table])
    inserted = 0
    seen = 0
    batch: list[list[str]] = []

    def flush() -> None:
        nonlocal inserted
        inserted += db.with_transaction(conn, lambda tx: flush_batch(tx, table, batch))
        batch.clear()

    def handle(fields: list[str]) -> None:
        nonlocal seen
        if accept is None or accept(fields):
            seen += 1
            batch.append(fields)
            if len(batch) >= CHUNK_ROWS:
                flush()

    each_row(path, ncols, handle)
    flush()
    print(f"[load-tpch] {table:<9} selected={seen:<8} inserted={inserted}")
    return inserted


def collect_dev_slice(cfg: dict) -> dict[str, set]:
    limit = cfg["tpch"]["dev_orders"]
    order_keys: set[str] = set()
    customer_keys: set[str] = set()
    count = 0

    def get_orders(fields: list[str]) -> None:
        nonlocal count
        if count < limit:
            order_keys.add(fields[0])
            customer_keys.add(fields[1])
            count += 1

    each_row(ensure_file(cfg, "orders"), len(TABLE_COLS["orders"]), get_orders)
    part_keys: set[str] = set()
    partsupp_pairs: set[str] = set()

    def get_lineitems(fields: list[str]) -> None:
        if fields[0] in order_keys:
            part_keys.add(fields[1])
            partsupp_pairs.add(f"{fields[1]}:{fields[2]}")

    each_row(ensure_file(cfg, "lineitem"), len(TABLE_COLS["lineitem"]), get_lineitems)
    return {
        "order_keys": order_keys,
        "cust_keys": customer_keys,
        "part_keys": part_keys,
        "ps_pairs": partsupp_pairs,
    }


def dev_filters(cfg: dict) -> dict[str, Callable[[list[str]], bool]]:
    mode = cfg["tpch"]["scale_mode"]
    if mode not in ("dev", "full"):
        raise ValueError("TPCH_SCALE_MODE must be dev or full")
    if mode == "full":
        return {}
    selected = collect_dev_slice(cfg)
    return {
        "customer": lambda row: row[0] in selected["cust_keys"],
        "part": lambda row: row[0] in selected["part_keys"],
        "partsupp": lambda row: f"{row[0]}:{row[1]}" in selected["ps_pairs"],
        "orders": lambda row: row[0] in selected["order_keys"],
        "lineitem": lambda row: row[0] in selected["order_keys"],
    }


def run(cfg: dict) -> int:
    print(f"[load-tpch] scale mode: {cfg['tpch']['scale_mode']}")
    accept_for = dev_filters(cfg)
    conn = db.connect(cfg["source"])
    try:
        total = sum(load_table(conn, cfg, table, accept_for.get(table)) for table in LOAD_ORDER)
    finally:
        conn.close()
    print(f"[load-tpch] total rows inserted: {total}")
    return total
