import random
from collections import defaultdict
from collections.abc import Iterable, Iterator
from datetime import date
from decimal import Decimal
from itertools import islice

from warehouse_etl import db
from warehouse_etl.loader import tpch_loader
from warehouse_etl.loader.tpch_loader import LOAD_ORDER, TABLE_COLS
from warehouse_etl.seeds import tpch_seed


PKS = {
    "region": ("r_regionkey",),
    "nation": ("n_nationkey",),
    "supplier": ("s_suppkey",),
    "customer": ("c_custkey",),
    "part": ("p_partkey",),
    "partsupp": ("ps_partkey", "ps_suppkey"),
    "orders": ("o_orderkey",),
    "lineitem": ("l_orderkey", "l_linenumber"),
}
INT_COLS = frozenset({"p_size", "ps_availqty", "o_shippriority", "l_linenumber"})
DATE_COLS = frozenset({"o_orderdate", "l_shipdate", "l_commitdate", "l_receiptdate"})
EPOCH = date(1970, 1, 1)

SNAPSHOT_TS = 1730000000000
MUTATE_TS = SNAPSHOT_TS + 86_400_000
RF1_DATE = date(1998, 8, 2)
RF1_ORDERS = 10
RF1_LINES = 3
CHUNK_ROWS = 2000


def to_image(table: str, fields: list[str]) -> dict:
    image: dict = {}
    for col, value in zip(TABLE_COLS[table], fields, strict=True):
        if col in DATE_COLS:
            value = (date.fromisoformat(value) - EPOCH).days
        elif col in INT_COLS or col.endswith("key"):
            value = int(value)
        image[col] = value
    return image


def key_of(table: str, image: dict) -> dict:
    return {pk: image[pk] for pk in PKS[table]}


def snapshot_images(cfg: dict, filters: dict) -> Iterator[tuple[str, dict]]:
    for table in LOAD_ORDER:
        accept = filters.get(table)
        path = tpch_loader.ensure_file(cfg, table)
        for fields in tpch_loader.iter_rows(path, len(TABLE_COLS[table])):
            if accept is None or accept(fields):
                yield table, to_image(table, fields)


def _event(offsets: dict, table, op, ts_ms, before, after) -> dict:
    topic = f"tpch.public.{table}"
    offset = offsets.get(topic, 0)
    offsets[topic] = offset + 1
    row = after if after is not None else before
    return {
        "kafka_topic": topic,
        "kafka_partition": 0,
        "kafka_offset": offset,
        "op": op,
        "ts_ms": ts_ms,
        "message_key": key_of(table, row),
        "payload": None
        if op == "t"
        else tpch_seed.envelope(op, ts_ms, table, before, after),
    }


def snapshot_events(images: Iterable[tuple[str, dict]]) -> Iterator[dict]:
    offsets: dict[str, int] = {}
    for table, image in images:
        yield _event(offsets, table, "r", SNAPSHOT_TS, None, image)


def _money(value: str, delta: int) -> str:
    return f"{Decimal(value) + delta:.2f}"


def _scan(images) -> tuple[dict, dict, list]:
    offsets: dict[str, int] = defaultdict(int)
    keys: dict[str, list] = defaultdict(list)
    partsupp: list = []
    for table, image in images:
        offsets[f"tpch.public.{table}"] += 1
        if table == "partsupp":
            partsupp.append((image["ps_partkey"], image["ps_suppkey"]))
        elif table in ("customer", "supplier", "part", "orders"):
            keys[table].append(image[PKS[table][0]])
    for values in keys.values():
        values.sort()
    return dict(offsets), keys, sorted(partsupp)


def _new_order(order_key: int, cust_key: int, g: int) -> dict:
    return {
        "o_orderkey": order_key,
        "o_custkey": cust_key,
        "o_orderstatus": "O",
        "o_totalprice": f"{g * 1000:.2f}",
        "o_orderdate": (RF1_DATE - EPOCH).days,
        "o_orderpriority": "1-URGENT",
        "o_clerk": "Clerk#000000001",
        "o_shippriority": 0,
        "o_comment": "RF1 new order",
    }


def _new_line(order_key: int, n: int, ps: tuple[int, int]) -> dict:
    ship = (RF1_DATE - EPOCH).days
    return {
        "l_orderkey": order_key,
        "l_partkey": ps[0],
        "l_suppkey": ps[1],
        "l_linenumber": n,
        "l_quantity": f"{10 + n:.2f}",
        "l_extendedprice": f"{(10 + n) * 100:.2f}",
        "l_discount": "0.05",
        "l_tax": "0.04",
        "l_returnflag": "N",
        "l_linestatus": "O",
        "l_shipdate": ship + 7,
        "l_commitdate": ship + 3,
        "l_receiptdate": ship + 10,
        "l_shipinstruct": "DELIVER IN PERSON",
        "l_shipmode": "AIR",
        "l_comment": "RF1 new lineitem",
    }


