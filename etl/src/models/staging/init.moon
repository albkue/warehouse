db = require "db"

-- Unified Staging Layer (8 TPC-H entities) extracting JSONB from raw_cdc.cdc_events,
-- handling Debezium epoch-day dates, RF2 deletes, and Kafka tombstones (payload IS NULL).

date_expr = (json_field) ->
  "CASE WHEN (#{json_field}) IS NULL THEN NULL WHEN (#{json_field}) ~ '^-?\\d+$' THEN (DATE '1970-01-01' + (#{json_field})::INT) ELSE (#{json_field})::DATE END"

STAGING_SPECS = {
  {
    name: "stg_region"
    topic: "tpch.public.region"
    pks: {"r_regionkey"}
    pk_types: {r_regionkey: "INTEGER"}
    cols: {
      {name: "r_regionkey", expr: "(img->>'r_regionkey')::INTEGER"}
      {name: "r_name",      expr: "img->>'r_name'"}
      {name: "r_comment",   expr: "img->>'r_comment'"}
    }
  }
  {
    name: "stg_nation"
    topic: "tpch.public.nation"
    pks: {"n_nationkey"}
    pk_types: {n_nationkey: "INTEGER"}
    cols: {
      {name: "n_nationkey", expr: "(img->>'n_nationkey')::INTEGER"}
      {name: "n_name",      expr: "img->>'n_name'"}
      {name: "n_regionkey", expr: "(img->>'n_regionkey')::INTEGER"}
      {name: "n_comment",   expr: "img->>'n_comment'"}
    }
  }
  {
    name: "stg_supplier"
    topic: "tpch.public.supplier"
    pks: {"s_suppkey"}
    pk_types: {s_suppkey: "INTEGER"}
    cols: {
      {name: "s_suppkey",   expr: "(img->>'s_suppkey')::INTEGER"}
      {name: "s_name",      expr: "img->>'s_name'"}
      {name: "s_address",   expr: "img->>'s_address'"}
      {name: "s_nationkey", expr: "(img->>'s_nationkey')::INTEGER"}
      {name: "s_phone",     expr: "img->>'s_phone'"}
      {name: "s_acctbal",   expr: "(img->>'s_acctbal')::NUMERIC(15,2)"}
      {name: "s_comment",   expr: "img->>'s_comment'"}
    }
  }
  {
    name: "stg_customer"
    topic: "tpch.public.customer"
    pks: {"c_custkey"}
    pk_types: {c_custkey: "INTEGER"}
    cols: {
      {name: "c_custkey",    expr: "(img->>'c_custkey')::INTEGER"}
      {name: "c_name",       expr: "img->>'c_name'"}
      {name: "c_address",    expr: "img->>'c_address'"}
      {name: "c_nationkey",  expr: "(img->>'c_nationkey')::INTEGER"}
      {name: "c_phone",      expr: "img->>'c_phone'"}
      {name: "c_acctbal",    expr: "(img->>'c_acctbal')::NUMERIC(15,2)"}
      {name: "c_mktsegment", expr: "img->>'c_mktsegment'"}
      {name: "c_comment",    expr: "img->>'c_comment'"}
    }
  }
  {
    name: "stg_part"
    topic: "tpch.public.part"
    pks: {"p_partkey"}
    pk_types: {p_partkey: "INTEGER"}
    cols: {
      {name: "p_partkey",     expr: "(img->>'p_partkey')::INTEGER"}
      {name: "p_name",        expr: "img->>'p_name'"}
      {name: "p_mfgr",        expr: "img->>'p_mfgr'"}
      {name: "p_brand",       expr: "img->>'p_brand'"}
      {name: "p_type",        expr: "img->>'p_type'"}
      {name: "p_size",        expr: "(img->>'p_size')::INTEGER"}
      {name: "p_container",   expr: "img->>'p_container'"}
      {name: "p_retailprice", expr: "(img->>'p_retailprice')::NUMERIC(15,2)"}
      {name: "p_comment",     expr: "img->>'p_comment'"}
    }
  }
  {
    name: "stg_partsupp"
    topic: "tpch.public.partsupp"
    pks: {"ps_partkey", "ps_suppkey"}
    pk_types: {ps_partkey: "INTEGER", ps_suppkey: "INTEGER"}
    cols: {
      {name: "ps_partkey",    expr: "(img->>'ps_partkey')::INTEGER"}
      {name: "ps_suppkey",    expr: "(img->>'ps_suppkey')::INTEGER"}
      {name: "ps_availqty",   expr: "(img->>'ps_availqty')::INTEGER"}
      {name: "ps_supplycost", expr: "(img->>'ps_supplycost')::NUMERIC(15,2)"}
      {name: "ps_comment",    expr: "img->>'ps_comment'"}
    }
  }
  {
    name: "stg_orders"
    topic: "tpch.public.orders"
    pks: {"o_orderkey"}
    pk_types: {o_orderkey: "INTEGER"}
    cols: {
      {name: "o_orderkey",      expr: "(img->>'o_orderkey')::INTEGER"}
      {name: "o_custkey",       expr: "(img->>'o_custkey')::INTEGER"}
      {name: "o_orderstatus",   expr: "img->>'o_orderstatus'"}
      {name: "o_totalprice",    expr: "(img->>'o_totalprice')::NUMERIC(15,2)"}
      {name: "o_orderdate",     expr: date_expr("img->>'o_orderdate'")}
      {name: "o_orderpriority", expr: "img->>'o_orderpriority'"}
      {name: "o_clerk",         expr: "img->>'o_clerk'"}
      {name: "o_shippriority",  expr: "(img->>'o_shippriority')::INTEGER"}
      {name: "o_comment",       expr: "img->>'o_comment'"}
    }
  }
  {
    name: "stg_lineitem"
    topic: "tpch.public.lineitem"
    pks: {"l_orderkey", "l_linenumber"}
    pk_types: {l_orderkey: "INTEGER", l_linenumber: "INTEGER"}
    cols: {
      {name: "l_orderkey",      expr: "(img->>'l_orderkey')::INTEGER"}
      {name: "l_partkey",       expr: "(img->>'l_partkey')::INTEGER"}
      {name: "l_suppkey",       expr: "(img->>'l_suppkey')::INTEGER"}
      {name: "l_linenumber",    expr: "(img->>'l_linenumber')::INTEGER"}
      {name: "l_quantity",      expr: "(img->>'l_quantity')::NUMERIC(15,2)"}
      {name: "l_extendedprice", expr: "(img->>'l_extendedprice')::NUMERIC(15,2)"}
      {name: "l_discount",      expr: "(img->>'l_discount')::NUMERIC(15,2)"}
      {name: "l_tax",           expr: "(img->>'l_tax')::NUMERIC(15,2)"}
      {name: "l_returnflag",    expr: "img->>'l_returnflag'"}
      {name: "l_linestatus",    expr: "img->>'l_linestatus'"}
      {name: "l_shipdate",      expr: date_expr("img->>'l_shipdate'")}
      {name: "l_commitdate",    expr: date_expr("img->>'l_commitdate'")}
      {name: "l_receiptdate",   expr: date_expr("img->>'l_receiptdate'")}
      {name: "l_shipinstruct",  expr: "img->>'l_shipinstruct'"}
      {name: "l_shipmode",      expr: "img->>'l_shipmode'"}
      {name: "l_comment",       expr: "img->>'l_comment'"}
    }
  }
}

