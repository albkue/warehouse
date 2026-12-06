"""TPC-H Q1/Q3/Q5/Q6/Q10 SQL per architecture."""


def build_queries(edw: str, kim: str, bv: str) -> list[dict]:
    return [
    {
        "id": "Q1",
        "name": "Pricing Summary Report",
        "sqls": {
            "inmon": f"""
  SELECT
    l_returnflag,
    l_linestatus,
    SUM(l_quantity) AS sum_qty,
    SUM(l_extendedprice) AS sum_base_price,
    SUM(l_extendedprice * (1 - l_discount)) AS sum_disc_price,
    SUM(l_extendedprice * (1 - l_discount) * (1 + l_tax)) AS sum_charge,
    AVG(l_quantity) AS avg_qty,
    AVG(l_extendedprice) AS avg_price,
    AVG(l_discount) AS avg_disc,
    COUNT(*) AS count_order
  FROM {edw}.lineitem
  WHERE NOT is_deleted
    AND l_shipdate <= DATE '1998-09-02'
  GROUP BY l_returnflag, l_linestatus
  ORDER BY l_returnflag, l_linestatus

""",
            "kimball": f"""
  SELECT
    l_returnflag,
    l_linestatus,
    SUM(l_quantity) AS sum_qty,
    SUM(l_extendedprice) AS sum_base_price,
    SUM(discounted_revenue) AS sum_disc_price,
    SUM(net_taxed_charge) AS sum_charge,
    AVG(l_quantity) AS avg_qty,
    AVG(l_extendedprice) AS avg_price,
    AVG(l_discount) AS avg_disc,
    COUNT(*) AS count_order
  FROM {kim}.fact_lineitem
  WHERE l_shipdate <= DATE '1998-09-02'
  GROUP BY l_returnflag, l_linestatus
  ORDER BY l_returnflag, l_linestatus

""",
            "data_vault": f"""
  SELECT
    l_returnflag,
    l_linestatus,
    SUM(l_quantity) AS sum_qty,
    SUM(l_extendedprice) AS sum_base_price,
    SUM(l_extendedprice * (1 - l_discount)) AS sum_disc_price,
    SUM(l_extendedprice * (1 - l_discount) * (1 + l_tax)) AS sum_charge,
    AVG(l_quantity) AS avg_qty,
    AVG(l_extendedprice) AS avg_price,
    AVG(l_discount) AS avg_disc,
    COUNT(*) AS count_order
  FROM {bv}.vw_lineitem
  WHERE l_shipdate <= DATE '1998-09-02'
  GROUP BY l_returnflag, l_linestatus
  ORDER BY l_returnflag, l_linestatus

""",
        },
    },
    {
        "id": "Q3",
        "name": "Shipping Priority",
        "sqls": {
            "inmon": f"""
  SELECT
    l.l_orderkey,
    SUM(l.l_extendedprice * (1 - l.l_discount)) AS revenue,
    o.o_orderdate,
    o.o_shippriority
  FROM {edw}.customer c
  JOIN {edw}.orders o   ON c.c_custkey = o.o_custkey AND NOT o.is_deleted
  JOIN {edw}.lineitem l ON l.l_orderkey = o.o_orderkey AND NOT l.is_deleted
  WHERE NOT c.is_deleted
    AND c.c_mktsegment = 'BUILDING'
    AND o.o_orderdate < DATE '1995-03-15'
    AND l.l_shipdate > DATE '1995-03-15'
  GROUP BY l.l_orderkey, o.o_orderdate, o.o_shippriority
  ORDER BY revenue DESC, o.o_orderdate ASC
  LIMIT 10

""",
            "kimball": f"""
  SELECT
    f.l_orderkey,
    SUM(f.discounted_revenue) AS revenue,
    f.o_orderdate,
    f.o_shippriority
  FROM {kim}.fact_lineitem f
  JOIN {kim}.dim_customer c ON c.customer_sk = f.customer_sk
  WHERE c.c_mktsegment = 'BUILDING'
    AND f.o_orderdate < DATE '1995-03-15'
    AND f.l_shipdate > DATE '1995-03-15'
  GROUP BY f.l_orderkey, f.o_orderdate, f.o_shippriority
  ORDER BY revenue DESC, f.o_orderdate ASC
  LIMIT 10

""",
            "data_vault": f"""
  SELECT
    li.l_orderkey,
    SUM(li.l_extendedprice * (1 - li.l_discount)) AS revenue,
    o.o_orderdate,
    o.o_shippriority
  FROM {bv}.vw_customer c
  JOIN {bv}.vw_orders o    ON c.c_custkey = o.o_custkey
  JOIN {bv}.vw_lineitem li ON li.l_orderkey = o.o_orderkey
  WHERE c.c_mktsegment = 'BUILDING'
    AND o.o_orderdate < DATE '1995-03-15'
    AND li.l_shipdate > DATE '1995-03-15'
  GROUP BY li.l_orderkey, o.o_orderdate, o.o_shippriority
  ORDER BY revenue DESC, o.o_orderdate ASC
  LIMIT 10

""",
        },
    },
    {
        "id": "Q5",
        "name": "Local Supplier Volume",
        "sqls": {
            "inmon": f"""
  SELECT
    n.n_name,
    SUM(l.l_extendedprice * (1 - l.l_discount)) AS revenue
  FROM {edw}.customer c
  JOIN {edw}.orders o   ON c.c_custkey = o.o_custkey AND NOT o.is_deleted
  JOIN {edw}.lineitem l ON l.l_orderkey = o.o_orderkey AND NOT l.is_deleted
  JOIN {edw}.supplier s ON l.l_suppkey = s.s_suppkey AND NOT s.is_deleted
  JOIN {edw}.nation n   ON s.s_nationkey = n.n_nationkey AND NOT n.is_deleted
  JOIN {edw}.region r   ON n.n_regionkey = r.r_regionkey AND NOT r.is_deleted
  WHERE NOT c.is_deleted
    AND c.c_nationkey = s.s_nationkey
    AND r.r_name = 'ASIA'
    AND o.o_orderdate >= DATE '1994-01-01'
    AND o.o_orderdate < DATE '1995-01-01'
  GROUP BY n.n_name
  ORDER BY revenue DESC

""",
            "kimball": f"""
  SELECT
    s.n_name,
    SUM(f.discounted_revenue) AS revenue
  FROM {kim}.fact_lineitem f
  JOIN {kim}.dim_customer c ON c.customer_sk = f.customer_sk
  JOIN {kim}.dim_supplier s ON s.supplier_sk = f.supplier_sk
  WHERE c.n_nationkey = s.n_nationkey
    AND s.r_name = 'ASIA'
    AND f.o_orderdate >= DATE '1994-01-01'
    AND f.o_orderdate < DATE '1995-01-01'
  GROUP BY s.n_name
  ORDER BY revenue DESC

""",
            "data_vault": f"""
  SELECT
    customer_nation AS n_name,
    SUM(discounted_revenue) AS revenue
  FROM {bv}.vw_sales_analytics
  WHERE customer_nation = supplier_nation
    AND supplier_region = 'ASIA'
    AND o_orderdate >= DATE '1994-01-01'
    AND o_orderdate < DATE '1995-01-01'
  GROUP BY customer_nation
  ORDER BY revenue DESC

""",
        },
    },
    {
        "id": "Q6",
        "name": "Forecasting Revenue Change",
        "sqls": {
            "inmon": f"""
  SELECT
    COALESCE(SUM(l_extendedprice * l_discount), 0) AS revenue
  FROM {edw}.lineitem
  WHERE NOT is_deleted
    AND l_shipdate >= DATE '1994-01-01'
    AND l_shipdate < DATE '1995-01-01'
    AND l_discount BETWEEN 0.05 AND 0.07
    AND l_quantity < 24

""",
            "kimball": f"""
  SELECT
    COALESCE(SUM(l_extendedprice * l_discount), 0) AS revenue
  FROM {kim}.fact_lineitem
  WHERE l_shipdate >= DATE '1994-01-01'
    AND l_shipdate < DATE '1995-01-01'
    AND l_discount BETWEEN 0.05 AND 0.07
    AND l_quantity < 24

""",
            "data_vault": f"""
  SELECT
    COALESCE(SUM(l_extendedprice * l_discount), 0) AS revenue
  FROM {bv}.vw_lineitem
  WHERE l_shipdate >= DATE '1994-01-01'
    AND l_shipdate < DATE '1995-01-01'
    AND l_discount BETWEEN 0.05 AND 0.07
    AND l_quantity < 24

""",
        },
    },
    {
        "id": "Q10",
        "name": "Returned Item Reporting",
        "sqls": {
            "inmon": f"""
  SELECT
    c.c_custkey,
    c.c_name,
    SUM(l.l_extendedprice * (1 - l.l_discount)) AS revenue,
    c.c_acctbal,
    n.n_name,
    c.c_address,
    c.c_phone,
    c.c_comment
  FROM {edw}.customer c
  JOIN {edw}.orders o   ON c.c_custkey = o.o_custkey AND NOT o.is_deleted
  JOIN {edw}.lineitem l ON l.l_orderkey = o.o_orderkey AND NOT l.is_deleted
  JOIN {edw}.nation n   ON c.c_nationkey = n.n_nationkey AND NOT n.is_deleted
  WHERE NOT c.is_deleted
    AND o.o_orderdate >= DATE '1993-10-01'
    AND o.o_orderdate < DATE '1994-01-01'
    AND l.l_returnflag = 'R'
  GROUP BY c.c_custkey, c.c_name, c.c_acctbal, c.c_phone, n.n_name, c.c_address, c.c_comment
  ORDER BY revenue DESC
  LIMIT 20

""",
            "kimball": f"""
  SELECT
    c.c_custkey,
    c.c_name,
    SUM(f.discounted_revenue) AS revenue,
    c.c_acctbal,
    c.n_name,
    c.c_address,
    c.c_phone,
    c.c_comment
  FROM {kim}.fact_lineitem f
  JOIN {kim}.dim_customer c ON c.customer_sk = f.customer_sk
  WHERE f.o_orderdate >= DATE '1993-10-01'
    AND f.o_orderdate < DATE '1994-01-01'
    AND f.l_returnflag = 'R'
  GROUP BY c.c_custkey, c.c_name, c.c_acctbal, c.c_phone, c.n_name, c.c_address, c.c_comment
  ORDER BY revenue DESC
  LIMIT 20

""",
            "data_vault": f"""
  SELECT
    c.c_custkey,
    c.c_name,
    SUM(li.l_extendedprice * (1 - li.l_discount)) AS revenue,
    c.c_acctbal,
    n.n_name,
    c.c_address,
    c.c_phone,
    c.c_comment
  FROM {bv}.vw_customer c
  JOIN {bv}.vw_orders o    ON c.c_custkey = o.o_custkey
  JOIN {bv}.vw_lineitem li ON li.l_orderkey = o.o_orderkey
  JOIN {bv}.vw_nation n    ON c.c_nationkey = n.n_nationkey
  WHERE o.o_orderdate >= DATE '1993-10-01'
    AND o.o_orderdate < DATE '1994-01-01'
    AND li.l_returnflag = 'R'
  GROUP BY c.c_custkey, c.c_name, c.c_acctbal, c.c_phone, n.n_name, c.c_address, c.c_comment
  ORDER BY revenue DESC
  LIMIT 20

""",
        },
    },
    ]
