{{ config(
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_dim_part_sk ON {{ this }} (part_sk)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_dim_part_bk ON {{ this }} (p_partkey, is_current)"
    ]
) }}

SELECT
  dbt_scd_id AS part_sk,
  p_partkey,
  p_name,
  p_mfgr,
  p_brand,
  p_type,
  p_size,
  p_container,
  p_retailprice,
  p_comment,
  dbt_valid_from AS valid_from,
  dbt_valid_to AS valid_to,
  (dbt_valid_to IS NULL) AS is_current
FROM {{ ref('snap_part') }}
