WITH latest AS (
  SELECT DISTINCT ON (hk_part) *
  FROM {{ ref('sat_part') }}
  ORDER BY hk_part, load_datetime DESC
)
SELECT h.hk_part, h.p_partkey, s.p_name, s.p_mfgr, s.p_brand, s.p_type, s.p_size, s.p_container, s.p_retailprice, s.p_comment, s.load_datetime
FROM {{ ref('hub_part') }} h
JOIN latest s ON s.hk_part = h.hk_part
WHERE NOT s.is_deleted
