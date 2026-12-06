from warehouse_etl import db


def date_expr(json_field: str) -> str:
    return (
        f"CASE WHEN ({json_field}) IS NULL THEN NULL "
        f"WHEN ({json_field}) ~ '^-?\\d+$' THEN "
        f"(DATE '1970-01-01' + ({json_field})::INT) "
        f"ELSE ({json_field})::DATE END"
    )


STAGING_SPECS = [
    {
        "name": "stg_region",
        "topic": "tpch.public.region",
        "pks": ["r_regionkey"],
        "pk_types": {"r_regionkey": "INTEGER"},
        "cols": [
            {"name": "r_regionkey", "expr": "(img->>'r_regionkey')::INTEGER"},
            {"name": "r_name", "expr": "img->>'r_name'"},
            {"name": "r_comment", "expr": "img->>'r_comment'"},
        ],
    },
    {
        "name": "stg_nation",
        "topic": "tpch.public.nation",
        "pks": ["n_nationkey"],
        "pk_types": {"n_nationkey": "INTEGER"},
        "cols": [
            {"name": "n_nationkey", "expr": "(img->>'n_nationkey')::INTEGER"},
            {"name": "n_name", "expr": "img->>'n_name'"},
            {"name": "n_regionkey", "expr": "(img->>'n_regionkey')::INTEGER"},
            {"name": "n_comment", "expr": "img->>'n_comment'"},
        ],
    },
    {
        "name": "stg_supplier",
        "topic": "tpch.public.supplier",
        "pks": ["s_suppkey"],
        "pk_types": {"s_suppkey": "INTEGER"},
        "cols": [
            {"name": "s_suppkey", "expr": "(img->>'s_suppkey')::INTEGER"},
            {"name": "s_name", "expr": "img->>'s_name'"},
            {"name": "s_address", "expr": "img->>'s_address'"},
            {"name": "s_nationkey", "expr": "(img->>'s_nationkey')::INTEGER"},
            {"name": "s_phone", "expr": "img->>'s_phone'"},
            {"name": "s_acctbal", "expr": "(img->>'s_acctbal')::NUMERIC(15,2)"},
            {"name": "s_comment", "expr": "img->>'s_comment'"},
        ],
    },
    {
        "name": "stg_customer",
        "topic": "tpch.public.customer",
        "pks": ["c_custkey"],
        "pk_types": {"c_custkey": "INTEGER"},
        "cols": [
            {"name": "c_custkey", "expr": "(img->>'c_custkey')::INTEGER"},
            {"name": "c_name", "expr": "img->>'c_name'"},
            {"name": "c_address", "expr": "img->>'c_address'"},
            {"name": "c_nationkey", "expr": "(img->>'c_nationkey')::INTEGER"},
            {"name": "c_phone", "expr": "img->>'c_phone'"},
            {"name": "c_acctbal", "expr": "(img->>'c_acctbal')::NUMERIC(15,2)"},
            {"name": "c_mktsegment", "expr": "img->>'c_mktsegment'"},
            {"name": "c_comment", "expr": "img->>'c_comment'"},
        ],
    },
    {
        "name": "stg_part",
        "topic": "tpch.public.part",
        "pks": ["p_partkey"],
        "pk_types": {"p_partkey": "INTEGER"},
        "cols": [
            {"name": "p_partkey", "expr": "(img->>'p_partkey')::INTEGER"},
            {"name": "p_name", "expr": "img->>'p_name'"},
            {"name": "p_mfgr", "expr": "img->>'p_mfgr'"},
            {"name": "p_brand", "expr": "img->>'p_brand'"},
            {"name": "p_type", "expr": "img->>'p_type'"},
            {"name": "p_size", "expr": "(img->>'p_size')::INTEGER"},
            {"name": "p_container", "expr": "img->>'p_container'"},
            {"name": "p_retailprice", "expr": "(img->>'p_retailprice')::NUMERIC(15,2)"},
            {"name": "p_comment", "expr": "img->>'p_comment'"},
        ],
    },
    {
        "name": "stg_partsupp",
        "topic": "tpch.public.partsupp",
        "pks": ["ps_partkey", "ps_suppkey"],
        "pk_types": {"ps_partkey": "INTEGER", "ps_suppkey": "INTEGER"},
        "cols": [
            {"name": "ps_partkey", "expr": "(img->>'ps_partkey')::INTEGER"},
            {"name": "ps_suppkey", "expr": "(img->>'ps_suppkey')::INTEGER"},
            {"name": "ps_availqty", "expr": "(img->>'ps_availqty')::INTEGER"},
            {"name": "ps_supplycost", "expr": "(img->>'ps_supplycost')::NUMERIC(15,2)"},
            {"name": "ps_comment", "expr": "img->>'ps_comment'"},
        ],
    },
    {
        "name": "stg_orders",
        "topic": "tpch.public.orders",
        "pks": ["o_orderkey"],
        "pk_types": {"o_orderkey": "INTEGER"},
        "cols": [
            {"name": "o_orderkey", "expr": "(img->>'o_orderkey')::INTEGER"},
            {"name": "o_custkey", "expr": "(img->>'o_custkey')::INTEGER"},
            {"name": "o_orderstatus", "expr": "img->>'o_orderstatus'"},
            {"name": "o_totalprice", "expr": "(img->>'o_totalprice')::NUMERIC(15,2)"},
            {"name": "o_orderdate", "expr": date_expr("img->>'o_orderdate'")},
            {"name": "o_orderpriority", "expr": "img->>'o_orderpriority'"},
            {"name": "o_clerk", "expr": "img->>'o_clerk'"},
            {"name": "o_shippriority", "expr": "(img->>'o_shippriority')::INTEGER"},
            {"name": "o_comment", "expr": "img->>'o_comment'"},
        ],
    },
    {
        "name": "stg_lineitem",
        "topic": "tpch.public.lineitem",
        "pks": ["l_orderkey", "l_linenumber"],
        "pk_types": {"l_orderkey": "INTEGER", "l_linenumber": "INTEGER"},
        "cols": [
            {"name": "l_orderkey", "expr": "(img->>'l_orderkey')::INTEGER"},
            {"name": "l_partkey", "expr": "(img->>'l_partkey')::INTEGER"},
            {"name": "l_suppkey", "expr": "(img->>'l_suppkey')::INTEGER"},
            {"name": "l_linenumber", "expr": "(img->>'l_linenumber')::INTEGER"},
            {"name": "l_quantity", "expr": "(img->>'l_quantity')::NUMERIC(15,2)"},
            {"name": "l_extendedprice", "expr": "(img->>'l_extendedprice')::NUMERIC(15,2)"},
            {"name": "l_discount", "expr": "(img->>'l_discount')::NUMERIC(15,2)"},
            {"name": "l_tax", "expr": "(img->>'l_tax')::NUMERIC(15,2)"},
            {"name": "l_returnflag", "expr": "img->>'l_returnflag'"},
            {"name": "l_linestatus", "expr": "img->>'l_linestatus'"},
            {"name": "l_shipdate", "expr": date_expr("img->>'l_shipdate'")},
            {"name": "l_commitdate", "expr": date_expr("img->>'l_commitdate'")},
            {"name": "l_receiptdate", "expr": date_expr("img->>'l_receiptdate'")},
            {"name": "l_shipinstruct", "expr": "img->>'l_shipinstruct'"},
            {"name": "l_shipmode", "expr": "img->>'l_shipmode'"},
            {"name": "l_comment", "expr": "img->>'l_comment'"},
        ],
    },
]


