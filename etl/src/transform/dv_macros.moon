db = require "db"

-- MoonScript Data Vault 2.0 Macro Builders (pgcrypto MD5 hash keys & insert-only tables)

hash_sql = (cols, prefix) ->
  assert #cols > 0, "hash_sql requires at least one column"
  parts = {}
  for c in *cols
    ident = db.quote_ident c
    expr = if prefix then "#{prefix}.#{ident}" else ident
    table.insert parts, "COALESCE(NULLIF(UPPER(TRIM(CAST(#{expr} AS TEXT))), ''), '^^')"
  "UPPER(ENCODE(DIGEST(CONCAT_WS('||', " .. table.concat(parts, ", ") .. "), 'md5'), 'hex'))"

hashdiff_sql = (cols, prefix) ->
  assert #cols > 0, "hashdiff_sql requires at least one column"
  parts = {}
  for c in *cols
    ident = db.quote_ident c
    expr = if prefix then "#{prefix}.#{ident}" else ident
    table.insert parts, "COALESCE(NULLIF(TRIM(CAST(#{expr} AS TEXT)), ''), '^^')"
  "UPPER(ENCODE(DIGEST(CONCAT_WS('||', " .. table.concat(parts, ", ") .. "), 'md5'), 'hex'))"

build_stage_view = (pg, spec) ->
  schema_q = db.quote_ident(spec.schema or "raw_vault")
  view_q = db.quote_ident spec.name
  hash_cols = {}
  for h in *(spec.hashes or {})
    table.insert hash_cols, "#{hash_sql(h.cols, 'src')} AS #{db.quote_ident h.name}"
  for hd in *(spec.hashdiffs or {})
    table.insert hash_cols, "#{hashdiff_sql(hd.cols, 'src')} AS #{db.quote_ident hd.name}"

  extra_select = if #hash_cols > 0 then ",\n  " .. table.concat(hash_cols, ",\n  ") else ""
  sql = [[
    CREATE SCHEMA IF NOT EXISTS ]] .. schema_q .. [[;
    CREATE OR REPLACE VIEW ]] .. schema_q .. [[.]] .. view_q .. [[ AS
    SELECT
      src.*]] .. extra_select .. [[
    FROM (
      ]] .. spec.source_sql .. [[
    ) src;
  ]]
  db.query pg, sql

build_hub = (pg, spec) ->
  schema_q = db.quote_ident(spec.schema or "raw_vault")
  tbl_q = db.quote_ident spec.name
  hk_q = db.quote_ident spec.hashkey
  bk_defs = [ "#{db.quote_ident bk.name} #{bk.sql_type} NOT NULL" for bk in *spec.business_keys ]
  bk_names = [ db.quote_ident bk.name for bk in *spec.business_keys ]
  src_bk_names = [ "s." .. db.quote_ident bk.name for bk in *spec.business_keys ]

  ddl = [[
    CREATE SCHEMA IF NOT EXISTS ]] .. schema_q .. [[;
    CREATE TABLE IF NOT EXISTS ]] .. schema_q .. [[.]] .. tbl_q .. [[ (
      ]] .. hk_q .. [[ TEXT PRIMARY KEY,
      ]] .. table.concat(bk_defs, ",\n      ") .. [[,
      load_datetime TIMESTAMPTZ NOT NULL,
      record_source TEXT NOT NULL
    );
  ]]
  ins = [[
    INSERT INTO ]] .. schema_q .. [[.]] .. tbl_q .. [[ (
      ]] .. hk_q .. [[, ]] .. table.concat(bk_names, ", ") .. [[, load_datetime, record_source
    )
    SELECT DISTINCT ON (s.]] .. hk_q .. [[)
      s.]] .. hk_q .. [[, ]] .. table.concat(src_bk_names, ", ") .. [[, s.load_datetime, s.record_source
    FROM ]] .. spec.source_relation .. [[ s
    ORDER BY s.]] .. hk_q .. [[, s.load_datetime ASC
    ON CONFLICT (]] .. hk_q .. [[) DO NOTHING;
  ]]
  db.with_transaction pg, (tx) ->
    db.query tx, ddl
    res = db.query tx, ins
    { inserted: tonumber(res.affected_rows) or 0 }

