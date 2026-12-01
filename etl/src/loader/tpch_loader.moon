config_mod = require "config"
db = require "db"

-- Streams aleaugustoplus/tpch-data *.tbl.gz into Source PostgreSQL.
-- Rows end with a trailing '|' (dbgen) which is stripped before splitting.

TABLE_COLS = {
  region:   {"r_regionkey", "r_name", "r_comment"}
  nation:   {"n_nationkey", "n_name", "n_regionkey", "n_comment"}
  supplier: {"s_suppkey", "s_name", "s_address", "s_nationkey", "s_phone", "s_acctbal", "s_comment"}
  customer: {"c_custkey", "c_name", "c_address", "c_nationkey", "c_phone", "c_acctbal", "c_mktsegment", "c_comment"}
  part:     {"p_partkey", "p_name", "p_mfgr", "p_brand", "p_type", "p_size", "p_container", "p_retailprice", "p_comment"}
  partsupp: {"ps_partkey", "ps_suppkey", "ps_availqty", "ps_supplycost", "ps_comment"}
  orders:   {"o_orderkey", "o_custkey", "o_orderstatus", "o_totalprice", "o_orderdate", "o_orderpriority", "o_clerk", "o_shippriority", "o_comment"}
  lineitem: {"l_orderkey", "l_partkey", "l_suppkey", "l_linenumber", "l_quantity", "l_extendedprice", "l_discount", "l_tax", "l_returnflag", "l_linestatus", "l_shipdate", "l_commitdate", "l_receiptdate", "l_shipinstruct", "l_shipmode", "l_comment"}
}

-- FK-safe load order
LOAD_ORDER = {"region", "nation", "supplier", "customer", "part", "partsupp", "orders", "lineitem"}

CHUNK_ROWS = 2000

strip_trailing_pipe = (line) ->
  line\gsub "|%s*$", ""

split_fields = (line, ncols) ->
  fields = {}
  pos = 1
  while true
    i = line\find "|", pos, true
    if i
      table.insert fields, line\sub(pos, i - 1)
      pos = i + 1
    else
      table.insert fields, line\sub(pos)
      break
  assert #fields == ncols, "Expected #{ncols} fields, got #{#fields} in row: #{line\sub 1, 120}"
  fields

parse_row = (raw_line, ncols) ->
  split_fields strip_trailing_pipe(raw_line), ncols

ensure_file = (cfg, tbl) ->
  path = "#{cfg.tpch.data_dir}/#{tbl}.tbl.gz"
  f = io.open path, "rb"
  if f
    f\close!
    return path
  os.execute "mkdir -p #{cfg.tpch.data_dir}"
  url = "#{cfg.tpch.base_url}/#{tbl}.tbl.gz"
  print "[load-tpch] downloading #{url}"
  ok = os.execute "curl -fsSL -o #{path} #{url}"
  unless ok == 0 or ok == true
    error "Failed to download #{url}"
  path

each_row = (path, ncols, fn) ->
  p = io.popen "gzip -dc #{path}", "r"
  assert p, "Failed to open gzip stream for #{path}"
  for line in p\lines!
    if line\match "%S"
      fn parse_row(line, ncols)
  p\close!

flush_batch = (pg, tbl, rows) ->
  return 0 if #rows == 0
  cols = TABLE_COLS[tbl]
  col_sql = table.concat [db.quote_ident c for c in *cols], ", "
  values = {}
  for r in *rows
    lits = [db.quote_literal v for v in *r]
    table.insert values, "(" .. table.concat(lits, ", ") .. ")"
  sql = "INSERT INTO #{db.quote_ident tbl} (#{col_sql}) VALUES\n" ..
    table.concat(values, ",\n") .. "\nON CONFLICT DO NOTHING;"
  res = db.query pg, sql
  tonumber(res.affected_rows) or 0

-- accept(fields) -> boolean decides whether a row is loaded
load_table = (pg, cfg, tbl, accept) ->
  path = ensure_file cfg, tbl
  cols = TABLE_COLS[tbl]
  inserted = 0
  seen = 0
  batch = {}
  flush = ->
    db.with_transaction pg, (tx) ->
      inserted += flush_batch tx, tbl, batch
    batch = {}
  each_row path, #cols, (fields) ->
    if accept == nil or accept fields
      seen += 1
      table.insert batch, fields
      if #batch >= CHUNK_ROWS
        flush!
  flush!
  print string.format "[load-tpch] %-9s selected=%-8d inserted=%d", tbl, seen, inserted
  inserted

collect_dev_slice = (cfg) ->
  limit = cfg.tpch.dev_orders
  order_keys, cust_keys = {}, {}
  count = 0
  each_row ensure_file(cfg, "orders"), #TABLE_COLS.orders, (f) ->
    if count < limit
      order_keys[f[1]] = true
      cust_keys[f[2]] = true
      count += 1

  part_keys, ps_pairs = {}, {}
  each_row ensure_file(cfg, "lineitem"), #TABLE_COLS.lineitem, (f) ->
    if order_keys[f[1]]
      part_keys[f[2]] = true
      ps_pairs["#{f[2]}:#{f[3]}"] = true

  {:order_keys, :cust_keys, :part_keys, :ps_pairs}

run = (cfg) ->
  mode = cfg.tpch.scale_mode
  assert mode == "dev" or mode == "full", "TPCH_SCALE_MODE must be dev or full"
  print "[load-tpch] scale mode: #{mode}"
  pg = db.connect cfg.source

  accept_for = {}
  if mode == "dev"
    slice = collect_dev_slice cfg
    accept_for.customer = (f) -> slice.cust_keys[f[1]] == true
    accept_for.part = (f) -> slice.part_keys[f[1]] == true
    accept_for.partsupp = (f) -> slice.ps_pairs["#{f[1]}:#{f[2]}"] == true
    accept_for.orders = (f) -> slice.order_keys[f[1]] == true
    accept_for.lineitem = (f) -> slice.order_keys[f[1]] == true

  total = 0
  for tbl in *LOAD_ORDER
    total += load_table pg, cfg, tbl, accept_for[tbl]
  pg\disconnect!
  print "[load-tpch] total rows inserted: #{total}"
  total

{
  :TABLE_COLS
  :LOAD_ORDER
  :strip_trailing_pipe
  :split_fields
  :parse_row
  :run
}