def build_staging_sql(spec: dict) -> str:
    pk_extract = [
        "(COALESCE(NULLIF(payload->'after', 'null'::jsonb), "
        "NULLIF(payload->'before', 'null'::jsonb), message_key)->>'"
        f"{primary_key}')::{spec['pk_types'][primary_key]} AS {primary_key}"
        for primary_key in spec["pks"]
    ]
    pk_list = ", ".join(spec["pks"])
    pk_join = " AND ".join(
        f"le.{primary_key} = ld.{primary_key}" for primary_key in spec["pks"]
    )
    data_cols = []
    for column in spec["cols"]:
        if column["name"] not in spec["pks"]:
            data_cols.append(f"{column['expr']} AS {column['name']}")
    select_pks = ", ".join(f"le.{key}" for key in spec["pks"])
    select_data = ",\n      ".join(
        f"ld.{column['name']}"
        for column in spec["cols"]
        if column["name"] not in spec["pks"]
    )
    pk_extract_sql = ",\n        ".join(pk_extract)
    data_cols_sql = ",\n        ".join(data_cols)
    return f"""
    CREATE SCHEMA IF NOT EXISTS staging;
    DROP TABLE IF EXISTS staging.{spec['name']} CASCADE;
    CREATE TABLE staging.{spec['name']} AS
    WITH scoped AS (
      SELECT
        event_id,
        kafka_topic,
        kafka_partition,
        kafka_offset,
        COALESCE(op, CASE WHEN payload IS NULL THEN 't' ELSE payload->>'op' END) AS op,
        COALESCE(ts_ms, (payload->>'ts_ms')::BIGINT, 0) AS ts_ms,
        COALESCE(NULLIF(payload->'after', 'null'::jsonb), NULLIF(payload->'before', 'null'::jsonb)) AS img,
        {pk_extract_sql}
      FROM raw_cdc.cdc_events
      WHERE kafka_topic = {db.quote_literal(spec['topic'])}
    ),
    latest_event AS (
      SELECT DISTINCT ON ({pk_list})
        {pk_list},
        op AS cdc_op,
        ts_ms AS cdc_ts_ms,
        kafka_offset AS cdc_offset,
        TO_TIMESTAMP(ts_ms / 1000.0) AS event_ts,
        (op IN ('d', 't') OR img IS NULL) AS is_deleted,
        CASE WHEN op IN ('d', 't') OR img IS NULL THEN TO_TIMESTAMP(ts_ms / 1000.0) END AS deleted_at
      FROM scoped
      ORDER BY {pk_list}, ts_ms DESC, kafka_offset DESC, event_id DESC
    ),
    latest_data AS (
      SELECT DISTINCT ON ({pk_list})
        {pk_list},
        {data_cols_sql}
      FROM scoped
      WHERE img IS NOT NULL
      ORDER BY {pk_list}, ts_ms DESC, kafka_offset DESC, event_id DESC
    )
    SELECT
      {select_pks},
      {select_data},
      le.cdc_op,
      le.cdc_ts_ms,
      le.cdc_offset,
      le.event_ts,
      le.is_deleted,
      le.deleted_at
    FROM latest_event le
    LEFT JOIN latest_data ld ON {pk_join};
    ALTER TABLE staging.{spec['name']} ADD PRIMARY KEY ({pk_list});
  """


def dag_nodes() -> list[dict]:
    nodes = []
    for spec in STAGING_SPECS:
        def run(conn, current_spec=spec):
            def build(tx):
                db.query(tx, build_staging_sql(current_spec))
                result = db.query(
                    tx, f"SELECT COUNT(*) AS cnt FROM staging.{current_spec['name']}"
                )
                return {"rows": result[0]["cnt"]}

            return db.with_transaction(conn, build)

        nodes.append(
            {"name": f"staging.{spec['name']}", "deps": [], "run": run}
        )
    return nodes
