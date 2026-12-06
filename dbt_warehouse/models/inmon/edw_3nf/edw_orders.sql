{{ config(
    alias='orders',
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_edw_orders_pk ON {{ this }} (o_orderkey)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_edw_orders_cust ON {{ this }} (o_custkey)",
      "ANALYZE {{ this }}"
    ]
) }}

SELECT
  o_orderkey,
  o_custkey,
  o_orderstatus,
  o_totalprice,
  o_orderdate,
  o_orderpriority,
  o_clerk,
  o_shippriority,
  o_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_orders') }}
