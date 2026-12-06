from warehouse_etl import db


EDW_DDL = """
CREATE SCHEMA IF NOT EXISTS edw_3nf;
CREATE SCHEMA IF NOT EXISTS marts_inmon;

CREATE TABLE IF NOT EXISTS edw_3nf.region (
    r_regionkey INTEGER PRIMARY KEY,
    r_name      VARCHAR(25) NOT NULL,
    r_comment   VARCHAR(152),
    is_deleted  BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at  TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS edw_3nf.nation (
    n_nationkey INTEGER PRIMARY KEY,
    n_name      VARCHAR(25) NOT NULL,
    n_regionkey INTEGER NOT NULL REFERENCES edw_3nf.region(r_regionkey),
    n_comment   VARCHAR(152),
    is_deleted  BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at  TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS edw_3nf.supplier (
    s_suppkey   INTEGER PRIMARY KEY,
    s_name      VARCHAR(25) NOT NULL,
    s_address   VARCHAR(40) NOT NULL,
    s_nationkey INTEGER NOT NULL REFERENCES edw_3nf.nation(n_nationkey),
    s_phone     VARCHAR(15) NOT NULL,
    s_acctbal   NUMERIC(15,2) NOT NULL,
    s_comment   VARCHAR(101) NOT NULL,
    is_deleted  BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at  TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS edw_3nf.customer (
    c_custkey    INTEGER PRIMARY KEY,
    c_name       VARCHAR(25) NOT NULL,
    c_address    VARCHAR(40) NOT NULL,
    c_nationkey  INTEGER NOT NULL REFERENCES edw_3nf.nation(n_nationkey),
    c_phone      VARCHAR(15) NOT NULL,
    c_acctbal    NUMERIC(15,2) NOT NULL,
    c_mktsegment VARCHAR(10) NOT NULL,
    c_comment    VARCHAR(117) NOT NULL,
    is_deleted   BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at   TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS edw_3nf.part (
    p_partkey     INTEGER PRIMARY KEY,
    p_name        VARCHAR(55) NOT NULL,
    p_mfgr        VARCHAR(25) NOT NULL,
    p_brand       VARCHAR(10) NOT NULL,
    p_type        VARCHAR(25) NOT NULL,
    p_size        INTEGER NOT NULL,
    p_container   VARCHAR(10) NOT NULL,
    p_retailprice NUMERIC(15,2) NOT NULL,
    p_comment     VARCHAR(23) NOT NULL,
    is_deleted    BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at    TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS edw_3nf.partsupp (
    ps_partkey    INTEGER NOT NULL REFERENCES edw_3nf.part(p_partkey),
    ps_suppkey    INTEGER NOT NULL REFERENCES edw_3nf.supplier(s_suppkey),
    ps_availqty   INTEGER NOT NULL,
    ps_supplycost NUMERIC(15,2) NOT NULL,
    ps_comment    VARCHAR(199) NOT NULL,
    is_deleted    BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at    TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (ps_partkey, ps_suppkey)
);

CREATE TABLE IF NOT EXISTS edw_3nf.orders (
    o_orderkey      INTEGER PRIMARY KEY,
    o_custkey       INTEGER NOT NULL REFERENCES edw_3nf.customer(c_custkey),
    o_orderstatus   VARCHAR(1) NOT NULL,
    o_totalprice    NUMERIC(15,2) NOT NULL,
    o_orderdate     DATE NOT NULL,
    o_orderpriority VARCHAR(15) NOT NULL,
    o_clerk         VARCHAR(15) NOT NULL,
    o_shippriority  INTEGER NOT NULL,
    o_comment       VARCHAR(79) NOT NULL,
    is_deleted      BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at      TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS edw_3nf.lineitem (
    l_orderkey      INTEGER NOT NULL REFERENCES edw_3nf.orders(o_orderkey),
    l_partkey       INTEGER NOT NULL,
    l_suppkey       INTEGER NOT NULL,
    l_linenumber    INTEGER NOT NULL,
    l_quantity      NUMERIC(15,2) NOT NULL,
    l_extendedprice NUMERIC(15,2) NOT NULL,
    l_discount      NUMERIC(15,2) NOT NULL,
    l_tax           NUMERIC(15,2) NOT NULL,
    l_returnflag    VARCHAR(1) NOT NULL,
    l_linestatus    VARCHAR(1) NOT NULL,
    l_shipdate      DATE NOT NULL,
    l_commitdate    DATE NOT NULL,
    l_receiptdate   DATE NOT NULL,
    l_shipinstruct  VARCHAR(25) NOT NULL,
    l_shipmode      VARCHAR(10) NOT NULL,
    l_comment       VARCHAR(44) NOT NULL,
    is_deleted      BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at      TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (l_orderkey, l_linenumber),
    FOREIGN KEY (l_partkey, l_suppkey) REFERENCES edw_3nf.partsupp(ps_partkey, ps_suppkey)
);
"""

