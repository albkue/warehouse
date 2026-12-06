{{ config(
    post_hook=[
      "CREATE INDEX IF NOT EXISTS idx_dbt_dim_customer_sk ON {{ this }} (customer_sk)",
      "CREATE INDEX IF NOT EXISTS idx_dbt_dim_customer_bk ON {{ this }} (c_custkey, is_current)"
    ]
) }}

SELECT
  dbt_scd_id AS customer_sk,
  c_custkey,
  c_name,
  c_address,
  c_phone,
  c_acctbal,
  c_mktsegment,
  c_comment,
  n_nationkey,
  n_name,
  r_regionkey,
  r_name,
  dbt_valid_from AS valid_from,
  dbt_valid_to AS valid_to,
  (dbt_valid_to IS NULL) AS is_current
FROM {{ ref('snap_customer') }}
