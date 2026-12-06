from collections.abc import Callable, Iterable
from time import perf_counter
from typing import Any, TypeVar

import psycopg
from psycopg.rows import dict_row


T = TypeVar("T")


class QueryResult(list[dict[str, Any]]):
    def __init__(self, rows: Iterable[dict[str, Any]], affected_rows: int) -> None:
        super().__init__(rows)
        self.affected_rows = affected_rows


def quote_ident(ident: str) -> str:
    if not isinstance(ident, str) or not ident:
        raise ValueError("Identifier must be a non-empty string")
    return '"' + ident.replace('"', '""') + '"'


def quote_literal(value: Any) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "TRUE" if value else "FALSE"
    if isinstance(value, (int, float)):
        return str(value)
    return "'" + str(value).replace("'", "''") + "'"


def connect(db_cfg: dict[str, Any]) -> psycopg.Connection:
    try:
        return psycopg.connect(
            host=db_cfg["host"],
            port=db_cfg["port"],
            dbname=db_cfg["database"],
            user=db_cfg["user"],
            password=db_cfg["password"],
            autocommit=True,
            row_factory=dict_row,
        )
    except psycopg.Error as exc:
        raise RuntimeError(
            "Failed to connect to PostgreSQL "
            f"({db_cfg['host']}:{db_cfg['port']}/{db_cfg['database']}): {exc}"
        ) from exc


def query(
    conn: psycopg.Connection,
    sql: str,
    params: Iterable[Any] | None = None,
) -> QueryResult:
    try:
        with conn.cursor() as cursor:
            cursor.execute(sql, params)
            rows = cursor.fetchall() if cursor.description else []
            return QueryResult(rows, cursor.rowcount)
    except psycopg.Error as exc:
        preview = sql[:300]
        raise RuntimeError(f"SQL query failed: {exc}\nSQL preview:\n{preview}") from exc


def exec_many(conn: psycopg.Connection, statements: Iterable[str]) -> None:
    for sql in statements:
        if sql and sql.strip():
            query(conn, sql)


def with_transaction(conn: psycopg.Connection, fn: Callable[[psycopg.Connection], T]) -> T:
    with conn.transaction():
        return fn(conn)


def measure_ms(fn: Callable[[], T]) -> tuple[T, float]:
    started = perf_counter()
    result = fn()
    return result, (perf_counter() - started) * 1000.0
