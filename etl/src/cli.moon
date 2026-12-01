config = require "config"
db = require "db"
dag = require "transform.dag"
seed = require "seeds.tpch_seed"
staging = require "models.staging"
inmon = require "models.inmon"
kimball = require "models.kimball"
data_vault = require "models.data_vault"
test_runner = require "tests.runner"

print_kpis = (kpis) ->
  print "\n--- Cross-Architecture TPC-H KPI Parity ---"
  for row in *kpis
    print string.format(
      "%-11s | orders=%-6s lines=%-6s gross=%-12s disc_rev=%-14s net_tax=%-14s supply_cost=%-12s cust=%-5s supp=%-5s",
      row.architecture,
      tostring(row.active_order_count),
      tostring(row.active_lineitem_count),
      tostring(row.gross_extended_price),
      tostring(row.discounted_revenue),
      tostring(row.net_taxed_charge),
      tostring(row.total_supply_cost),
      tostring(row.active_customer_count),
      tostring(row.active_supplier_count)
    )

build_all_nodes = ->
  all_nodes = {}
  for grp in *{ staging.dag_nodes!, inmon.dag_nodes!, kimball.dag_nodes!, data_vault.dag_nodes! }
    for n in *grp
      table.insert all_nodes, n
  all_nodes

cmd_seed = (cfg) ->
  pg = db.connect cfg.warehouse
  res, dt = db.measure_ms -> seed.run pg
  pg\disconnect!
  print string.format("[seed] generated=%d inserted=%d (%.1f ms)", res.total_generated, res.inserted, dt)

cmd_build = (cfg) ->
  pg = db.connect cfg.warehouse
  nodes = build_all_nodes!
  results, dt = db.measure_ms -> dag.run_dag pg, nodes
  -- Marts are rebuilt with DROP ... CASCADE, so (re)create the BI semantic views last.
  bi_file = io.open "/app/bi/powerbi_semantic_views.sql", "r"
  if bi_file
    bi_sql = bi_file\read "*a"
    bi_file\close!
    db.query pg, bi_sql
  pg\disconnect!
  print string.format("[build] executed %d DAG nodes in %.1f ms:", #results, dt)
  for r in *results
    details = {}
    if type(r.details) == "table"
      for k, v in pairs r.details
        table.insert details, "#{k}=#{tostring v}"
    print string.format("  - %-34s %7.1f ms (%s)", r.name, r.duration_ms, table.concat(details, ", "))

cmd_test = (cfg) ->
  pg = db.connect cfg.warehouse
  res, dt = db.measure_ms -> test_runner.run pg
  pg\disconnect!
  print_kpis res.kpis
  print string.format("\n[test] %d/%d assertions passed (%.1f ms)", res.passed, res.total_assertions, dt)
  if #res.failures > 0
    for f in *res.failures
      io.stderr\write "FAIL: #{f}\n"
    os.exit 1

cmd_reset_warehouse = (cfg) ->
  pg = db.connect cfg.warehouse
  schemas = { "raw_cdc", "staging", "edw_3nf", "marts_inmon", "marts_kimball", "raw_vault", "business_vault", "bi" }
  for s in *schemas
    db.query pg, "DROP SCHEMA IF EXISTS #{db.quote_ident s} CASCADE;"
  init_file = io.open "/app/infra/postgres-warehouse/01_init.sql", "r"
  if init_file
    sql = init_file\read "*a"
    init_file\close!
    db.query pg, sql
  pg\disconnect!
  print "[reset-warehouse] recreated warehouse schemas and raw_cdc.cdc_events"

usage = ->
  print [[
Usage: moon src/cli.moon <command>
Commands:
  seed             Load Phase 1 static TPC-H raw_cdc slice
  build            Execute full MoonScript SQL DAG (staging -> inmon -> kimball -> data_vault)
  transform        Alias for build
  test             Run schema integrity & cross-architecture KPI parity tests
  reset-warehouse  Drop & recreate warehouse schemas cleanly
  load-tpch        [Phase 2] Load aleaugustoplus/tpch-data into Source PostgreSQL
  mutate           [Phase 2] Emit RF1/RF2/SCD2 CDC mutations on Source PostgreSQL
  ingest           [Phase 3] Consume Kafka CDC micro-batches into raw_cdc
  run              [Phase 3] Execute ingest -> build -> test
  benchmark        [Phase 4] Collect EXPLAIN (ANALYZE, BUFFERS) & footprint metrics
]]

main = (args) ->
  cmd = args[1]
  unless cmd
    usage!
    os.exit 1

  cfg = config.load!
  switch cmd
    when "seed"
      cmd_seed cfg
    when "build", "transform", "snapshot"
      cmd_build cfg
    when "test"
      cmd_test cfg
    when "reset-warehouse"
      cmd_reset_warehouse cfg
    when "load-tpch"
      loader = require "loader.tpch_loader"
      loader.run cfg
    when "mutate"
      mutator = require "loader.mutator"
      mutator.run cfg
    when "ingest"
      consumer = require "ingest.consumer"
      consumer.run cfg
    when "run"
      consumer = require "ingest.consumer"
      consumer.run cfg
      cmd_build cfg
      cmd_test cfg
    else
      io.stderr\write "Unknown command: #{cmd}\n"
      usage!
      os.exit 1

main arg
