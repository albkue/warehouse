{{ config(
    materialized='table',
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_bridge_ol_pk ON {{ this }} (hk_lineitem)"]
) }}

WITH latest_orders AS (
  SELECT DISTINCT ON (hk_orders)
    hk_orders, o_orderdate, is_deleted
  FROM {{ ref('sat_orders') }}
  ORDER BY hk_orders, load_datetime DESC
),
latest_lineitem AS (
  SELECT DISTINCT ON (hk_lineitem)
    hk_lineitem, l_linenumber, l_shipdate, is_deleted
  FROM {{ ref('sat_lineitem') }}
  ORDER BY hk_lineitem, load_datetime DESC
)
SELECT
  ll.hk_lineitem,
  ll.hk_orders,
  loc.hk_customer,
  ll.hk_part,
  ll.hk_supplier,
  ll.hk_partsupp,
  ho.o_orderkey,
  sl.l_linenumber,
  so.o_orderdate,
  sl.l_shipdate
FROM {{ ref('link_lineitem') }} ll
JOIN {{ ref('hub_orders') }} ho ON ho.hk_orders = ll.hk_orders
JOIN {{ ref('link_order_customer') }} loc ON loc.hk_orders = ll.hk_orders
JOIN latest_orders so ON so.hk_orders = ll.hk_orders
JOIN latest_lineitem sl ON sl.hk_lineitem = ll.hk_lineitem
WHERE NOT so.is_deleted AND NOT sl.is_deleted
