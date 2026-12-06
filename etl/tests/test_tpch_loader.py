import pytest

from warehouse_etl.loader import tpch_loader


def test_strips_trailing_pipe():
    assert tpch_loader.strip_trailing_pipe("0|AFRICA|comment|") == "0|AFRICA|comment"
    assert tpch_loader.strip_trailing_pipe("a|b") == "a|b"


def test_parses_row_to_expected_fields():
    assert tpch_loader.parse_row("1|AMERICA|comment|", 3) == [
        "1",
        "AMERICA",
        "comment",
    ]


def test_keeps_empty_trailing_fields():
    assert tpch_loader.parse_row("1|x||", 3) == ["1", "x", ""]


def test_fails_on_column_count_mismatch():
    with pytest.raises(ValueError, match="Expected 3 fields"):
        tpch_loader.parse_row("1|only_two|", 3)


def test_defines_expected_tpc_h_table_widths():
    assert {table: len(columns) for table, columns in tpch_loader.TABLE_COLS.items()} == {
        "region": 3,
        "nation": 4,
        "supplier": 7,
        "customer": 8,
        "part": 9,
        "partsupp": 5,
        "orders": 9,
        "lineitem": 16,
    }
