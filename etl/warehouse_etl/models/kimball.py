from warehouse_etl import db
from warehouse_etl.transform import scd2


DIM_DATE_SQL = """
  CREATE SCHEMA IF NOT EXISTS marts_kimball;
  DROP TABLE IF EXISTS marts_kimball.dim_date CASCADE;
  CREATE TABLE marts_kimball.dim_date AS
  SELECT
    TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_key,
    d::DATE AS full_date,
    EXTRACT(YEAR FROM d)::INTEGER AS year_num,
    EXTRACT(QUARTER FROM d)::INTEGER AS quarter_num,
    EXTRACT(MONTH FROM d)::INTEGER AS month_num,
    TO_CHAR(d, 'Month') AS month_name,
    EXTRACT(DAY FROM d)::INTEGER AS day_of_month,
    EXTRACT(ISODOW FROM d)::INTEGER AS day_of_week
  FROM GENERATE_SERIES(
    (SELECT LEAST(DATE '1992-01-01', MIN(d)) FROM (
       SELECT MIN(o_orderdate) AS d FROM staging.stg_orders
       UNION ALL SELECT MIN(l_shipdate) FROM staging.stg_lineitem
       UNION ALL SELECT MIN(l_commitdate) FROM staging.stg_lineitem
       UNION ALL SELECT MIN(l_receiptdate) FROM staging.stg_lineitem
    ) lo),
    (SELECT GREATEST(DATE '1998-12-31', MAX(d)) FROM (
       SELECT MAX(o_orderdate) AS d FROM staging.stg_orders
       UNION ALL SELECT MAX(l_shipdate) FROM staging.stg_lineitem
       UNION ALL SELECT MAX(l_commitdate) FROM staging.stg_lineitem
       UNION ALL SELECT MAX(l_receiptdate) FROM staging.stg_lineitem
    ) hi),
    INTERVAL '1 day'
  ) AS gs(d);
  ALTER TABLE marts_kimball.dim_date ADD PRIMARY KEY (date_key);
"""

DIM_CUSTOMER_SPEC = {
    "schema": "marts_kimball",
    "table": "dim_customer",
    "surrogate_key": "customer_sk",
    "business_keys": [{"name": "c_custkey", "sql_type": "INTEGER"}],
    "attributes": [
        {"name": "c_name", "sql_type": "VARCHAR(25)"},
        {"name": "c_address", "sql_type": "VARCHAR(40)"},
        {"name": "c_phone", "sql_type": "VARCHAR(15)"},
        {"name": "c_acctbal", "sql_type": "NUMERIC(15,2)"},
        {"name": "c_mktsegment", "sql_type": "VARCHAR(10)"},
        {"name": "c_comment", "sql_type": "VARCHAR(117)"},
        {"name": "n_nationkey", "sql_type": "INTEGER"},
        {"name": "n_name", "sql_type": "VARCHAR(25)"},
        {"name": "r_regionkey", "sql_type": "INTEGER"},
        {"name": "r_name", "sql_type": "VARCHAR(25)"},
    ],
    "source_sql": """
    SELECT
      c.c_custkey,
      c.c_name,
      c.c_address,
      c.c_phone,
      c.c_acctbal,
      c.c_mktsegment,
      c.c_comment,
      n.n_nationkey,
      n.n_name,
      r.r_regionkey,
      r.r_name,
      GREATEST(c.event_ts, n.event_ts, r.event_ts) AS event_ts,
      (c.is_deleted OR n.is_deleted OR r.is_deleted) AS is_deleted
    FROM staging.stg_customer c
    JOIN staging.stg_nation n ON n.n_nationkey = c.c_nationkey
    JOIN staging.stg_region r ON r.r_regionkey = n.n_regionkey
  """,
}

DIM_SUPPLIER_SPEC = {
    "schema": "marts_kimball",
    "table": "dim_supplier",
    "surrogate_key": "supplier_sk",
    "business_keys": [{"name": "s_suppkey", "sql_type": "INTEGER"}],
    "attributes": [
        {"name": "s_name", "sql_type": "VARCHAR(25)"},
        {"name": "s_address", "sql_type": "VARCHAR(40)"},
        {"name": "s_phone", "sql_type": "VARCHAR(15)"},
        {"name": "s_acctbal", "sql_type": "NUMERIC(15,2)"},
        {"name": "s_comment", "sql_type": "VARCHAR(101)"},
        {"name": "n_nationkey", "sql_type": "INTEGER"},
        {"name": "n_name", "sql_type": "VARCHAR(25)"},
        {"name": "r_regionkey", "sql_type": "INTEGER"},
        {"name": "r_name", "sql_type": "VARCHAR(25)"},
    ],
    "source_sql": """
    SELECT
      s.s_suppkey,
      s.s_name,
      s.s_address,
      s.s_phone,
      s.s_acctbal,
      s.s_comment,
      n.n_nationkey,
      n.n_name,
      r.r_regionkey,
      r.r_name,
      GREATEST(s.event_ts, n.event_ts, r.event_ts) AS event_ts,
      (s.is_deleted OR n.is_deleted OR r.is_deleted) AS is_deleted
    FROM staging.stg_supplier s
    JOIN staging.stg_nation n ON n.n_nationkey = s.s_nationkey
    JOIN staging.stg_region r ON r.r_regionkey = n.n_regionkey
  """,
}

