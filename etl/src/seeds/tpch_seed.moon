cjson = require "cjson.safe"
db = require "db"

-- Deterministic Phase 1 static TPC-H raw_cdc slice covering all 8 entities
-- and all Debezium event types: snapshot ('r'), insert ('c'), update ('u'),
-- delete ('d'), and Kafka tombstone ('t' with payload=NULL + message_key).

make_envelope = (op, ts_ms, table_name, before_row, after_row) ->
  {
    before: before_row or cjson.null
    after: after_row or cjson.null
    source:
      version: "2.7.3.Final"
      connector: "postgresql"
      name: "tpch"
      ts_ms: ts_ms
      db: "tpch_source"
      schema: "public"
      table: table_name
    op: op
    ts_ms: ts_ms
  }

build_seed_events = ->
  events = {}
  offsets = {}
  next_offset = (topic) ->
    o = offsets[topic] or 0
    offsets[topic] = o + 1
    o

  push = (tbl, op, ts_ms, key_tbl, before_row, after_row) ->
    topic = "tpch.public.#{tbl}"
    payload = if op == "t" then nil else make_envelope(op, ts_ms, tbl, before_row, after_row)
    table.insert events, {
      kafka_topic: topic
      kafka_partition: 0
      kafka_offset: next_offset topic
      op: op
      ts_ms: ts_ms
      message_key: key_tbl
      payload: payload
    }

  ts0 = 1730000000000

  -- 1. region (5 rows)
  regions = {
    {r_regionkey: 0, r_name: "AFRICA",      r_comment: "Africa region"}
    {r_regionkey: 1, r_name: "AMERICA",     r_comment: "America region"}
    {r_regionkey: 2, r_name: "ASIA",        r_comment: "Asia region"}
    {r_regionkey: 3, r_name: "EUROPE",      r_comment: "Europe region"}
    {r_regionkey: 4, r_name: "MIDDLE EAST", r_comment: "Middle East region"}
  }
  for r in *regions
    push "region", "r", ts0, {r_regionkey: r.r_regionkey}, nil, r

  -- 2. nation (5 rows across 5 regions)
  nations = {
    {n_nationkey: 0,  n_name: "ALGERIA",       n_regionkey: 0, n_comment: "North Africa"}
    {n_nationkey: 1,  n_name: "ARGENTINA",     n_regionkey: 1, n_comment: "South America"}
    {n_nationkey: 8,  n_name: "INDIA",         n_regionkey: 2, n_comment: "South Asia"}
    {n_nationkey: 6,  n_name: "FRANCE",        n_regionkey: 3, n_comment: "Western Europe"}
    {n_nationkey: 11, n_name: "IRAQ",          n_regionkey: 4, n_comment: "Middle East"}
  }
  for n in *nations
    push "nation", "r", ts0 + 10, {n_nationkey: n.n_nationkey}, nil, n

  -- 3. supplier (4 rows)
  suppliers = {
    {s_suppkey: 1, s_name: "Supplier#000000001", s_address: "N kD4on9OM Ipw3", s_nationkey: 1,  s_phone: "27-918-335-1736", s_acctbal: "5755.94", s_comment: "each slyly above the careful"}
    {s_suppkey: 2, s_name: "Supplier#000000002", s_address: "89eJ5ksX3ImxJQB", s_nationkey: 8,  s_phone: "15-679-861-2259", s_acctbal: "4032.68", s_comment: "slyly bold instructions"}
    {s_suppkey: 3, s_name: "Supplier#000000003", s_address: "q1,G3Pj6OjIuUYf", s_nationkey: 6,  s_phone: "11-383-516-1199", s_acctbal: "4192.40", s_comment: "blithely silent requests"}
    {s_suppkey: 4, s_name: "Supplier#000000004", s_address: "Bk7ah4CK8SYQTep", s_nationkey: 11, s_phone: "25-843-787-7479", s_acctbal: "4641.08", s_comment: "riously even deposits"}
  }
  for s in *suppliers
    push "supplier", "r", ts0 + 20, {s_suppkey: s.s_suppkey}, nil, s

  -- 4. customer (5 rows)
  customers = {
    {c_custkey: 1, c_name: "Customer#000000001", c_address: "IVhzIApeRb ot",   c_nationkey: 1,  c_phone: "25-989-741-2988", c_acctbal: "711.56",  c_mktsegment: "BUILDING",   c_comment: "to the even, regular"}
    {c_custkey: 2, c_name: "Customer#000000002", c_address: "XSTf4,NCwDVaWNe", c_nationkey: 8,  c_phone: "23-768-687-3665", c_acctbal: "121.65",  c_mktsegment: "AUTOMOBILE", c_comment: "l accounts. blithely"}
    {c_custkey: 3, c_name: "Customer#000000003", c_address: "MG9kdTD2WBHm",    c_nationkey: 6,  c_phone: "11-719-748-3364", c_acctbal: "7498.12", c_mktsegment: "AUTOMOBILE", c_comment: "deposits eat slyly"}
    {c_custkey: 4, c_name: "Customer#000000004", c_address: "XxVSJsLAGtn",     c_nationkey: 0,  c_phone: "14-128-190-5944", c_acctbal: "2866.83", c_mktsegment: "MACHINERY",  c_comment: "requests. final, regular"}
    {c_custkey: 5, c_name: "Customer#000000005", c_address: "KvpyuHCplrB84Wg", c_nationkey: 11, c_phone: "13-750-942-6364", c_acctbal: "794.47",  c_mktsegment: "HOUSEHOLD",  c_comment: "n accounts will have to"}
  }
  for c in *customers
    push "customer", "r", ts0 + 30, {c_custkey: c.c_custkey}, nil, c

  -- 5. part (5 rows)
  parts = {
    {p_partkey: 1, p_name: "goldenrod lavender spring", p_mfgr: "Manufacturer#1", p_brand: "Brand#13", p_type: "PROMO BURNISHED COPPER", p_size: 7,  p_container: "JUMBO PKG", p_retailprice: "901.00", p_comment: "ly. slyly ironi"}
    {p_partkey: 2, p_name: "blush thistle blue yellow", p_mfgr: "Manufacturer#1", p_brand: "Brand#13", p_type: "LARGE BRUSHED BRASS",   p_size: 1,  p_container: "LG CASE",   p_retailprice: "902.00", p_comment: "lar accounts amo"}
    {p_partkey: 3, p_name: "spring green yellow purple", p_mfgr: "Manufacturer#4", p_brand: "Brand#42", p_type: "STANDARD POLISHED BRASS", p_size: 21, p_container: "WRAP CASE", p_retailprice: "903.00", p_comment: "egular deposits"}
    {p_partkey: 4, p_name: "cornflower chocolate smoke", p_mfgr: "Manufacturer#3", p_brand: "Brand#34", p_type: "SMALL PLATED BRASS",   p_size: 14, p_container: "MED DRUM",  p_retailprice: "904.00", p_comment: "pinto beans"}
    {p_partkey: 5, p_name: "forest brown coral puff",    p_mfgr: "Manufacturer#3", p_brand: "Brand#32", p_type: "STANDARD POLISHED TIN", p_size: 15, p_container: "SM PKG",    p_retailprice: "905.00", p_comment: "wake carefully"}
  }
  for p in *parts
    push "part", "r", ts0 + 40, {p_partkey: p.p_partkey}, nil, p

  -- 6. partsupp (5 rows)
  partsupps = {
    {ps_partkey: 1, ps_suppkey: 1, ps_availqty: 3325, ps_supplycost: "771.64", ps_comment: "even theodolites"}
    {ps_partkey: 2, ps_suppkey: 2, ps_availqty: 8895, ps_supplycost: "378.49", ps_comment: "nicely final deposits"}
    {ps_partkey: 3, ps_suppkey: 3, ps_availqty: 4651, ps_supplycost: "920.92", ps_comment: "theodolites boost"}
    {ps_partkey: 4, ps_suppkey: 4, ps_availqty: 1380, ps_supplycost: "152.00", ps_comment: "silent requests"}
    {ps_partkey: 5, ps_suppkey: 1, ps_availqty: 5200, ps_supplycost: "410.25", ps_comment: "regular accounts"}
  }
  for ps in *partsupps
    push "partsupp", "r", ts0 + 50, {ps_partkey: ps.ps_partkey, ps_suppkey: ps.ps_suppkey}, nil, ps

  -- 7. orders (5 snapshot orders)
  orders = {
    {o_orderkey: 101, o_custkey: 1, o_orderstatus: "O", o_totalprice: "42500.00", o_orderdate: "1996-01-02", o_orderpriority: "5-LOW",      o_clerk: "Clerk#000000951", o_shippriority: 0, o_comment: "nstructions sleep"}
    {o_orderkey: 102, o_custkey: 2, o_orderstatus: "O", o_totalprice: "18900.50", o_orderdate: "1995-03-10", o_orderpriority: "1-URGENT",   o_clerk: "Clerk#000000880", o_shippriority: 0, o_comment: "foxes across the"}
    {o_orderkey: 103, o_custkey: 3, o_orderstatus: "F", o_totalprice: "27400.00", o_orderdate: "1994-06-15", o_orderpriority: "3-MEDIUM",   o_clerk: "Clerk#000000955", o_shippriority: 0, o_comment: "slyly regular"}
    {o_orderkey: 104, o_custkey: 4, o_orderstatus: "O", o_totalprice: "15120.00", o_orderdate: "1995-02-20", o_orderpriority: "2-HIGH",     o_clerk: "Clerk#000000124", o_shippriority: 0, o_comment: "final accounts"}
    {o_orderkey: 105, o_custkey: 5, o_orderstatus: "F", o_totalprice: "9500.00",  o_orderdate: "1994-11-05", o_orderpriority: "4-NOT SPEC", o_clerk: "Clerk#000000400", o_shippriority: 0, o_comment: "to be deleted"}
  }
  for o in *orders
    push "orders", "r", ts0 + 60, {o_orderkey: o.o_orderkey}, nil, o

  -- 8. lineitem (8 snapshot lineitems across orders 101..105)
  lineitems = {
    {l_orderkey: 101, l_partkey: 1, l_suppkey: 1, l_linenumber: 1, l_quantity: "17.00", l_extendedprice: "15317.00", l_discount: "0.04", l_tax: "0.02", l_returnflag: "N", l_linestatus: "O", l_shipdate: "1996-03-13", l_commitdate: "1996-02-12", l_receiptdate: "1996-03-22", l_shipinstruct: "DELIVER IN PERSON", l_shipmode: "TRUCK",   l_comment: "egular courts"}
    {l_orderkey: 101, l_partkey: 2, l_suppkey: 2, l_linenumber: 2, l_quantity: "30.00", l_extendedprice: "27060.00", l_discount: "0.05", l_tax: "0.06", l_returnflag: "N", l_linestatus: "O", l_shipdate: "1996-04-12", l_commitdate: "1996-03-01", l_receiptdate: "1996-04-20", l_shipinstruct: "TAKE BACK RETURN",  l_shipmode: "MAIL",    l_comment: "ly final"}
    {l_orderkey: 102, l_partkey: 3, l_suppkey: 3, l_linenumber: 1, l_quantity: "20.00", l_extendedprice: "18060.00", l_discount: "0.06", l_tax: "0.04", l_returnflag: "A", l_linestatus: "F", l_shipdate: "1995-04-01", l_commitdate: "1995-03-25", l_receiptdate: "1995-04-10", l_shipinstruct: "NONE",              l_shipmode: "AIR",     l_comment: "slyly bold"}
    {l_orderkey: 103, l_partkey: 4, l_suppkey: 4, l_linenumber: 1, l_quantity: "24.00", l_extendedprice: "21696.00", l_discount: "0.05", l_tax: "0.03", l_returnflag: "R", l_linestatus: "F", l_shipdate: "1994-07-10", l_commitdate: "1994-07-01", l_receiptdate: "1994-07-18", l_shipinstruct: "COLLECT COD",       l_shipmode: "SHIP",    l_comment: "even requests"}
    {l_orderkey: 103, l_partkey: 5, l_suppkey: 1, l_linenumber: 2, l_quantity: "10.00", l_extendedprice: "9050.00",  l_discount: "0.02", l_tax: "0.01", l_returnflag: "R", l_linestatus: "F", l_shipdate: "1994-07-22", l_commitdate: "1994-07-15", l_receiptdate: "1994-07-30", l_shipinstruct: "NONE",              l_shipmode: "RAIL",    l_comment: "blithely"}
    {l_orderkey: 104, l_partkey: 1, l_suppkey: 1, l_linenumber: 1, l_quantity: "15.00", l_extendedprice: "13515.00", l_discount: "0.07", l_tax: "0.05", l_returnflag: "N", l_linestatus: "O", l_shipdate: "1995-03-25", l_commitdate: "1995-03-10", l_receiptdate: "1995-04-02", l_shipinstruct: "DELIVER IN PERSON", l_shipmode: "FOB",     l_comment: "regularly"}
    {l_orderkey: 105, l_partkey: 2, l_suppkey: 2, l_linenumber: 1, l_quantity: "10.00", l_extendedprice: "9020.00",  l_discount: "0.03", l_tax: "0.02", l_returnflag: "A", l_linestatus: "F", l_shipdate: "1994-12-01", l_commitdate: "1994-11-20", l_receiptdate: "1994-12-10", l_shipinstruct: "NONE",              l_shipmode: "TRUCK",   l_comment: "delete line 1"}
    {l_orderkey: 105, l_partkey: 3, l_suppkey: 3, l_linenumber: 2, l_quantity: "5.00",  l_extendedprice: "4515.00",  l_discount: "0.01", l_tax: "0.02", l_returnflag: "A", l_linestatus: "F", l_shipdate: "1994-12-05", l_commitdate: "1994-11-22", l_receiptdate: "1994-12-12", l_shipinstruct: "NONE",              l_shipmode: "MAIL",    l_comment: "delete line 2"}
  }
  for li in *lineitems
    push "lineitem", "r", ts0 + 70, {l_orderkey: li.l_orderkey, l_linenumber: li.l_linenumber}, nil, li

  -- Live CDC inserts ('c'): RF1 order 106 + 2 lineitems
  ts_c = ts0 + 1000
  push "orders", "c", ts_c, {o_orderkey: 106}, nil, {
    o_orderkey: 106, o_custkey: 1, o_orderstatus: "O", o_totalprice: "24500.00",
    o_orderdate: "1996-02-01", o_orderpriority: "1-URGENT", o_clerk: "Clerk#000000101",
    o_shippriority: 0, o_comment: "RF1 new order"
  }
  push "lineitem", "c", ts_c + 5, {l_orderkey: 106, l_linenumber: 1}, nil, {
    l_orderkey: 106, l_partkey: 1, l_suppkey: 1, l_linenumber: 1,
    l_quantity: "12.00", l_extendedprice: "11106.00", l_discount: "0.05", l_tax: "0.04",
    l_returnflag: "N", l_linestatus: "O", l_shipdate: "1996-03-01",
    l_commitdate: "1996-02-20", l_receiptdate: "1996-03-10",
    l_shipinstruct: "DELIVER IN PERSON", l_shipmode: "AIR", l_comment: "RF1 line 1"
  }
  push "lineitem", "c", ts_c + 6, {l_orderkey: 106, l_linenumber: 2}, nil, {
    l_orderkey: 106, l_partkey: 4, l_suppkey: 4, l_linenumber: 2,
    l_quantity: "15.00", l_extendedprice: "13560.00", l_discount: "0.04", l_tax: "0.03",
    l_returnflag: "N", l_linestatus: "O", l_shipdate: "1996-03-05",
    l_commitdate: "1996-02-22", l_receiptdate: "1996-03-14",
    l_shipinstruct: "NONE", l_shipmode: "TRUCK", l_comment: "RF1 line 2"
  }

  -- Live CDC updates ('u'): SCD2 & status updates
  ts_u = ts0 + 2000
  c1_old = customers[1]
  c1_new = {k, v for k, v in pairs c1_old}
  c1_new.c_mktsegment = "MACHINERY"
  c1_new.c_acctbal = "950.00"
  push "customer", "u", ts_u, {c_custkey: 1}, c1_old, c1_new

  s1_old = suppliers[1]
  s1_new = {k, v for k, v in pairs s1_old}
  s1_new.s_acctbal = "6100.00"
  push "supplier", "u", ts_u + 10, {s_suppkey: 1}, s1_old, s1_new

  p1_old = parts[1]
  p1_new = {k, v for k, v in pairs p1_old}
  p1_new.p_retailprice = "925.50"
  push "part", "u", ts_u + 20, {p_partkey: 1}, p1_old, p1_new

  o101_old = orders[1]
  o101_new = {k, v for k, v in pairs o101_old}
  o101_new.o_orderstatus = "F"
  push "orders", "u", ts_u + 30, {o_orderkey: 101}, o101_old, o101_new

  -- Live CDC deletes ('d') + tombstones ('t'): RF2 order 105 & its lineitems
  ts_d = ts0 + 3000
  push "lineitem", "d", ts_d,     {l_orderkey: 105, l_linenumber: 1}, lineitems[7], nil
  push "lineitem", "t", ts_d + 1, {l_orderkey: 105, l_linenumber: 1}, nil, nil
  push "lineitem", "d", ts_d + 2, {l_orderkey: 105, l_linenumber: 2}, lineitems[8], nil
  push "lineitem", "t", ts_d + 3, {l_orderkey: 105, l_linenumber: 2}, nil, nil
  push "orders",   "d", ts_d + 4, {o_orderkey: 105}, orders[5], nil
  push "orders",   "t", ts_d + 5, {o_orderkey: 105}, nil, nil

  events

