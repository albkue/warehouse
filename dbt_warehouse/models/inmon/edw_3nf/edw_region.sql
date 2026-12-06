{{ config(alias='region') }}

SELECT
  r_regionkey,
  r_name,
  r_comment,
  is_deleted,
  event_ts AS updated_at
FROM {{ ref('stg_region') }}
