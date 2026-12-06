import pytest

from warehouse_etl import db


def test_quotes_identifiers():
    assert db.quote_ident("orders") == '"orders"'
    assert db.quote_ident('weird"col') == '"weird""col"'


@pytest.mark.parametrize(
    ("value", "expected"),
    [
        (None, "NULL"),
        (42, "42"),
        (True, "TRUE"),
        ("O'Brien", "'O''Brien'"),
    ],
)
def test_quotes_literals(value, expected):
    assert db.quote_literal(value) == expected


def test_rejects_empty_identifiers():
    with pytest.raises(ValueError, match="non-empty"):
        db.quote_ident("")
