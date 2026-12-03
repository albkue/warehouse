from warehouse_etl.seeds import tpch_seed


def test_seed_covers_topics_operations_and_tombstones():
    events = tpch_seed.build_seed_events()
    topics = {event["kafka_topic"] for event in events}
    operations = {event["op"] for event in events}
    has_tombstone = any(
        event["op"] == "t"
        and event["payload"] is None
        and event["message_key"] is not None
        for event in events
    )

    assert topics == {f"tpch.public.{table}" for table in (
        "region",
        "nation",
        "supplier",
        "customer",
        "part",
        "partsupp",
        "orders",
        "lineitem",
    )}
    assert operations == {"r", "c", "u", "d", "t"}
    assert has_tombstone
    assert len(events) == 55
