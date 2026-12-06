{{ config(
    alias='lineitem',
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_edw_lineitem_pk ON {{ this }} (l_orderkey, l_linenumber)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_edw_lineitem_ship ON {{ this }} (l_shipdate)",
      "ANALYZE {{ this }}"
    ]
) }}

SELECT
  l_orderkey,
  l_partkey,
  l_suppkey,
  l_linenumber,
  l_quantity,
  l_extendedprice,
  l_discount,
  l_tax,
  l_returnflag,
  l_linestatus,
  l_shipdate,
  l_commitdate,
  l_receiptdate,
  l_shipinstruct,
  l_shipmode,
  l_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_lineitem') }}
