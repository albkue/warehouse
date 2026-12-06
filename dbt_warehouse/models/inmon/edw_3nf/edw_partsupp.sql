{{ config(
    alias='partsupp',
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_edw_partsupp_pk ON {{ this }} (ps_partkey, ps_suppkey)",
      "ANALYZE {{ this }}"
    ]
) }}

SELECT
  ps_partkey,
  ps_suppkey,
  ps_availqty,
  ps_supplycost,
  ps_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_partsupp') }}
