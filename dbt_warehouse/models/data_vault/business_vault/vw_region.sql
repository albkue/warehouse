WITH latest AS (
  SELECT DISTINCT ON (hk_region) *
  FROM {{ ref('sat_region') }}
  ORDER BY hk_region, load_datetime DESC
)
SELECT h.hk_region, h.r_regionkey, s.r_name, s.r_comment, s.load_datetime
FROM {{ ref('hub_region') }} h
JOIN latest s ON s.hk_region = h.hk_region
WHERE NOT s.is_deleted
