WITH latest AS (
  SELECT DISTINCT ON (hk_nation) *
  FROM {{ ref('sat_nation') }}
  ORDER BY hk_nation, load_datetime DESC
)
SELECT h.hk_nation, h.n_nationkey, s.n_name, s.n_regionkey, s.n_comment, s.load_datetime
FROM {{ ref('hub_nation') }} h
JOIN latest s ON s.hk_nation = h.hk_nation
WHERE NOT s.is_deleted
