{{ config(alias='supplier', post_hook=["ANALYZE {{ this }}"]) }}

SELECT
  s_suppkey,
  s_name,
  s_address,
  s_nationkey,
  s_phone,
  s_acctbal,
  s_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_supplier') }}
