{% snapshot snap_customer %}
{{
    config(
      target_schema='dbt_marts_kimball',
      unique_key='c_custkey',
      strategy='check',
      check_cols=['c_name', 'c_address', 'c_phone', 'c_acctbal', 'c_mktsegment', 'c_comment', 'n_nationkey', 'n_name', 'r_regionkey', 'r_name'],
      invalidate_hard_deletes=True
    )
}}
SELECT
  c.c_custkey,
  c.c_name,
  c.c_address,
  c.c_phone,
  c.c_acctbal,
  c.c_mktsegment,
  c.c_comment,
  n.n_nationkey,
  n.n_name,
  r.r_regionkey,
  r.r_name
FROM {{ ref('stg_customer') }} c
JOIN {{ ref('stg_nation') }} n ON n.n_nationkey = c.c_nationkey AND NOT n.is_deleted
JOIN {{ ref('stg_region') }} r ON r.r_regionkey = n.n_regionkey AND NOT r.is_deleted
WHERE NOT c.is_deleted
{% endsnapshot %}
