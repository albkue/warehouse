SELECT
  li.l_orderkey,
  li.l_linenumber,
  ord.o_orderdate,
  ord.o_orderstatus,
  ord.o_orderpriority,
  c.c_custkey,
  c.c_name AS customer_name,
  c.c_mktsegment,
  cn.n_name AS customer_nation,
  cr.r_name AS customer_region,
  s.s_suppkey,
  s.s_name AS supplier_name,
  sn.n_name AS supplier_nation,
  sr.r_name AS supplier_region,
  p.p_partkey,
  p.p_mfgr,
  li.l_shipdate,
  li.l_returnflag,
  li.l_linestatus,
  li.l_shipmode,
  li.l_quantity,
  li.l_extendedprice,
  li.l_discount,
  li.l_tax,
  ps.ps_supplycost,
  (li.l_extendedprice * (1 - li.l_discount))::NUMERIC(18,4) AS discounted_revenue,
  (li.l_extendedprice * (1 - li.l_discount) * (1 + li.l_tax))::NUMERIC(18,4) AS net_taxed_charge,
  (ps.ps_supplycost * li.l_quantity)::NUMERIC(18,4) AS total_supply_cost
FROM {{ ref('vw_lineitem') }} li
JOIN {{ ref('vw_orders') }} ord     ON ord.o_orderkey = li.l_orderkey
JOIN {{ ref('vw_customer') }} c     ON c.c_custkey = ord.o_custkey
JOIN {{ ref('vw_nation') }} cn      ON cn.n_nationkey = c.c_nationkey
JOIN {{ ref('vw_region') }} cr      ON cr.r_regionkey = cn.n_regionkey
JOIN {{ ref('vw_partsupp') }} ps    ON ps.ps_partkey = li.l_partkey AND ps.ps_suppkey = li.l_suppkey
JOIN {{ ref('vw_part') }} p         ON p.p_partkey = ps.ps_partkey
JOIN {{ ref('vw_supplier') }} s     ON s.s_suppkey = ps.ps_suppkey
JOIN {{ ref('vw_nation') }} sn      ON sn.n_nationkey = s.s_nationkey
JOIN {{ ref('vw_region') }} sr      ON sr.r_regionkey = sn.n_regionkey
