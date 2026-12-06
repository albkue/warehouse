{{ config(alias='part', post_hook=["ANALYZE {{ this }}"]) }}

SELECT
  p_partkey,
  p_name,
  p_mfgr,
  p_brand,
  p_type,
  p_size,
  p_container,
  p_retailprice,
  p_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_part') }}
