WITH latest AS (
  SELECT DISTINCT ON (hk_orders) *
  FROM {{ ref('sat_orders') }}
  ORDER BY hk_orders, load_datetime DESC
)
SELECT h.hk_orders, h.o_orderkey, s.o_custkey, s.o_orderstatus, s.o_totalprice, s.o_orderdate, s.o_orderpriority, s.o_clerk, s.o_shippriority, s.o_comment, s.load_datetime
FROM {{ ref('hub_orders') }} h
JOIN latest s ON s.hk_orders = h.hk_orders
WHERE NOT s.is_deleted