DIM_PART_SPEC = {
    "schema": "marts_kimball",
    "table": "dim_part",
    "surrogate_key": "part_sk",
    "business_keys": [{"name": "p_partkey", "sql_type": "INTEGER"}],
    "attributes": [
        {"name": "p_name", "sql_type": "VARCHAR(55)"},
        {"name": "p_mfgr", "sql_type": "VARCHAR(25)"},
        {"name": "p_brand", "sql_type": "VARCHAR(10)"},
        {"name": "p_type", "sql_type": "VARCHAR(25)"},
        {"name": "p_size", "sql_type": "INTEGER"},
        {"name": "p_container", "sql_type": "VARCHAR(10)"},
        {"name": "p_retailprice", "sql_type": "NUMERIC(15,2)"},
        {"name": "p_comment", "sql_type": "VARCHAR(23)"},
    ],
    "source_sql": """
    SELECT
      p_partkey,
      p_name,
      p_mfgr,
      p_brand,
      p_type,
      p_size,
      p_container,
      p_retailprice,
      p_comment,
      event_ts,
      is_deleted
    FROM staging.stg_part
  """,
}

FACT_ORDERS_SQL = """
  DROP TABLE IF EXISTS marts_kimball.fact_orders CASCADE;
  CREATE TABLE marts_kimball.fact_orders AS
  WITH line_agg AS (
    SELECT
      l_orderkey,
      COUNT(*) AS lineitem_count,
      SUM(l_quantity)::NUMERIC(18,2) AS total_quantity,
      SUM(l_extendedprice)::NUMERIC(18,2) AS gross_extended_price,
      SUM(l_extendedprice * (1 - l_discount))::NUMERIC(18,4) AS discounted_revenue,
      SUM(l_extendedprice * (1 - l_discount) * (1 + l_tax))::NUMERIC(18,4) AS net_taxed_charge
    FROM staging.stg_lineitem
    WHERE NOT is_deleted
    GROUP BY l_orderkey
  )
  SELECT
    o.o_orderkey,
    dc.customer_sk,
    o.o_custkey,
    TO_CHAR(o.o_orderdate, 'YYYYMMDD')::INTEGER AS order_date_key,
    o.o_orderdate,
    o.o_orderstatus,
    o.o_orderpriority,
    o.o_clerk,
    o.o_shippriority,
    o.o_totalprice,
    COALESCE(la.lineitem_count, 0) AS lineitem_count,
    COALESCE(la.total_quantity, 0)::NUMERIC(18,2) AS total_quantity,
    COALESCE(la.gross_extended_price, 0)::NUMERIC(18,2) AS gross_extended_price,
    COALESCE(la.discounted_revenue, 0)::NUMERIC(18,4) AS discounted_revenue,
    COALESCE(la.net_taxed_charge, 0)::NUMERIC(18,4) AS net_taxed_charge
  FROM staging.stg_orders o
  JOIN marts_kimball.dim_customer dc
    ON dc.c_custkey = o.o_custkey AND dc.is_current = TRUE
  LEFT JOIN line_agg la
    ON la.l_orderkey = o.o_orderkey
  WHERE NOT o.is_deleted;
  ALTER TABLE marts_kimball.fact_orders ADD PRIMARY KEY (o_orderkey);
  CREATE INDEX IF NOT EXISTS idx_fact_orders_cust_sk ON marts_kimball.fact_orders (customer_sk);
  CREATE INDEX IF NOT EXISTS idx_fact_orders_date_key ON marts_kimball.fact_orders (order_date_key);
"""