EDW_UPSERTS = (
    """
    INSERT INTO edw_3nf.region (r_regionkey, r_name, r_comment, is_deleted, updated_at)
    SELECT r_regionkey, r_name, r_comment, is_deleted, event_ts
    FROM staging.stg_region
    ON CONFLICT (r_regionkey) DO UPDATE SET
      r_name = EXCLUDED.r_name,
      r_comment = EXCLUDED.r_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.region.r_name, edw_3nf.region.r_comment, edw_3nf.region.is_deleted)
          IS DISTINCT FROM (EXCLUDED.r_name, EXCLUDED.r_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.nation (n_nationkey, n_name, n_regionkey, n_comment, is_deleted, updated_at)
    SELECT n_nationkey, n_name, n_regionkey, n_comment, is_deleted, event_ts
    FROM staging.stg_nation
    ON CONFLICT (n_nationkey) DO UPDATE SET
      n_name = EXCLUDED.n_name,
      n_regionkey = EXCLUDED.n_regionkey,
      n_comment = EXCLUDED.n_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.nation.n_name, edw_3nf.nation.n_regionkey, edw_3nf.nation.n_comment, edw_3nf.nation.is_deleted)
          IS DISTINCT FROM (EXCLUDED.n_name, EXCLUDED.n_regionkey, EXCLUDED.n_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.supplier (s_suppkey, s_name, s_address, s_nationkey, s_phone, s_acctbal, s_comment, is_deleted, updated_at)
    SELECT s_suppkey, s_name, s_address, s_nationkey, s_phone, s_acctbal, s_comment, is_deleted, event_ts
    FROM staging.stg_supplier
    ON CONFLICT (s_suppkey) DO UPDATE SET
      s_name = EXCLUDED.s_name,
      s_address = EXCLUDED.s_address,
      s_nationkey = EXCLUDED.s_nationkey,
      s_phone = EXCLUDED.s_phone,
      s_acctbal = EXCLUDED.s_acctbal,
      s_comment = EXCLUDED.s_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.supplier.s_name, edw_3nf.supplier.s_address, edw_3nf.supplier.s_nationkey, edw_3nf.supplier.s_phone, edw_3nf.supplier.s_acctbal, edw_3nf.supplier.s_comment, edw_3nf.supplier.is_deleted)
          IS DISTINCT FROM (EXCLUDED.s_name, EXCLUDED.s_address, EXCLUDED.s_nationkey, EXCLUDED.s_phone, EXCLUDED.s_acctbal, EXCLUDED.s_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.customer (c_custkey, c_name, c_address, c_nationkey, c_phone, c_acctbal, c_mktsegment, c_comment, is_deleted, updated_at)
    SELECT c_custkey, c_name, c_address, c_nationkey, c_phone, c_acctbal, c_mktsegment, c_comment, is_deleted, event_ts
    FROM staging.stg_customer
    ON CONFLICT (c_custkey) DO UPDATE SET
      c_name = EXCLUDED.c_name,
      c_address = EXCLUDED.c_address,
      c_nationkey = EXCLUDED.c_nationkey,
      c_phone = EXCLUDED.c_phone,
      c_acctbal = EXCLUDED.c_acctbal,
      c_mktsegment = EXCLUDED.c_mktsegment,
      c_comment = EXCLUDED.c_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.customer.c_name, edw_3nf.customer.c_address, edw_3nf.customer.c_nationkey, edw_3nf.customer.c_phone, edw_3nf.customer.c_acctbal, edw_3nf.customer.c_mktsegment, edw_3nf.customer.c_comment, edw_3nf.customer.is_deleted)
          IS DISTINCT FROM (EXCLUDED.c_name, EXCLUDED.c_address, EXCLUDED.c_nationkey, EXCLUDED.c_phone, EXCLUDED.c_acctbal, EXCLUDED.c_mktsegment, EXCLUDED.c_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.part (p_partkey, p_name, p_mfgr, p_brand, p_type, p_size, p_container, p_retailprice, p_comment, is_deleted, updated_at)
    SELECT p_partkey, p_name, p_mfgr, p_brand, p_type, p_size, p_container, p_retailprice, p_comment, is_deleted, event_ts
    FROM staging.stg_part
    ON CONFLICT (p_partkey) DO UPDATE SET
      p_name = EXCLUDED.p_name,
      p_mfgr = EXCLUDED.p_mfgr,
      p_brand = EXCLUDED.p_brand,
      p_type = EXCLUDED.p_type,
      p_size = EXCLUDED.p_size,
      p_container = EXCLUDED.p_container,
      p_retailprice = EXCLUDED.p_retailprice,
      p_comment = EXCLUDED.p_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.part.p_name, edw_3nf.part.p_mfgr, edw_3nf.part.p_brand, edw_3nf.part.p_type, edw_3nf.part.p_size, edw_3nf.part.p_container, edw_3nf.part.p_retailprice, edw_3nf.part.p_comment, edw_3nf.part.is_deleted)
          IS DISTINCT FROM (EXCLUDED.p_name, EXCLUDED.p_mfgr, EXCLUDED.p_brand, EXCLUDED.p_type, EXCLUDED.p_size, EXCLUDED.p_container, EXCLUDED.p_retailprice, EXCLUDED.p_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.partsupp (ps_partkey, ps_suppkey, ps_availqty, ps_supplycost, ps_comment, is_deleted, updated_at)
    SELECT ps_partkey, ps_suppkey, ps_availqty, ps_supplycost, ps_comment, is_deleted, event_ts
    FROM staging.stg_partsupp
    ON CONFLICT (ps_partkey, ps_suppkey) DO UPDATE SET
      ps_availqty = EXCLUDED.ps_availqty,
      ps_supplycost = EXCLUDED.ps_supplycost,
      ps_comment = EXCLUDED.ps_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.partsupp.ps_availqty, edw_3nf.partsupp.ps_supplycost, edw_3nf.partsupp.ps_comment, edw_3nf.partsupp.is_deleted)
          IS DISTINCT FROM (EXCLUDED.ps_availqty, EXCLUDED.ps_supplycost, EXCLUDED.ps_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.orders (o_orderkey, o_custkey, o_orderstatus, o_totalprice, o_orderdate, o_orderpriority, o_clerk, o_shippriority, o_comment, is_deleted, updated_at)
    SELECT o_orderkey, o_custkey, o_orderstatus, o_totalprice, o_orderdate, o_orderpriority, o_clerk, o_shippriority, o_comment, is_deleted, event_ts
    FROM staging.stg_orders
    ON CONFLICT (o_orderkey) DO UPDATE SET
      o_custkey = EXCLUDED.o_custkey,
      o_orderstatus = EXCLUDED.o_orderstatus,
      o_totalprice = EXCLUDED.o_totalprice,
      o_orderdate = EXCLUDED.o_orderdate,
      o_orderpriority = EXCLUDED.o_orderpriority,
      o_clerk = EXCLUDED.o_clerk,
      o_shippriority = EXCLUDED.o_shippriority,
      o_comment = EXCLUDED.o_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.orders.o_custkey, edw_3nf.orders.o_orderstatus, edw_3nf.orders.o_totalprice, edw_3nf.orders.o_orderdate, edw_3nf.orders.o_orderpriority, edw_3nf.orders.o_clerk, edw_3nf.orders.o_shippriority, edw_3nf.orders.o_comment, edw_3nf.orders.is_deleted)
          IS DISTINCT FROM (EXCLUDED.o_custkey, EXCLUDED.o_orderstatus, EXCLUDED.o_totalprice, EXCLUDED.o_orderdate, EXCLUDED.o_orderpriority, EXCLUDED.o_clerk, EXCLUDED.o_shippriority, EXCLUDED.o_comment, EXCLUDED.is_deleted);
  """,
    """
    INSERT INTO edw_3nf.lineitem (l_orderkey, l_partkey, l_suppkey, l_linenumber, l_quantity, l_extendedprice, l_discount, l_tax, l_returnflag, l_linestatus, l_shipdate, l_commitdate, l_receiptdate, l_shipinstruct, l_shipmode, l_comment, is_deleted, updated_at)
    SELECT l_orderkey, l_partkey, l_suppkey, l_linenumber, l_quantity, l_extendedprice, l_discount, l_tax, l_returnflag, l_linestatus, l_shipdate, l_commitdate, l_receiptdate, l_shipinstruct, l_shipmode, l_comment, is_deleted, event_ts
    FROM staging.stg_lineitem
    ON CONFLICT (l_orderkey, l_linenumber) DO UPDATE SET
      l_partkey = EXCLUDED.l_partkey,
      l_suppkey = EXCLUDED.l_suppkey,
      l_quantity = EXCLUDED.l_quantity,
      l_extendedprice = EXCLUDED.l_extendedprice,
      l_discount = EXCLUDED.l_discount,
      l_tax = EXCLUDED.l_tax,
      l_returnflag = EXCLUDED.l_returnflag,
      l_linestatus = EXCLUDED.l_linestatus,
      l_shipdate = EXCLUDED.l_shipdate,
      l_commitdate = EXCLUDED.l_commitdate,
      l_receiptdate = EXCLUDED.l_receiptdate,
      l_shipinstruct = EXCLUDED.l_shipinstruct,
      l_shipmode = EXCLUDED.l_shipmode,
      l_comment = EXCLUDED.l_comment,
      is_deleted = EXCLUDED.is_deleted,
      updated_at = EXCLUDED.updated_at
    WHERE (edw_3nf.lineitem.l_partkey, edw_3nf.lineitem.l_suppkey, edw_3nf.lineitem.l_quantity, edw_3nf.lineitem.l_extendedprice, edw_3nf.lineitem.l_discount, edw_3nf.lineitem.l_tax, edw_3nf.lineitem.l_returnflag, edw_3nf.lineitem.l_linestatus, edw_3nf.lineitem.l_shipdate, edw_3nf.lineitem.l_commitdate, edw_3nf.lineitem.l_receiptdate, edw_3nf.lineitem.l_shipinstruct, edw_3nf.lineitem.l_shipmode, edw_3nf.lineitem.l_comment, edw_3nf.lineitem.is_deleted)
          IS DISTINCT FROM (EXCLUDED.l_partkey, EXCLUDED.l_suppkey, EXCLUDED.l_quantity, EXCLUDED.l_extendedprice, EXCLUDED.l_discount, EXCLUDED.l_tax, EXCLUDED.l_returnflag, EXCLUDED.l_linestatus, EXCLUDED.l_shipdate, EXCLUDED.l_commitdate, EXCLUDED.l_receiptdate, EXCLUDED.l_shipinstruct, EXCLUDED.l_shipmode, EXCLUDED.l_comment, EXCLUDED.is_deleted);
  """,
)

