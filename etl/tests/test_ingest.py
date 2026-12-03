import pytest

from warehouse_etl import db
from warehouse_etl.ingest import consumer


class Message:
    def value(self):
        return b'{"op":"c","ts_ms":123}'

    def key(self):
        return b'{"id":7}'

    def topic(self):
        return "tpch.public.region"

    def partition(self):
        return 0

    def offset(self):
        return 4

    def error(self):
        return None


def test_to_row_defaults_when_payload_is_invalid():
    class InvalidMessage(Message):
        def value(self):
            return b"not-json"

    row = consumer.to_row(InvalidMessage())

    assert row["op"] == "t"
    assert row["ts_ms"] == 0


def test_kafka_offsets_are_committed_after_database_transaction(monkeypatch):
    events = []

    class Connection:
        def close(self):
            events.append("db_close")

    connection = Connection()

    class FakeConsumer:
        def __init__(self, settings):
            assert settings["enable.auto.commit"] is False

        def subscribe(self, topics):
            assert topics == ["tpch.public.region"]

        def poll(self, timeout):
            return Message() if not events else None

        def commit(self, asynchronous):
            events.append("kafka_commit")

        def close(self):
            events.append("consumer_close")

    def transaction(conn, callback):
        events.append("db_transaction")
        return callback(conn)

    monkeypatch.setattr(consumer, "Consumer", FakeConsumer)
    monkeypatch.setattr(db, "connect", lambda _: connection)
    monkeypatch.setattr(db, "with_transaction", transaction)
    monkeypatch.setattr(
        consumer,
        "write_batch",
        lambda conn, rows: events.append("db_write") or len(rows),
    )

    result = consumer.run(
        {
            "warehouse": {},
            "kafka": {
                "brokers": "kafka:9092",
                "group_id": "test",
                "batch_size": 1,
                "topics": ["tpch.public.region"],
            },
        }
    )

    assert result == {"consumed": 1, "inserted": 1, "batches": 1}
    assert events[:3] == ["db_transaction", "db_write", "kafka_commit"]
    assert events[-2:] == ["consumer_close", "db_close"]


def test_database_failure_does_not_commit_kafka_offsets(monkeypatch):
    events = []

    class Connection:
        def close(self):
            events.append("db_close")

    connection = Connection()

    class FakeConsumer:
        def __init__(self, settings):
            pass

        def subscribe(self, topics):
            pass

        def poll(self, timeout):
            return Message()

        def commit(self, asynchronous):
            events.append("kafka_commit")

        def close(self):
            events.append("consumer_close")

    def failed_transaction(conn, callback):
        raise RuntimeError("database unavailable")

    monkeypatch.setattr(consumer, "Consumer", FakeConsumer)
    monkeypatch.setattr(db, "connect", lambda _: connection)
    monkeypatch.setattr(db, "with_transaction", failed_transaction)

    with pytest.raises(RuntimeError, match="database unavailable"):
        consumer.run(
            {
                "warehouse": {},
                "kafka": {
                    "brokers": "kafka:9092",
                    "group_id": "test",
                    "batch_size": 1,
                    "topics": ["tpch.public.region"],
                },
            }
        )

    assert "kafka_commit" not in events
    assert events == ["consumer_close", "db_close"]