build_staging_sql = (spec) ->
  pk_extract = {}
  for pk in *spec.pks
    t = spec.pk_types[pk]
    table.insert pk_extract, "(COALESCE(NULLIF(payload->'after', 'null'::jsonb), NULLIF(payload->'before', 'null'::jsonb), message_key)->>'#{pk}')::#{t} AS #{pk}"

  pk_list = table.concat spec.pks, ", "
  pk_join = table.concat ["le.#{pk} = ld.#{pk}" for pk in *spec.pks], " AND "

  data_cols = {}
  for c in *spec.cols
    is_pk = false
    for pk in *spec.pks
      if c.name == pk
        is_pk = true
        break
    unless is_pk
      table.insert data_cols, "#{c.expr} AS #{c.name}"

  select_pks = table.concat ["le.#{pk}" for pk in *spec.pks], ", "
  select_data = table.concat ["ld.#{c.name}" for c in *spec.cols when not (do
    found = false
    for pk in *spec.pks
      if c.name == pk
        found = true
        break
    found
  )], ",\n      "

  [[
    CREATE SCHEMA IF NOT EXISTS staging;
    DROP TABLE IF EXISTS staging.]] .. spec.name .. [[ CASCADE;
    CREATE TABLE staging.]] .. spec.name .. [[ AS
    WITH scoped AS (
      SELECT
        event_id,
        kafka_topic,
        kafka_partition,
        kafka_offset,
        COALESCE(op, CASE WHEN payload IS NULL THEN 't' ELSE payload->>'op' END) AS op,
        COALESCE(ts_ms, (payload->>'ts_ms')::BIGINT, 0) AS ts_ms,
        COALESCE(NULLIF(payload->'after', 'null'::jsonb), NULLIF(payload->'before', 'null'::jsonb)) AS img,
        ]] .. table.concat(pk_extract, ",\n        ") .. [[
      FROM raw_cdc.cdc_events
      WHERE kafka_topic = ]] .. db.quote_literal(spec.topic) .. [[
    ),
    latest_event AS (
      SELECT DISTINCT ON (]] .. pk_list .. [[)
        ]] .. pk_list .. [[,
        op AS cdc_op,
        ts_ms AS cdc_ts_ms,
        kafka_offset AS cdc_offset,
        TO_TIMESTAMP(ts_ms / 1000.0) AS event_ts,
        (op IN ('d', 't') OR img IS NULL) AS is_deleted,
        CASE WHEN op IN ('d', 't') OR img IS NULL THEN TO_TIMESTAMP(ts_ms / 1000.0) END AS deleted_at
      FROM scoped
      ORDER BY ]] .. pk_list .. [[, ts_ms DESC, kafka_offset DESC, event_id DESC
    ),
    latest_data AS (
      SELECT DISTINCT ON (]] .. pk_list .. [[)
        ]] .. pk_list .. [[,
        ]] .. table.concat(data_cols, ",\n        ") .. [[
      FROM scoped
      WHERE img IS NOT NULL
      ORDER BY ]] .. pk_list .. [[, ts_ms DESC, kafka_offset DESC, event_id DESC
    )
    SELECT
      ]] .. select_pks .. [[,
      ]] .. select_data .. [[,
      le.cdc_op,
      le.cdc_ts_ms,
      le.cdc_offset,
      le.event_ts,
      le.is_deleted,
      le.deleted_at
    FROM latest_event le
    LEFT JOIN latest_data ld ON ]] .. pk_join .. [[;
    ALTER TABLE staging.]] .. spec.name .. [[ ADD PRIMARY KEY (]] .. pk_list .. [[);
  ]]

dag_nodes = ->
  nodes = {}
  for spec in *STAGING_SPECS
    table.insert nodes, {
      name: "staging.#{spec.name}"
      deps: {}
      run: (pg) ->
        db.with_transaction pg, (tx) ->
          db.query tx, build_staging_sql(spec)
          res = db.query tx, "SELECT COUNT(*) AS cnt FROM staging.#{spec.name}"
          { rows: tonumber(res[1].cnt) or 0 }
    }
  nodes

{
  :STAGING_SPECS
  :build_staging_sql
  :dag_nodes
}
