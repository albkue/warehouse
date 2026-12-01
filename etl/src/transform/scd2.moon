db = require "db"

-- Reusable Kimball SCD Type 2 snapshot engine for MoonScript ETL

join_cols = (cols, prefix) ->
  parts = {}
  for c in *cols
    ident = db.quote_ident c.name
    if prefix
      table.insert parts, "#{prefix}.#{ident}"
    else
      table.insert parts, ident
  table.concat parts, ", "

hash_concat = (cols, prefix) ->
  parts = {}
  for c in *cols
    ident = db.quote_ident c.name
    expr = if prefix then "#{prefix}.#{ident}" else ident
    table.insert parts, "COALESCE(NULLIF(TRIM(CAST(#{expr} AS TEXT)), ''), '^^')"
  "UPPER(ENCODE(DIGEST(CONCAT_WS('||', " .. table.concat(parts, ", ") .. "), 'md5'), 'hex'))"

sync_scd2_dimension = (pg, spec) ->
  schema_q = db.quote_ident spec.schema
  table_q = db.quote_ident spec.table
  full_table = "#{schema_q}.#{table_q}"
  sk_q = db.quote_ident spec.surrogate_key

  col_defs = { "#{sk_q} TEXT PRIMARY KEY" }
  for bk in *spec.business_keys
    table.insert col_defs, "#{db.quote_ident bk.name} #{bk.sql_type} NOT NULL"
  for attr in *spec.attributes
    table.insert col_defs, "#{db.quote_ident attr.name} #{attr.sql_type}"
  table.insert col_defs, "scd_hashdiff TEXT NOT NULL"
  table.insert col_defs, "valid_from TIMESTAMPTZ NOT NULL"
  table.insert col_defs, "valid_to TIMESTAMPTZ"
  table.insert col_defs, "is_current BOOLEAN NOT NULL DEFAULT TRUE"

  bk_names_sql = join_cols spec.business_keys
  attr_names_sql = join_cols spec.attributes
  src_bk_sql = join_cols spec.business_keys, "s"
  src_attr_sql = join_cols spec.attributes, "s"
  src_hash_sql = hash_concat spec.attributes, "s"

  bk_join = {}
  for bk in *spec.business_keys
    q = db.quote_ident bk.name
    table.insert bk_join, "t.#{q} = s.#{q}"
  bk_join_sql = table.concat bk_join, " AND "

  bk_idx_name = db.quote_ident "idx_#{spec.table}_bk_current"

  db.with_transaction pg, (tx) ->
    db.query tx, "CREATE SCHEMA IF NOT EXISTS #{schema_q};"
    db.query tx, "CREATE TABLE IF NOT EXISTS #{full_table} (\n  " .. table.concat(col_defs, ",\n  ") .. "\n);"
    db.query tx, "CREATE INDEX IF NOT EXISTS #{bk_idx_name} ON #{full_table} (#{bk_names_sql}, is_current);"

    -- Close current versions that changed hashdiff, were soft-deleted, or disappeared
    close_sql = [[
      WITH src AS (
        ]] .. spec.source_sql .. [[
      ),
      src_hashed AS (
        SELECT s.*, ]] .. src_hash_sql .. [[ AS scd_hashdiff
        FROM src s
      )
      UPDATE ]] .. full_table .. [[ t
      SET
        valid_to = CASE
          WHEN sh.event_ts IS NOT NULL AND sh.event_ts > t.valid_from THEN sh.event_ts
          ELSE t.valid_from + INTERVAL '1 millisecond'
        END,
        is_current = FALSE
      FROM (
        SELECT t2.]] .. sk_q .. [[, sh.event_ts, sh.is_deleted, sh.scd_hashdiff
        FROM ]] .. full_table .. [[ t2
        LEFT JOIN src_hashed sh
          ON ]] .. bk_join_sql\gsub("t%.", "t2.")\gsub("s%.", "sh.") .. [[
        WHERE t2.is_current = TRUE
          AND (
            sh.event_ts IS NULL
            OR sh.is_deleted = TRUE
            OR t2.scd_hashdiff IS DISTINCT FROM sh.scd_hashdiff
          )
      ) sh
      WHERE t.]] .. sk_q .. [[ = sh.]] .. sk_q .. [[;
    ]]
    res_close = db.query tx, close_sql

    -- Insert new active versions for brand-new keys or keys just closed due to attribute updates
    insert_sql = [[
      WITH src AS (
        ]] .. spec.source_sql .. [[
      ),
      src_hashed AS (
        SELECT
          s.*,
          ]] .. src_hash_sql .. [[ AS scd_hashdiff,
          COALESCE(
            (
              SELECT CASE
                WHEN s.event_ts <= MAX(t_old.valid_to) THEN MAX(t_old.valid_to)
                ELSE s.event_ts
              END
              FROM ]] .. full_table .. [[ t_old
              WHERE ]] .. bk_join_sql\gsub("t%.", "t_old.") .. [[
                AND t_old.is_current = FALSE
            ),
            s.event_ts
          ) AS effective_valid_from
        FROM src s
        WHERE NOT s.is_deleted
      )
      INSERT INTO ]] .. full_table .. [[ (
        ]] .. sk_q .. [[,
        ]] .. bk_names_sql .. [[,
        ]] .. attr_names_sql .. [[,
        scd_hashdiff,
        valid_from,
        valid_to,
        is_current
      )
      SELECT
        UPPER(ENCODE(DIGEST(CONCAT_WS('||', ]] .. src_bk_sql .. [[, TO_CHAR(s.effective_valid_from AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US')), 'md5'), 'hex')),
        ]] .. src_bk_sql .. [[,
        ]] .. src_attr_sql .. [[,
        s.scd_hashdiff,
        s.effective_valid_from,
        NULL::TIMESTAMPTZ,
        TRUE
      FROM src_hashed s
      WHERE NOT EXISTS (
        SELECT 1 FROM ]] .. full_table .. [[ t
        WHERE ]] .. bk_join_sql .. [[
          AND t.is_current = TRUE
      );
    ]]
    res_insert = db.query tx, insert_sql
    {
      closed: tonumber(res_close.affected_rows) or 0
      inserted: tonumber(res_insert.affected_rows) or 0
    }

{
  :sync_scd2_dimension
}
