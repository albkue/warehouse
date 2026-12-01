ffi = require "ffi"

-- Minimal LuaJIT FFI binding over librdkafka (high-level consumer).
-- ABI reference: librdkafka rdkafka.h (rd_kafka_message_t layout is public ABI).

ffi.cdef [[
typedef struct rd_kafka_s rd_kafka_t;
typedef struct rd_kafka_conf_s rd_kafka_conf_t;
typedef struct rd_kafka_topic_s rd_kafka_topic_t;
typedef struct rd_kafka_topic_partition_list_s rd_kafka_topic_partition_list_t;

typedef struct rd_kafka_message_s {
  int err;
  rd_kafka_topic_t *rkt;
  int32_t partition;
  void *payload;
  size_t len;
  void *key;
  size_t key_len;
  int64_t offset;
  void *_private;
} rd_kafka_message_t;

rd_kafka_conf_t *rd_kafka_conf_new(void);
int rd_kafka_conf_set(rd_kafka_conf_t *conf, const char *name, const char *value,
                      char *errstr, size_t errstr_size);
rd_kafka_t *rd_kafka_new(int type, rd_kafka_conf_t *conf, char *errstr, size_t errstr_size);
int rd_kafka_poll_set_consumer(rd_kafka_t *rk);
rd_kafka_topic_partition_list_t *rd_kafka_topic_partition_list_new(int size);
void *rd_kafka_topic_partition_list_add(rd_kafka_topic_partition_list_t *rktparlist,
                                        const char *topic, int32_t partition);
void rd_kafka_topic_partition_list_destroy(rd_kafka_topic_partition_list_t *rktparlist);
int rd_kafka_subscribe(rd_kafka_t *rk, const rd_kafka_topic_partition_list_t *topics);
rd_kafka_message_t *rd_kafka_consumer_poll(rd_kafka_t *rk, int timeout_ms);
void rd_kafka_message_destroy(rd_kafka_message_t *rkmessage);
const char *rd_kafka_topic_name(const rd_kafka_topic_t *rkt);
int rd_kafka_commit(rd_kafka_t *rk, const rd_kafka_topic_partition_list_t *offsets, int async);
int rd_kafka_consumer_close(rd_kafka_t *rk);
void rd_kafka_destroy(rd_kafka_t *rk);
]]

lib = ffi.load "librdkafka.so.1"

RD_KAFKA_CONSUMER = 1
ERR_PARTITION_EOF = -191

new_consumer = (settings) ->
  conf = lib.rd_kafka_conf_new!
  errbuf = ffi.new "char[512]"
  for k, v in pairs settings
    if lib.rd_kafka_conf_set(conf, k, v, errbuf, 512) != 0
      error "rd_kafka_conf_set(#{k}) failed: #{ffi.string errbuf}"
  rk = lib.rd_kafka_new RD_KAFKA_CONSUMER, conf, errbuf, 512
  if rk == nil
    error "rd_kafka_new failed: #{ffi.string errbuf}"
  lib.rd_kafka_poll_set_consumer rk
  rk

subscribe = (rk, topics) ->
  list = lib.rd_kafka_topic_partition_list_new #topics
  for t in *topics
    lib.rd_kafka_topic_partition_list_add list, t, -1
  err = lib.rd_kafka_subscribe rk, list
  lib.rd_kafka_topic_partition_list_destroy list
  if err != 0
    error "rd_kafka_subscribe failed with error code #{err}"

-- Returns nil on timeout, otherwise a plain Lua table (message already destroyed).
poll = (rk, timeout_ms) ->
  msg = lib.rd_kafka_consumer_poll rk, timeout_ms
  if msg == nil
    return nil
  result = {
    err: tonumber msg.err
    topic: if msg.rkt != nil then ffi.string(lib.rd_kafka_topic_name msg.rkt) else nil
    partition: tonumber msg.partition
    offset: tonumber msg.offset
    payload: if msg.payload != nil and msg.len > 0 then ffi.string(msg.payload, msg.len) else nil
    key: if msg.key != nil and msg.key_len > 0 then ffi.string(msg.key, msg.key_len) else nil
  }
  lib.rd_kafka_message_destroy msg
  result

-- Synchronous commit of the offsets consumed so far for the current assignment.
commit_sync = (rk) ->
  err = lib.rd_kafka_commit rk, nil, 0
  if err != 0
    error "rd_kafka_commit failed with error code #{err}"

close = (rk) ->
  lib.rd_kafka_consumer_close rk
  lib.rd_kafka_destroy rk

{
  :ERR_PARTITION_EOF
  :new_consumer
  :subscribe
  :poll
  :commit_sync
  :close
}
