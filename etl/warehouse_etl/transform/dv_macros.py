from warehouse_etl import db


def hash_sql(columns: list[str], prefix: str | None = None) -> str:
    if not columns:
        raise ValueError("hash_sql requires at least one column")
    parts = []
    for column in columns:
        ident = db.quote_ident(column)
        expr = f"{prefix}.{ident}" if prefix else ident
        parts.append(
            f"COALESCE(NULLIF(UPPER(TRIM(CAST({expr} AS TEXT))), ''), '^^')"
        )
    return "UPPER(ENCODE(DIGEST(CONCAT_WS('||', " + ", ".join(parts) + "), 'md5'), 'hex'))"


def hashdiff_sql(columns: list[str], prefix: str | None = None) -> str:
    if not columns:
        raise ValueError("hashdiff_sql requires at least one column")
    parts = []
    for column in columns:
        ident = db.quote_ident(column)
        expr = f"{prefix}.{ident}" if prefix else ident
        parts.append(f"COALESCE(NULLIF(TRIM(CAST({expr} AS TEXT)), ''), '^^')")
    return "UPPER(ENCODE(DIGEST(CONCAT_WS('||', " + ", ".join(parts) + "), 'md5'), 'hex'))"


def build_stage_view(conn, spec: dict) -> None:
    schema_q = db.quote_ident(spec.get("schema") or "raw_vault")
    view_q = db.quote_ident(spec["name"])
    hash_cols = [
        f"{hash_sql(item['cols'], 'src')} AS {db.quote_ident(item['name'])}"
        for item in spec.get("hashes", ())
    ]
    hash_cols.extend(
        f"{hashdiff_sql(item['cols'], 'src')} AS {db.quote_ident(item['name'])}"
        for item in spec.get("hashdiffs", ())
    )
    extra_select = ",\n  " + ",\n  ".join(hash_cols) if hash_cols else ""
    sql = f"""
    CREATE SCHEMA IF NOT EXISTS {schema_q};
    CREATE OR REPLACE VIEW {schema_q}.{view_q} AS
    SELECT
      src.*{extra_select}
    FROM (
      {spec['source_sql']}
    ) src;
  """
    db.query(conn, sql)


def build_hub(conn, spec: dict) -> dict[str, int]:
    schema_q = db.quote_ident(spec.get("schema") or "raw_vault")
    table_q = db.quote_ident(spec["name"])
    hashkey_q = db.quote_ident(spec["hashkey"])
    business_keys = spec["business_keys"]
    bk_defs = [
        f"{db.quote_ident(item['name'])} {item['sql_type']} NOT NULL"
        for item in business_keys
    ]
    bk_names = [db.quote_ident(item["name"]) for item in business_keys]
    source_bk_names = [f"s.{db.quote_ident(item['name'])}" for item in business_keys]
    bk_defs_sql = ",\n      ".join(bk_defs)
    ddl = f"""
    CREATE SCHEMA IF NOT EXISTS {schema_q};
    CREATE TABLE IF NOT EXISTS {schema_q}.{table_q} (
      {hashkey_q} TEXT PRIMARY KEY,
      {bk_defs_sql},
      load_datetime TIMESTAMPTZ NOT NULL,
      record_source TEXT NOT NULL
    );
  """
    ins = f"""
    INSERT INTO {schema_q}.{table_q} (
      {hashkey_q}, {', '.join(bk_names)}, load_datetime, record_source
    )
    SELECT DISTINCT ON (s.{hashkey_q})
      s.{hashkey_q}, {', '.join(source_bk_names)}, s.load_datetime, s.record_source
    FROM {spec['source_relation']} s
    ORDER BY s.{hashkey_q}, s.load_datetime ASC
    ON CONFLICT ({hashkey_q}) DO NOTHING;
  """

    def run(tx):
        db.query(tx, ddl)
        result = db.query(tx, ins)
        return {"inserted": result.affected_rows}

    return db.with_transaction(conn, run)


