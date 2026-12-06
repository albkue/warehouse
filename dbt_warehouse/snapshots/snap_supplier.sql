{% snapshot snap_supplier %}
{{
    config(
      target_schema='dbt_marts_kimball',
      unique_key='s_suppkey',
      strategy='check',
      check_cols=['s_name', 's_address', 's_phone', 's_acctbal', 's_comment', 'n_nationkey', 'n_name', 'r_regionkey', 'r_name'],
      invalidate_hard_deletes=True
    )
}}
SELECT
  s.s_suppkey,
  s.s_name,
  s.s_address,
  s.s_phone,
  s.s_acctbal,
  s.s_comment,
  n.n_nationkey,
  n.n_name,
  r.r_regionkey,
  r.r_name
FROM {{ ref('stg_supplier') }} s
JOIN {{ ref('stg_nation') }} n ON n.n_nationkey = s.s_nationkey AND NOT n.is_deleted
JOIN {{ ref('stg_region') }} r ON r.r_regionkey = n.n_regionkey AND NOT r.is_deleted
WHERE NOT s.is_deleted
{% endsnapshot %}
