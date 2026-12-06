{{ config(alias='nation') }}

SELECT
  n_nationkey,
  n_name,
  n_regionkey,
  n_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_nation') }}