MART_SALES_SQL = """
  DROP TABLE IF EXISTS marts_inmon.mart_sales CASCADE;
  CREATE TABLE marts_inmon.mart_sales AS
  SELECT
    l.l_orderkey,
    l.l_linenumber,
    o.o_orderdate,
    o.o_orderstatus,
    o.o_orderpriority,
    c.c_custkey,
    c.c_name AS customer_name,
    c.c_mktsegment,
    cn.n_nationkey AS customer_nationkey,
    cn.n_name AS customer_nation,
    cr.r_regionkey AS customer_regionkey,
    cr.r_name AS customer_region,
    l.l_partkey,
    l.l_suppkey,
    l.l_shipdate,
    l.l_shipmode,
    l.l_returnflag,
    l.l_linestatus,
    l.l_quantity,
    l.l_extendedprice,
    l.l_discount,
    (l.l_extendedprice * (1 - l.l_discount))::NUMERIC(18,4) AS discounted_revenue
  FROM edw_3nf.lineitem l
  JOIN edw_3nf.orders o    ON o.o_orderkey = l.l_orderkey AND NOT o.is_deleted
  JOIN edw_3nf.customer c  ON c.c_custkey = o.o_custkey AND NOT c.is_deleted
  JOIN edw_3nf.nation cn   ON cn.n_nationkey = c.c_nationkey AND NOT cn.is_deleted
  JOIN edw_3nf.region cr   ON cr.r_regionkey = cn.n_regionkey AND NOT cr.is_deleted
  WHERE NOT l.is_deleted;
  ALTER TABLE marts_inmon.mart_sales ADD PRIMARY KEY (l_orderkey, l_linenumber);
"""

