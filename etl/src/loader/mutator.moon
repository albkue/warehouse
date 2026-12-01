db = require "db"

-- CDC workload generator on Source PostgreSQL:
--   RF1: new orders + lineitems   -> Debezium op 'c'
--   SCD2/attribute updates        -> Debezium op 'u'
--   RF2: delete orders+lineitems  -> Debezium op 'd' (+ tombstone)

RF1_ORDERS_SQL = [[
  INSERT INTO orders (o_orderkey, o_custkey, o_orderstatus, o_totalprice, o_orderdate,
                      o_orderpriority, o_clerk, o_shippriority, o_comment)
  SELECT m.mx + g, c.c_custkey, 'O', (g * 1000)::NUMERIC(15,2), CURRENT_DATE,
         '1-URGENT', 'Clerk#000000001', 0, 'RF1 new order'
  FROM (SELECT COALESCE(MAX(o_orderkey), 0) AS mx FROM orders) m
  CROSS JOIN generate_series(1, 10) g
  JOIN LATERAL (
    SELECT c_custkey FROM customer ORDER BY c_custkey OFFSET (g - 1) LIMIT 1
  ) c ON TRUE;
]]

RF1_LINEITEM_SQL = [[
  INSERT INTO lineitem (l_orderkey, l_partkey, l_suppkey, l_linenumber, l_quantity,
                        l_extendedprice, l_discount, l_tax, l_returnflag, l_linestatus,
                        l_shipdate, l_commitdate, l_receiptdate, l_shipinstruct,
                        l_shipmode, l_comment)
  SELECT o.o_orderkey, ps.ps_partkey, ps.ps_suppkey, n,
         (10 + n)::NUMERIC(15,2), ((10 + n) * 100)::NUMERIC(15,2), 0.05, 0.04,
         'N', 'O', CURRENT_DATE + 7, CURRENT_DATE + 3, CURRENT_DATE + 10,
         'DELIVER IN PERSON', 'AIR', 'RF1 new lineitem'
  FROM orders o
  CROSS JOIN generate_series(1, 3) n
  JOIN LATERAL (
    SELECT ps_partkey, ps_suppkey FROM partsupp
    ORDER BY ps_partkey, ps_suppkey
    OFFSET ((o.o_orderkey + n) % (SELECT COUNT(*) FROM partsupp)) LIMIT 1
  ) ps ON TRUE
  WHERE o.o_comment = 'RF1 new order'
    AND NOT EXISTS (SELECT 1 FROM lineitem l WHERE l.l_orderkey = o.o_orderkey);
]]

UPDATES_SQL = {
  [[
    UPDATE customer
    SET c_mktsegment = CASE WHEN c_mktsegment = 'MACHINERY' THEN 'BUILDING' ELSE 'MACHINERY' END,
        c_acctbal = c_acctbal + 100
    WHERE c_custkey IN (SELECT c_custkey FROM customer ORDER BY c_custkey LIMIT 5);
  ]]
  [[
    UPDATE supplier SET s_acctbal = s_acctbal + 50
    WHERE s_suppkey IN (SELECT s_suppkey FROM supplier ORDER BY s_suppkey LIMIT 3);
  ]]
  [[
    UPDATE part SET p_retailprice = p_retailprice + 1
    WHERE p_partkey IN (SELECT p_partkey FROM part ORDER BY p_partkey LIMIT 5);
  ]]
  [[
    UPDATE orders
    SET o_orderstatus = CASE WHEN o_orderstatus = 'O' THEN 'F' ELSE 'O' END
    WHERE o_orderkey IN (SELECT o_orderkey FROM orders ORDER BY o_orderkey LIMIT 5);
  ]]
}

RF2_SQL = [[
  WITH victims AS (
    SELECT o_orderkey FROM orders ORDER BY o_orderkey OFFSET 5 LIMIT 3
  ),
  del_lines AS (
    DELETE FROM lineitem WHERE l_orderkey IN (SELECT o_orderkey FROM victims) RETURNING 1
  )
  DELETE FROM orders WHERE o_orderkey IN (SELECT o_orderkey FROM victims);
]]

run = (cfg) ->
  pg = db.connect cfg.source
  summary = {}
  db.with_transaction pg, (tx) ->
    summary.rf1_orders = tonumber(db.query(tx, RF1_ORDERS_SQL).affected_rows) or 0
    summary.rf1_lineitems = tonumber(db.query(tx, RF1_LINEITEM_SQL).affected_rows) or 0
  db.with_transaction pg, (tx) ->
    updated = 0
    for sql in *UPDATES_SQL
      updated += tonumber(db.query(tx, sql).affected_rows) or 0
    summary.updated_rows = updated
  db.with_transaction pg, (tx) ->
    summary.rf2_orders_deleted = tonumber(db.query(tx, RF2_SQL).affected_rows) or 0
  pg\disconnect!
  print string.format(
    "[mutate] RF1 orders=%d lineitems=%d | updates=%d | RF2 orders deleted=%d",
    summary.rf1_orders, summary.rf1_lineitems, summary.updated_rows, summary.rf2_orders_deleted
  )
  summary

{
  :run
}
