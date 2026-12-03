from warehouse_etl import db


def _join_cols(columns: list[dict], prefix: str | None = None) -> str:
    parts = []
    for column in columns:
        ident = db.quote_ident(column["name"])
        parts.append(f"{prefix}.{ident}" if prefix else ident)
    return ", ".join(parts)


def _hash_concat(columns: list[dict], prefix: str | None = None) -> str:
    parts = []
    for column in columns:
        ident = db.quote_ident(column["name"])
        expr = f"{prefix}.{ident}" if prefix else ident
        parts.append(f"COALESCE(NULLIF(TRIM(CAST({expr} AS TEXT)), ''), '^^')")
    return "UPPER(ENCODE(DIGEST(CONCAT_WS('||', " + ", ".join(parts) + "), 'md5'), 'hex'))"


def sync_scd2_dimension(conn, spec: dict) -> dict[str, int]:
    schema_q = db.quote_ident(spec["schema"])
    table_q = db.quote_ident(spec["table"])
    full_table = f"{schema_q}.{table_q}"
    sk_q = db.quote_ident(spec["surrogate_key"])

    col_defs = [f"{sk_q} TEXT PRIMARY KEY"]
    for business_key in spec["business_keys"]:
        col_defs.append(
            f"{db.quote_ident(business_key['name'])} {business_key['sql_type']} NOT NULL"
        )
    for attribute in spec["attributes"]:
        col_defs.append(
            f"{db.quote_ident(attribute['name'])} {attribute['sql_type']}"
        )
    col_defs.extend(
        (
            "scd_hashdiff TEXT NOT NULL",
            "valid_from TIMESTAMPTZ NOT NULL",
            "valid_to TIMESTAMPTZ",
            "is_current BOOLEAN NOT NULL DEFAULT TRUE",
        )
    )

    bk_names_sql = _join_cols(spec["business_keys"])
    attr_names_sql = _join_cols(spec["attributes"])
    src_bk_sql = _join_cols(spec["business_keys"], "s")
    src_attr_sql = _join_cols(spec["attributes"], "s")
    src_hash_sql = _hash_concat(spec["attributes"], "s")
    bk_join_sql = " AND ".join(
        f"t.{db.quote_ident(business_key['name'])} = s.{db.quote_ident(business_key['name'])}"
        for business_key in spec["business_keys"]
    )
    bk_idx_name = db.quote_ident(f"idx_{spec['table']}_bk_current")
    col_defs_sql = ",\n  ".join(col_defs)

    def run(tx):
        db.query(tx, f"CREATE SCHEMA IF NOT EXISTS {schema_q};")
        db.query(
            tx,
            f"CREATE TABLE IF NOT EXISTS {full_table} (\n  {col_defs_sql}\n);",
        )
        db.query(
            tx,
            f"CREATE INDEX IF NOT EXISTS {bk_idx_name} ON {full_table} "
            f"({bk_names_sql}, is_current);",
        )

        close_sql = f"""
      WITH src AS (
        {spec['source_sql']}
      ),
      src_hashed AS (
        SELECT s.*, {src_hash_sql} AS scd_hashdiff
        FROM src s
      )
      UPDATE {full_table} t
      SET
        valid_to = CASE
          WHEN sh.event_ts IS NOT NULL AND sh.event_ts > t.valid_from THEN sh.event_ts
          ELSE t.valid_from + INTERVAL '1 millisecond'
        END,
        is_current = FALSE
      FROM (
        SELECT t2.{sk_q}, sh.event_ts, sh.is_deleted, sh.scd_hashdiff
        FROM {full_table} t2
        LEFT JOIN src_hashed sh
          ON {bk_join_sql.replace('t.', 't2.').replace('s.', 'sh.')}
        WHERE t2.is_current = TRUE
          AND (
            sh.event_ts IS NULL
            OR sh.is_deleted = TRUE
            OR t2.scd_hashdiff IS DISTINCT FROM sh.scd_hashdiff
          )
      ) sh
      WHERE t.{sk_q} = sh.{sk_q};
    """
        res_close = db.query(tx, close_sql)

        insert_sql = f"""
      WITH src AS (
        {spec['source_sql']}
      ),
      src_hashed AS (
        SELECT
          s.*,
          {src_hash_sql} AS scd_hashdiff,
          COALESCE(
            (
              SELECT CASE
                WHEN s.event_ts <= MAX(t_old.valid_to) THEN MAX(t_old.valid_to)
                ELSE s.event_ts
              END
              FROM {full_table} t_old
              WHERE {bk_join_sql.replace('t.', 't_old.')}
                AND t_old.is_current = FALSE
            ),
            s.event_ts
          ) AS effective_valid_from
        FROM src s
        WHERE NOT s.is_deleted
      )
      INSERT INTO {full_table} (
        {sk_q},
        {bk_names_sql},
        {attr_names_sql},
        scd_hashdiff,
        valid_from,
        valid_to,
        is_current
      )
      SELECT
        UPPER(ENCODE(DIGEST(CONCAT_WS('||', {src_bk_sql}, TO_CHAR(s.effective_valid_from AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US')), 'md5'), 'hex')),
        {src_bk_sql},
        {src_attr_sql},
        s.scd_hashdiff,
        s.effective_valid_from,
        NULL::TIMESTAMPTZ,
        TRUE
      FROM src_hashed s
      WHERE NOT EXISTS (
        SELECT 1 FROM {full_table} t
        WHERE {bk_join_sql}
          AND t.is_current = TRUE
      );
    """
        res_insert = db.query(tx, insert_sql)
        return {
            "closed": res_close.affected_rows,
            "inserted": res_insert.affected_rows,
        }

    return db.with_transaction(conn, run)
