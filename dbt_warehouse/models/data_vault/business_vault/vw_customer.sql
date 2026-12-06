WITH latest AS (
  SELECT DISTINCT ON (hk_customer) *
  FROM {{ ref('sat_customer') }}
  ORDER BY hk_customer, load_datetime DESC
)
SELECT h.hk_customer, h.c_custkey, s.c_name, s.c_address, s.c_nationkey, s.c_phone, s.c_acctbal, s.c_mktsegment, s.c_comment, s.load_datetime
FROM {{ ref('hub_customer') }} h
JOIN latest s ON s.hk_customer = h.hk_customer
WHERE NOT s.is_deleted