build_link = (pg, spec) ->
  schema_q = db.quote_ident(spec.schema or "raw_vault")
  tbl_q = db.quote_ident spec.name
  hk_q = db.quote_ident spec.hashkey
  fk_defs = [ "#{db.quote_ident fk} TEXT NOT NULL" for fk in *spec.fks ]
  fk_names = [ db.quote_ident fk for fk in *spec.fks ]
  src_fk_names = [ "s." .. db.quote_ident fk for fk in *spec.fks ]

  ddl = [[
    CREATE SCHEMA IF NOT EXISTS ]] .. schema_q .. [[;
    CREATE TABLE IF NOT EXISTS ]] .. schema_q .. [[.]] .. tbl_q .. [[ (
      ]] .. hk_q .. [[ TEXT PRIMARY KEY,
      ]] .. table.concat(fk_defs, ",\n      ") .. [[,
      load_datetime TIMESTAMPTZ NOT NULL,
      record_source TEXT NOT NULL
    );
  ]]
  ins = [[
    INSERT INTO ]] .. schema_q .. [[.]] .. tbl_q .. [[ (
      ]] .. hk_q .. [[, ]] .. table.concat(fk_names, ", ") .. [[, load_datetime, record_source
    )
    SELECT DISTINCT ON (s.]] .. hk_q .. [[)
      s.]] .. hk_q .. [[, ]] .. table.concat(src_fk_names, ", ") .. [[, s.load_datetime, s.record_source
    FROM ]] .. spec.source_relation .. [[ s
    ORDER BY s.]] .. hk_q .. [[, s.load_datetime ASC
    ON CONFLICT (]] .. hk_q .. [[) DO NOTHING;
  ]]
  db.with_transaction pg, (tx) ->
    db.query tx, ddl
    res = db.query tx, ins
    { inserted: tonumber(res.affected_rows) or 0 }

build_sat = (pg, spec) ->
  schema_q = db.quote_ident(spec.schema or "raw_vault")
  tbl_q = db.quote_ident spec.name
  hk_q = db.quote_ident spec.parent_hashkey
  hd_q = db.quote_ident spec.hashdiff
  payload_defs = [ "#{db.quote_ident c.name} #{c.sql_type}" for c in *spec.payload ]
  payload_names = [ db.quote_ident c.name for c in *spec.payload ]
  src_payload = [ "s." .. db.quote_ident c.name for c in *spec.payload ]

  ddl = [[
    CREATE SCHEMA IF NOT EXISTS ]] .. schema_q .. [[;
    CREATE TABLE IF NOT EXISTS ]] .. schema_q .. [[.]] .. tbl_q .. [[ (
      ]] .. hk_q .. [[ TEXT NOT NULL,
      load_datetime TIMESTAMPTZ NOT NULL,
      hashdiff TEXT NOT NULL,
      is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
      record_source TEXT NOT NULL,
      ]] .. table.concat(payload_defs, ",\n      ") .. [[,
      PRIMARY KEY (]] .. hk_q .. [[, load_datetime)
    );
  ]]
  ins = [[
    WITH latest_sat AS (
      SELECT DISTINCT ON (]] .. hk_q .. [[)
        ]] .. hk_q .. [[, hashdiff, is_deleted, load_datetime
      FROM ]] .. schema_q .. [[.]] .. tbl_q .. [[
      ORDER BY ]] .. hk_q .. [[, load_datetime DESC
    )
    INSERT INTO ]] .. schema_q .. [[.]] .. tbl_q .. [[ (
      ]] .. hk_q .. [[, load_datetime, hashdiff, is_deleted, record_source, ]] .. table.concat(payload_names, ", ") .. [[
    )
    SELECT
      s.]] .. hk_q .. [[,
      s.load_datetime,
      s.]] .. hd_q .. [[,
      s.is_deleted,
      s.record_source,
      ]] .. table.concat(src_payload, ", ") .. [[
    FROM ]] .. spec.source_relation .. [[ s
    LEFT JOIN latest_sat l
      ON l.]] .. hk_q .. [[ = s.]] .. hk_q .. [[
    WHERE l.]] .. hk_q .. [[ IS NULL
       OR l.hashdiff IS DISTINCT FROM s.]] .. hd_q .. [[
       OR l.is_deleted IS DISTINCT FROM s.is_deleted
    ON CONFLICT (]] .. hk_q .. [[, load_datetime) DO NOTHING;
  ]]
  db.with_transaction pg, (tx) ->
    db.query tx, ddl
    res = db.query tx, ins
    { inserted: tonumber(res.affected_rows) or 0 }

build_pit = (pg, spec) ->
  schema_q = db.quote_ident(spec.schema or "business_vault")
  tbl_q = db.quote_ident spec.name
  db.with_transaction pg, (tx) ->
    db.query tx, "CREATE SCHEMA IF NOT EXISTS #{schema_q};"
    db.query tx, "DROP TABLE IF EXISTS #{schema_q}.#{tbl_q} CASCADE;"
    db.query tx, "CREATE TABLE #{schema_q}.#{tbl_q} AS\n#{spec.as_sql};"
    if spec.indexes
      for idx_sql in *spec.indexes
        db.query tx, idx_sql
    { rebuilt: true }

build_bridge = (pg, spec) ->
  build_pit pg, spec

{
  :hash_sql
  :hashdiff_sql
  :build_stage_view
  :build_hub
  :build_link
  :build_sat
  :build_pit
  :build_bridge
}
