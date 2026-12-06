from warehouse_etl.config import env_int, load


def test_env_int_floors_numeric_value(monkeypatch):
    monkeypatch.setenv("ETL_TEST_INT", "3.8")

    assert env_int("ETL_TEST_INT", 0) == 3


def test_env_int_uses_default_for_invalid_value(monkeypatch):
    monkeypatch.setenv("ETL_TEST_INT", "not-a-number")

    assert env_int("ETL_TEST_INT", 7) == 7


def test_kafka_group_id_default(monkeypatch):
    monkeypatch.delenv("KAFKA_GROUP_ID", raising=False)

    assert load()["kafka"]["group_id"] == "warehouse-python-sink"
