{{ config(alias='customer', post_hook=["ANALYZE {{ this }}"]) }}

SELECT
  c_custkey,
  c_name,
  c_address,
  c_nationkey,
  c_phone,
  c_acctbal,
  c_mktsegment,
  c_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_customer') }}
