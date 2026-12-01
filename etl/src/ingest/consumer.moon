cjson = require "cjson.safe"
db = require "db"
rdk = require "ingest.rdkafka_ffi"

-- Kafka -> raw_cdc micro-batch sink.
-- Guarantees: auto-commit disabled; each batch is written in ONE warehouse transaction
-- with ON CONFLICT DO NOTHING; Kafka offsets are committed ONLY after COMMIT succeeds.

POLL_TIMEOUT_MS = 2000
MAX_IDLE_POLLS = 15 -- stop after ~30s of silence even if EOF was never signalled

to_row = (m) ->
  op, ts_ms = "t", 0
  if m.payload
    decoded = cjson.decode m.payload
    if decoded
      op = decoded.op or "u"
      ts_ms = tonumber(decoded.ts_ms) or 0
  {
    topic: m.topic
    partition: m.partition
    offset: m.offset
    op: op
    ts_ms: ts_ms
    key: m.key
    payload: m.payload
  }

write_batch = (pg, rows) ->
  values = {}
  for r in *rows
    key_sql = if r.key then "#{db.quote_literal r.key}::jsonb" else "NULL::jsonb"
    payload_sql = if r.payload then "#{db.quote_literal r.payload}::jsonb" else "NULL::jsonb"
    table.insert values, "(" .. table.concat({
      db.quote_literal r.topic
      tostring r.partition
      tostring r.offset
      db.quote_literal r.op
      tostring r.ts_ms
      key_sql
      payload_sql
    }, ", ") .. ")"

  sql = [[
    INSERT INTO raw_cdc.cdc_events
      (kafka_topic, kafka_partition, kafka_offset, op, ts_ms, message_key, payload)
    VALUES
  ]] .. table.concat(values, ",\n") .. [[
    ON CONFLICT (kafka_topic, kafka_partition, kafka_offset) DO NOTHING;
  ]]
  res = db.query pg, sql
  tonumber(res.affected_rows) or 0

run = (cfg) ->
  kcfg = cfg.kafka
  pg = db.connect cfg.warehouse
  rk = rdk.new_consumer {
    "bootstrap.servers": kcfg.brokers
    "group.id": kcfg.group_id
    "enable.auto.commit": "false"
    "auto.offset.reset": "earliest"
    "enable.partition.eof": "true"
  }
  rdk.subscribe rk, kcfg.topics

  expected_partitions = #kcfg.topics
  at_eof = {}
  eof_count = 0
  idle_polls = 0
  consumed, inserted, batches = 0, 0, 0
  batch = {}

  flush = ->
    return if #batch == 0
    n = db.with_transaction pg, (tx) -> write_batch tx, batch
    rdk.commit_sync rk -- only after the DB transaction committed
    inserted += n
    batches += 1
    batch = {}

  while true
    m = rdk.poll rk, POLL_TIMEOUT_MS
    if m == nil
      idle_polls += 1
      flush!
      break if idle_polls >= MAX_IDLE_POLLS
    else
      idle_polls = 0
      pkey = "#{m.topic}:#{m.partition}"
      if m.err == rdk.ERR_PARTITION_EOF
        unless at_eof[pkey]
          at_eof[pkey] = true
          eof_count += 1
        if eof_count >= expected_partitions
          flush!
          break
      elseif m.err != 0
        io.stderr\write "[ingest] kafka error #{m.err} on #{pkey}\n"
      else
        if at_eof[pkey]
          at_eof[pkey] = nil
          eof_count -= 1
        table.insert batch, to_row(m)
        consumed += 1
        if #batch >= kcfg.batch_size
          flush!

  flush!
  rdk.close rk
  pg\disconnect!
  print string.format "[ingest] consumed=%d inserted=%d (duplicates skipped=%d) batches=%d group=%s",
    consumed, inserted, consumed - inserted, batches, kcfg.group_id
  { :consumed, :inserted, :batches }

{
  :to_row
  :run
}