insert_events = (pg, events) ->
  values_sql = {}
  for ev in *events
    key_json = cjson.encode ev.message_key
    payload_json = if ev.payload != nil then cjson.encode(ev.payload) else nil
    table.insert values_sql, "(" .. table.concat({
      db.quote_literal ev.kafka_topic
      tostring ev.kafka_partition
      tostring ev.kafka_offset
      db.quote_literal ev.op
      tostring ev.ts_ms
      "#{db.quote_literal key_json}::jsonb"
      if payload_json then "#{db.quote_literal payload_json}::jsonb" else "NULL::jsonb"
    }, ", ") .. ")"

  sql = [[
    INSERT INTO raw_cdc.cdc_events
      (kafka_topic, kafka_partition, kafka_offset, op, ts_ms, message_key, payload)
    VALUES
  ]] .. table.concat(values_sql, ",\n") .. [[
    ON CONFLICT (kafka_topic, kafka_partition, kafka_offset) DO NOTHING;
  ]]
  res = db.query pg, sql
  tonumber(res.affected_rows) or 0

run = (pg) ->
  events = build_seed_events!
  inserted = db.with_transaction pg, (tx) -> insert_events tx, events
  {
    total_generated: #events
    inserted: inserted
  }

{
  :build_seed_events
  :insert_events
  :run
}
