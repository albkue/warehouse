{{ config(
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_orders_pk ON {{ this }} (o_orderkey)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_orders_cust ON {{ this }} (customer_sk)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_fact_orders_date ON {{ this }} (order_date_key)"
    ]
) }}

WITH line_agg AS (
  SELECT
    l_orderkey,
    COUNT(*) AS lineitem_count,
    SUM(l_quantity)::NUMERIC(18,2) AS total_quantity,
    SUM(l_extendedprice)::NUMERIC(18,2) AS gross_extended_price,
    SUM(l_extendedprice * (1 - l_discount))::NUMERIC(18,4) AS discounted_revenue,
    SUM(l_extendedprice * (1 - l_discount) * (1 + l_tax))::NUMERIC(18,4) AS net_taxed_charge
  FROM {{ ref('stg_lineitem') }}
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
FROM {{ ref('stg_orders') }} o
JOIN {{ ref('dim_customer') }} dc
  ON dc.c_custkey = o.o_custkey AND dc.is_current = TRUE
LEFT JOIN line_agg la
  ON la.l_orderkey = o.o_orderkey
WHERE NOT o.is_deleted
