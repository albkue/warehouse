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
FROM {{ ref('edw_lineitem') }} l
JOIN {{ ref('edw_orders') }} o    ON o.o_orderkey = l.l_orderkey AND NOT o.is_deleted
JOIN {{ ref('edw_customer') }} c  ON c.c_custkey = o.o_custkey AND NOT c.is_deleted
JOIN {{ ref('edw_partsupp') }} ps ON ps.ps_partkey = l.l_partkey AND ps.ps_suppkey = l.l_suppkey AND NOT ps.is_deleted
JOIN {{ ref('edw_part') }} p      ON p.p_partkey = ps.ps_partkey AND NOT p.is_deleted
JOIN {{ ref('edw_supplier') }} s  ON s.s_suppkey = ps.ps_suppkey AND NOT s.is_deleted
JOIN {{ ref('edw_nation') }} sn   ON sn.n_nationkey = s.s_nationkey AND NOT sn.is_deleted
JOIN {{ ref('edw_region') }} sr   ON sr.r_regionkey = sn.n_regionkey AND NOT sr.is_deleted
WHERE NOT l.is_deleted