MART_FINANCE_SQL = """
  DROP TABLE IF EXISTS marts_inmon.mart_finance_supply_chain CASCADE;
  CREATE TABLE marts_inmon.mart_finance_supply_chain AS
  SELECT
    l.l_orderkey,
    l.l_linenumber,
    o.o_orderdate,
    o.o_custkey,
    c.c_acctbal,
    s.s_suppkey,
    s.s_name AS supplier_name,
    s.s_acctbal,
    sn.n_nationkey AS supplier_nationkey,
    sn.n_name AS supplier_nation,
    sr.r_regionkey AS supplier_regionkey,
    sr.r_name AS supplier_region,
    p.p_partkey,
    p.p_mfgr,
    p.p_type,
    l.l_quantity,
    l.l_extendedprice,
    l.l_discount,
    l.l_tax,
    ps.ps_supplycost,
    (l.l_extendedprice * (1 - l.l_discount))::NUMERIC(18,4) AS discounted_revenue,
    (l.l_extendedprice * (1 - l.l_discount) * (1 + l.l_tax))::NUMERIC(18,4) AS net_taxed_charge,
    (ps.ps_supplycost * l.l_quantity)::NUMERIC(18,4) AS total_supply_cost,
    ((l.l_extendedprice * (1 - l.l_discount)) - (ps.ps_supplycost * l.l_quantity))::NUMERIC(18,4) AS gross_margin
  FROM edw_3nf.lineitem l
  JOIN edw_3nf.orders o    ON o.o_orderkey = l.l_orderkey AND NOT o.is_deleted
  JOIN edw_3nf.customer c  ON c.c_custkey = o.o_custkey AND NOT c.is_deleted
  JOIN edw_3nf.partsupp ps ON ps.ps_partkey = l.l_partkey AND ps.ps_suppkey = l.l_suppkey AND NOT ps.is_deleted
  JOIN edw_3nf.part p      ON p.p_partkey = ps.ps_partkey AND NOT p.is_deleted
  JOIN edw_3nf.supplier s  ON s.s_suppkey = ps.ps_suppkey AND NOT s.is_deleted
  JOIN edw_3nf.nation sn   ON sn.n_nationkey = s.s_nationkey AND NOT sn.is_deleted
  JOIN edw_3nf.region sr   ON sr.r_regionkey = sn.n_regionkey AND NOT sr.is_deleted
  WHERE NOT l.is_deleted;
  ALTER TABLE marts_inmon.mart_finance_supply_chain ADD PRIMARY KEY (l_orderkey, l_linenumber);
"""


