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
FROM {{ ref('edw_lineitem') }} l
JOIN {{ ref('edw_orders') }} o   ON o.o_orderkey = l.l_orderkey AND NOT o.is_deleted
JOIN {{ ref('edw_customer') }} c ON c.c_custkey = o.o_custkey AND NOT c.is_deleted
JOIN {{ ref('edw_nation') }} cn  ON cn.n_nationkey = c.c_nationkey AND NOT cn.is_deleted
JOIN {{ ref('edw_region') }} cr  ON cr.r_regionkey = cn.n_regionkey AND NOT cr.is_deleted
WHERE NOT l.is_deleted
