{{ config(
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_lineitem_pk ON {{ this }} (l_orderkey, l_linenumber)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_lineitem_ship ON {{ this }} (ship_date_key)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_lineitem_order ON {{ this }} (order_date_key)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_lineitem_cust ON {{ this }} (customer_sk)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_lineitem_supp ON {{ this }} (supplier_sk)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_lineitem_part ON {{ this }} (part_sk)"
    ]
) }}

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
FROM {{ ref('stg_lineitem') }} l
JOIN {{ ref('stg_orders') }} o
  ON o.o_orderkey = l.l_orderkey AND NOT o.is_deleted
JOIN {{ ref('stg_partsupp') }} ps
  ON ps.ps_partkey = l.l_partkey AND ps.ps_suppkey = l.l_suppkey AND NOT ps.is_deleted
JOIN {{ ref('dim_customer') }} dc
  ON dc.c_custkey = o.o_custkey AND dc.is_current = TRUE
JOIN {{ ref('dim_supplier') }} ds
  ON ds.s_suppkey = l.l_suppkey AND ds.is_current = TRUE
JOIN {{ ref('dim_part') }} dp
  ON dp.p_partkey = l.l_partkey AND dp.is_current = TRUE
WHERE NOT l.is_deleted