FACT_LINEITEM_SQL = """
  DROP TABLE IF EXISTS marts_kimball.fact_lineitem CASCADE;
  CREATE TABLE marts_kimball.fact_lineitem AS
  SELECT
    l.l_orderkey,
    l.l_linenumber,
    dc.customer_sk,
    ds.supplier_sk,
    dp.part_sk,
    o.o_custkey,
    l.l_partkey,
    l.l_suppkey,
    TO_CHAR(o.o_orderdate, 'YYYYMMDD')::INTEGER AS order_date_key,
    TO_CHAR(l.l_shipdate, 'YYYYMMDD')::INTEGER AS ship_date_key,
    TO_CHAR(l.l_commitdate, 'YYYYMMDD')::INTEGER AS commit_date_key,
    TO_CHAR(l.l_receiptdate, 'YYYYMMDD')::INTEGER AS receipt_date_key,
    o.o_orderdate,
    l.l_shipdate,
    l.l_commitdate,
    l.l_receiptdate,
    o.o_orderstatus,
    o.o_orderpriority,
    o.o_shippriority,
    l.l_returnflag,
    l.l_linestatus,
    l.l_shipinstruct,
    l.l_shipmode,
    l.l_quantity,
    l.l_extendedprice,
    l.l_discount,
    l.l_tax,
    ps.ps_supplycost,
    (l.l_extendedprice * (1 - l.l_discount))::NUMERIC(18,4) AS discounted_revenue,
    (l.l_extendedprice * (1 - l.l_discount) * (1 + l.l_tax))::NUMERIC(18,4) AS net_taxed_charge,
    (ps.ps_supplycost * l.l_quantity)::NUMERIC(18,4) AS total_supply_cost,
    ((l.l_extendedprice * (1 - l.l_discount)) - (ps.ps_supplycost * l.l_quantity))::NUMERIC(18,4) AS gross_margin
  FROM staging.stg_lineitem l
  JOIN staging.stg_orders o
    ON o.o_orderkey = l.l_orderkey AND NOT o.is_deleted
  JOIN staging.stg_partsupp ps
    ON ps.ps_partkey = l.l_partkey AND ps.ps_suppkey = l.l_suppkey AND NOT ps.is_deleted
  JOIN marts_kimball.dim_customer dc
    ON dc.c_custkey = o.o_custkey AND dc.is_current = TRUE
  JOIN marts_kimball.dim_supplier ds
    ON ds.s_suppkey = l.l_suppkey AND ds.is_current = TRUE
  JOIN marts_kimball.dim_part dp
    ON dp.p_partkey = l.l_partkey AND dp.is_current = TRUE
  WHERE NOT l.is_deleted;
  ALTER TABLE marts_kimball.fact_lineitem ADD PRIMARY KEY (l_orderkey, l_linenumber);
  CREATE INDEX IF NOT EXISTS idx_fact_lineitem_ship_date ON marts_kimball.fact_lineitem (ship_date_key);
  CREATE INDEX IF NOT EXISTS idx_fact_lineitem_order_date ON marts_kimball.fact_lineitem (order_date_key);
  CREATE INDEX IF NOT EXISTS idx_fact_lineitem_cust_sk ON marts_kimball.fact_lineitem (customer_sk);
  CREATE INDEX IF NOT EXISTS idx_fact_lineitem_supp_sk ON marts_kimball.fact_lineitem (supplier_sk);
  CREATE INDEX IF NOT EXISTS idx_fact_lineitem_part_sk ON marts_kimball.fact_lineitem (part_sk);
"""


def _count_rows(conn, sql: str, table: str) -> dict[str, int]:
    def run(tx):
        db.query(tx, sql)
        result = db.query(tx, f"SELECT COUNT(*) AS cnt FROM {table}")
        return {"rows": result[0]["cnt"]}

    return db.with_transaction(conn, run)


def dag_nodes() -> list[dict]:
    return [
        {
            "name": "kimball.dim_date",
            "deps": ["staging.stg_orders", "staging.stg_lineitem"],
            "run": lambda conn: _count_rows(
                conn, DIM_DATE_SQL, "marts_kimball.dim_date"
            ),
        },
        {
            "name": "kimball.dim_customer",
            "deps": ["staging.stg_customer", "staging.stg_nation", "staging.stg_region"],
            "run": lambda conn: scd2.sync_scd2_dimension(conn, DIM_CUSTOMER_SPEC),
        },
        {
            "name": "kimball.dim_supplier",
            "deps": ["staging.stg_supplier", "staging.stg_nation", "staging.stg_region"],
            "run": lambda conn: scd2.sync_scd2_dimension(conn, DIM_SUPPLIER_SPEC),
        },
        {
            "name": "kimball.dim_part",
            "deps": ["staging.stg_part"],
            "run": lambda conn: scd2.sync_scd2_dimension(conn, DIM_PART_SPEC),
        },
        {
            "name": "kimball.fact_orders",
            "deps": [
                "kimball.dim_date",
                "kimball.dim_customer",
                "staging.stg_orders",
                "staging.stg_lineitem",
            ],
            "run": lambda conn: _count_rows(
                conn, FACT_ORDERS_SQL, "marts_kimball.fact_orders"
            ),
        },
        {
            "name": "kimball.fact_lineitem",
            "deps": [
                "kimball.dim_date",
                "kimball.dim_customer",
                "kimball.dim_supplier",
                "kimball.dim_part",
                "staging.stg_orders",
                "staging.stg_partsupp",
                "staging.stg_lineitem",
            ],
            "run": lambda conn: _count_rows(
                conn, FACT_LINEITEM_SQL, "marts_kimball.fact_lineitem"
            ),
        },
    ]
