WITH latest AS (
  SELECT DISTINCT ON (hk_supplier) *
  FROM {{ ref('sat_supplier') }}
  ORDER BY hk_supplier, load_datetime DESC
)
SELECT h.hk_supplier, h.s_suppkey, s.s_name, s.s_address, s.s_nationkey, s.s_phone, s.s_acctbal, s.s_comment, s.load_datetime
FROM {{ ref('hub_supplier') }} h
JOIN latest s ON s.hk_supplier = h.hk_supplier
WHERE NOT s.is_deleted
