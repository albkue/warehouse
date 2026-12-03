import json
import sys

from confluent_kafka import Consumer, KafkaError

from warehouse_etl import db


POLL_TIMEOUT_MS = 2000
MAX_IDLE_POLLS = 15


def to_row(message) -> dict:
    operation = "t"
    timestamp_ms = 0
    payload_bytes = message.value()
    payload = payload_bytes.decode("utf-8") if payload_bytes is not None else None
    if payload is not None:
        try:
            decoded = json.loads(payload)
        except json.JSONDecodeError:
            decoded = None
        if isinstance(decoded, dict):
            operation = decoded.get("op") or "u"
            try:
                timestamp_ms = int(decoded.get("ts_ms") or 0)
            except (TypeError, ValueError):
                timestamp_ms = 0
    key_bytes = message.key()
    key = key_bytes.decode("utf-8") if key_bytes is not None else None
    return {
        "topic": message.topic(),
        "partition": message.partition(),
        "offset": message.offset(),
        "op": operation,
        "ts_ms": timestamp_ms,
        "key": key,
        "payload": payload,
    }


def write_batch(conn, rows: list[dict]) -> int:
    values = []
    for row in rows:
        key_sql = (
            f"{db.quote_literal(row['key'])}::jsonb"
            if row["key"]
            else "NULL::jsonb"
        )
        payload_sql = (
            f"{db.quote_literal(row['payload'])}::jsonb"
            if row["payload"]
            else "NULL::jsonb"
        )
        values.append(
            "("
            + ", ".join(
                (
                    db.quote_literal(row["topic"]),
                    str(row["partition"]),
                    str(row["offset"]),
                    db.quote_literal(row["op"]),
                    str(row["ts_ms"]),
                    key_sql,
                    payload_sql,
                )
            )
            + ")"
        )
    sql = """
    INSERT INTO raw_cdc.cdc_events
      (kafka_topic, kafka_partition, kafka_offset, op, ts_ms, message_key, payload)
    VALUES
    """ + ",\n".join(values) + """
    ON CONFLICT (kafka_topic, kafka_partition, kafka_offset) DO NOTHING;
    """
    return db.query(conn, sql).affected_rows


def run(cfg: dict) -> dict[str, int]:
    kafka_cfg = cfg["kafka"]
    conn = db.connect(cfg["warehouse"])
    consumer = Consumer(
        {
            "bootstrap.servers": kafka_cfg["brokers"],
            "group.id": kafka_cfg["group_id"],
            "enable.auto.commit": False,
            "auto.offset.reset": "earliest",
            "enable.partition.eof": True,
        }
    )
    consumer.subscribe(list(kafka_cfg["topics"]))

    expected_partitions = len(kafka_cfg["topics"])
    at_eof: set[str] = set()
    consumed = 0
    inserted = 0
    batches = 0
    idle_polls = 0
    batch: list[dict] = []

    def flush() -> None:
        nonlocal batch, inserted, batches
        if not batch:
            return
        count = db.with_transaction(conn, lambda tx: write_batch(tx, batch))
        consumer.commit(asynchronous=False)
        inserted += count
        batches += 1
        batch = []

    try:
        while True:
            message = consumer.poll(POLL_TIMEOUT_MS / 1000)
            if message is None:
                idle_polls += 1
                flush()
                if idle_polls >= MAX_IDLE_POLLS:
                    break
                continue

            idle_polls = 0
            topic_partition = f"{message.topic()}:{message.partition()}"
            error = message.error()
            if error is not None:
                if error.code() == KafkaError._PARTITION_EOF:
                    if topic_partition not in at_eof:
                        at_eof.add(topic_partition)
                    if len(at_eof) >= expected_partitions:
                        flush()
                        break
                else:
                    print(
                        f"[ingest] kafka error {error} on {topic_partition}",
                        file=sys.stderr,
                    )
                continue

            at_eof.discard(topic_partition)
            batch.append(to_row(message))
            consumed += 1
            if len(batch) >= kafka_cfg["batch_size"]:
                flush()

        flush()
    finally:
        consumer.close()
        conn.close()
    print(
        "[ingest] consumed={consumed} inserted={inserted} "
        "(duplicates skipped={duplicates}) batches={batches} group={group}".format(
            consumed=consumed,
            inserted=inserted,
            duplicates=consumed - inserted,
            batches=batches,
            group=kafka_cfg["group_id"],
        )
    )
    return {"consumed": consumed, "inserted": inserted, "batches": batches}
