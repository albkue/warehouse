WITH latest AS (
  SELECT DISTINCT ON (hk_lineitem) *
  FROM {{ ref('sat_lineitem') }}
  ORDER BY hk_lineitem, load_datetime DESC
)
SELECT
  l.hk_lineitem, l.hk_orders, l.hk_part, l.hk_supplier, l.hk_partsupp,
  s.l_orderkey, s.l_partkey, s.l_suppkey, s.l_linenumber,
  s.l_quantity, s.l_extendedprice, s.l_discount, s.l_tax,
  s.l_returnflag, s.l_linestatus, s.l_shipdate, s.l_commitdate, s.l_receiptdate,
  s.l_shipinstruct, s.l_shipmode, s.l_comment, s.load_datetime
FROM {{ ref('link_lineitem') }} l
JOIN latest s ON s.hk_lineitem = l.hk_lineitem
WHERE NOT s.is_deleted