def _updated(table: str, image: dict) -> dict:
    new = dict(image)
    if table == "customer":
        new["c_mktsegment"] = "BUILDING" if image["c_mktsegment"] == "MACHINERY" else "MACHINERY"
        new["c_acctbal"] = _money(image["c_acctbal"], 100)
    elif table == "supplier":
        new["s_acctbal"] = _money(image["s_acctbal"], 50)
    elif table == "part":
        new["p_retailprice"] = _money(image["p_retailprice"], 1)
    else:
        new["o_orderstatus"] = "F" if image["o_orderstatus"] == "O" else "O"
    return new


def mutate_events(cfg: dict, filters: dict, seed: int) -> Iterator[dict]:
    # ponytail: two full passes over the .tbl.gz files; cache victims if full-scale wall-clock hurts
    offsets, keys, partsupp = _scan(snapshot_images(cfg, filters))
    rng = random.Random(seed)
    new_custs = rng.sample(keys["customer"], min(RF1_ORDERS, len(keys["customer"])))
    updates = {
        "customer": set(rng.sample(keys["customer"], min(5, len(keys["customer"])))),
        "supplier": set(rng.sample(keys["supplier"], min(3, len(keys["supplier"])))),
        "part": set(rng.sample(keys["part"], min(5, len(keys["part"])))),
    }
    victims = rng.sample(keys["orders"], min(8, len(keys["orders"])))
    updates["orders"] = set(victims[:5])
    deleted = set(victims[5:])
    ps_picks = [rng.choice(partsupp) for _ in range(RF1_ORDERS * RF1_LINES)] if partsupp else []

    found: dict[str, dict] = defaultdict(dict)
    del_lines: list[dict] = []
    for table, image in snapshot_images(cfg, filters):
        if table == "lineitem":
            if image["l_orderkey"] in deleted:
                del_lines.append(image)
        elif table == "orders":
            if image["o_orderkey"] in updates["orders"] or image["o_orderkey"] in deleted:
                found[table][image["o_orderkey"]] = image
        elif table in updates and image[PKS[table][0]] in updates[table]:
            found[table][image[PKS[table][0]]] = image
    del_lines.sort(key=lambda r: (r["l_orderkey"], r["l_linenumber"]))

    if new_custs and ps_picks:
        base = max(keys["orders"], default=0)
        for g, cust in enumerate(new_custs, start=1):
            yield _event(offsets, "orders", "c", MUTATE_TS, None, _new_order(base + g, cust, g))
            for n in range(1, RF1_LINES + 1):
                line = _new_line(base + g, n, ps_picks[(g - 1) * RF1_LINES + n - 1])
                yield _event(offsets, "lineitem", "c", MUTATE_TS, None, line)

    for table in ("customer", "supplier", "part", "orders"):
        for key in sorted(updates[table]):
            old = found[table][key]
            yield _event(offsets, table, "u", MUTATE_TS + 1000, old, _updated(table, old))

    for line in del_lines:
        yield _event(offsets, "lineitem", "d", MUTATE_TS + 2000, line, None)
        yield _event(offsets, "lineitem", "t", MUTATE_TS + 2001, line, None)
    for key in sorted(deleted):
        old = found["orders"][key]
        yield _event(offsets, "orders", "d", MUTATE_TS + 2000, old, None)
        yield _event(offsets, "orders", "t", MUTATE_TS + 2001, old, None)


def write_events(conn, events: Iterable[dict]) -> dict[str, int]:
    stream = iter(events)
    generated = inserted = 0
    while chunk := list(islice(stream, CHUNK_ROWS)):
        generated += len(chunk)
        inserted += db.with_transaction(conn, lambda tx: tpch_seed.insert_events(tx, chunk))
    return {"generated": generated, "inserted": inserted}


def run(cfg: dict, phase: str = "all", seed: int | None = None) -> dict[str, dict[str, int]]:
    if phase not in ("snapshot", "mutate", "all"):
        raise ValueError("phase must be snapshot, mutate or all")
    seed = cfg["tpch"]["seed"] if seed is None else seed
    filters = tpch_loader.dev_filters(cfg)
    conn = db.connect(cfg["warehouse"])
    results: dict[str, dict[str, int]] = {}
    try:
        if phase in ("snapshot", "all"):
            results["snapshot"] = write_events(conn, snapshot_events(snapshot_images(cfg, filters)))
        if phase in ("mutate", "all"):
            results["mutate"] = write_events(conn, mutate_events(cfg, filters, seed))
    finally:
        conn.close()
    for name, res in results.items():
        print(
            f"[load-raw-cdc] {name:<8} generated={res['generated']} "
            f"inserted={res['inserted']} (duplicates skipped={res['generated'] - res['inserted']}) "
            f"seed={seed} scale={cfg['tpch']['scale_mode']}"
        )
    return results
