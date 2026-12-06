WITH latest AS (
  SELECT DISTINCT ON (hk_partsupp) *
  FROM {{ ref('sat_partsupp') }}
  ORDER BY hk_partsupp, load_datetime DESC
)
SELECT l.hk_partsupp, l.hk_part, l.hk_supplier, s.ps_partkey, s.ps_suppkey, s.ps_availqty, s.ps_supplycost, s.ps_comment, s.load_datetime
FROM {{ ref('link_partsupp') }} l
JOIN latest s ON s.hk_partsupp = l.hk_partsupp
WHERE NOT s.is_deleted