def _count_rows(conn, sql: str, table: str) -> dict[str, int]:
    def run(tx):
        db.query(tx, sql)
        result = db.query(tx, f"SELECT COUNT(*) AS cnt FROM {table}")
        return {"rows": result[0]["cnt"]}

    return db.with_transaction(conn, run)


def dag_nodes() -> list[dict]:
    def build_edw(conn):
        def run(tx):
            db.query(tx, EDW_DDL)
            changed = sum(db.query(tx, sql).affected_rows for sql in EDW_UPSERTS)
            return {"changed": changed}

        return db.with_transaction(conn, run)

    return [
        {
            "name": "inmon.edw_3nf",
            "deps": [
                "staging.stg_region",
                "staging.stg_nation",
                "staging.stg_supplier",
                "staging.stg_customer",
                "staging.stg_part",
                "staging.stg_partsupp",
                "staging.stg_orders",
                "staging.stg_lineitem",
            ],
            "run": build_edw,
        },
        {
            "name": "inmon.mart_sales",
            "deps": ["inmon.edw_3nf"],
            "run": lambda conn: _count_rows(
                conn, MART_SALES_SQL, "marts_inmon.mart_sales"
            ),
        },
        {
            "name": "inmon.mart_finance_supply_chain",
            "deps": ["inmon.edw_3nf"],
            "run": lambda conn: _count_rows(
                conn,
                MART_FINANCE_SQL,
                "marts_inmon.mart_finance_supply_chain",
            ),
        },
    ]
