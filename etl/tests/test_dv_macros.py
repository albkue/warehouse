from warehouse_etl.transform import dv_macros


def test_generates_pgcrypto_hash_expression():
    expression = dv_macros.hash_sql(["c_custkey"], "src")
    assert "DIGEST(CONCAT_WS('||'" in expression
    assert "'md5'" in expression
    assert 'src."c_custkey"' in expression


def test_hash_expression_supports_composite_keys():
    expression = dv_macros.hash_sql(["ps_partkey", "ps_suppkey"], "s")
    assert 's."ps_partkey"' in expression
    assert 's."ps_suppkey"' in expression


def test_rejects_empty_hash_columns():
    try:
        dv_macros.hash_sql([])
    except ValueError as exc:
        assert "at least one column" in str(exc)
    else:
        raise AssertionError("Expected ValueError")
