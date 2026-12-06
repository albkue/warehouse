{{ config(
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_dim_supplier_sk ON {{ this }} (supplier_sk)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_dim_supplier_bk ON {{ this }} (s_suppkey, is_current)"
    ]
) }}

SELECT
  dbt_scd_id AS supplier_sk,
  s_suppkey,
  s_name,
  s_address,
  s_phone,
  s_acctbal,
  s_comment,
  n_nationkey,
  n_name,
  r_regionkey,
  r_name,
  dbt_valid_from AS valid_from,
  dbt_valid_to AS valid_to,
  (dbt_valid_to IS NULL) AS is_current
FROM {{ ref('snap_supplier') }}
