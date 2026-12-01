seed = require "seeds.tpch_seed"

describe "seeds.tpch_seed", ->
  it "includes all 8 TPC-H topics and r/c/u/d/t operations", ->
    events = seed.build_seed_events!
    topics = {}
    ops = {}
    has_tombstone = false

    for ev in *events
      topics[ev.kafka_topic] = true
      ops[ev.op] = true
      if ev.op == "t" and ev.payload == nil and ev.message_key != nil
        has_tombstone = true

    for tbl in *{"region", "nation", "supplier", "customer", "part", "partsupp", "orders", "lineitem"}
      assert.is_true topics["tpch.public.#{tbl}"], "missing topic #{tbl}"

    for op in *{"r", "c", "u", "d", "t"}
      assert.is_true ops[op], "missing op #{op}"

    assert.is_true has_tombstone
