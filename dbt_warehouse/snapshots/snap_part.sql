{% snapshot snap_part %}
{{
    config(
      target_schema='dbt_marts_kimball',
      unique_key='p_partkey',
      strategy='check',
      check_cols=['p_name', 'p_mfgr', 'p_brand', 'p_type', 'p_size', 'p_container', 'p_retailprice', 'p_comment'],
      invalidate_hard_deletes=True
    )
}}
SELECT
  p_partkey,
  p_name,
  p_mfgr,
  p_brand,
  p_type,
  p_size,
  p_container,
  p_retailprice,
  p_comment
FROM {{ ref('stg_part') }}
WHERE NOT is_deleted
{% endsnapshot %}