def build_link(conn, spec: dict) -> dict[str, int]:
    schema_q = db.quote_ident(spec.get("schema") or "raw_vault")
    table_q = db.quote_ident(spec["name"])
    hashkey_q = db.quote_ident(spec["hashkey"])
    foreign_keys = spec["fks"]
    fk_defs = [f"{db.quote_ident(key)} TEXT NOT NULL" for key in foreign_keys]
    fk_names = [db.quote_ident(key) for key in foreign_keys]
    source_fk_names = [f"s.{db.quote_ident(key)}" for key in foreign_keys]
    fk_defs_sql = ",\n      ".join(fk_defs)
    ddl = f"""
    CREATE SCHEMA IF NOT EXISTS {schema_q};
    CREATE TABLE IF NOT EXISTS {schema_q}.{table_q} (
      {hashkey_q} TEXT PRIMARY KEY,
      {fk_defs_sql},
      load_datetime TIMESTAMPTZ NOT NULL,
      record_source TEXT NOT NULL
    );
  """
    ins = f"""
    INSERT INTO {schema_q}.{table_q} (
      {hashkey_q}, {', '.join(fk_names)}, load_datetime, record_source
    )
    SELECT DISTINCT ON (s.{hashkey_q})
      s.{hashkey_q}, {', '.join(source_fk_names)}, s.load_datetime, s.record_source
    FROM {spec['source_relation']} s
    ORDER BY s.{hashkey_q}, s.load_datetime ASC
    ON CONFLICT ({hashkey_q}) DO NOTHING;
  """

    def run(tx):
        db.query(tx, ddl)
        result = db.query(tx, ins)
        return {"inserted": result.affected_rows}

    return db.with_transaction(conn, run)


def build_sat(conn, spec: dict) -> dict[str, int]:
    schema_q = db.quote_ident(spec.get("schema") or "raw_vault")
    table_q = db.quote_ident(spec["name"])
    hashkey_q = db.quote_ident(spec["parent_hashkey"])
    hashdiff_q = db.quote_ident(spec["hashdiff"])
    payload = spec["payload"]
    payload_defs = [
        f"{db.quote_ident(column['name'])} {column['sql_type']}" for column in payload
    ]
    payload_names = [db.quote_ident(column["name"]) for column in payload]
    source_payload = [f"s.{db.quote_ident(column['name'])}" for column in payload]
    payload_defs_sql = ",\n      ".join(payload_defs)
    ddl = f"""
    CREATE SCHEMA IF NOT EXISTS {schema_q};
    CREATE TABLE IF NOT EXISTS {schema_q}.{table_q} (
      {hashkey_q} TEXT NOT NULL,
      load_datetime TIMESTAMPTZ NOT NULL,
      hashdiff TEXT NOT NULL,
      is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
      record_source TEXT NOT NULL,
      {payload_defs_sql},
      PRIMARY KEY ({hashkey_q}, load_datetime)
    );
  """
    ins = f"""
    WITH latest_sat AS (
      SELECT DISTINCT ON ({hashkey_q})
        {hashkey_q}, hashdiff, is_deleted, load_datetime
      FROM {schema_q}.{table_q}
      ORDER BY {hashkey_q}, load_datetime DESC
    )
    INSERT INTO {schema_q}.{table_q} (
      {hashkey_q}, load_datetime, hashdiff, is_deleted, record_source, {', '.join(payload_names)}
    )
    SELECT
      s.{hashkey_q},
      s.load_datetime,
      s.{hashdiff_q},
      s.is_deleted,
      s.record_source,
      {', '.join(source_payload)}
    FROM {spec['source_relation']} s
    LEFT JOIN latest_sat l
      ON l.{hashkey_q} = s.{hashkey_q}
    WHERE l.{hashkey_q} IS NULL
       OR l.hashdiff IS DISTINCT FROM s.{hashdiff_q}
       OR l.is_deleted IS DISTINCT FROM s.is_deleted
    ON CONFLICT ({hashkey_q}, load_datetime) DO NOTHING;
  """

    def run(tx):
        db.query(tx, ddl)
        result = db.query(tx, ins)
        return {"inserted": result.affected_rows}

    return db.with_transaction(conn, run)


def build_pit(conn, spec: dict) -> dict[str, bool]:
    schema_q = db.quote_ident(spec.get("schema") or "business_vault")
    table_q = db.quote_ident(spec["name"])

    def run(tx):
        db.query(tx, f"CREATE SCHEMA IF NOT EXISTS {schema_q};")
        db.query(tx, f"DROP TABLE IF EXISTS {schema_q}.{table_q} CASCADE;")
        db.query(tx, f"CREATE TABLE {schema_q}.{table_q} AS\n{spec['as_sql']};")
        for index_sql in spec.get("indexes") or ():
            db.query(tx, index_sql)
        return {"rebuilt": True}

    return db.with_transaction(conn, run)


def build_bridge(conn, spec: dict) -> dict[str, bool]:
    return build_pit(conn, spec)
