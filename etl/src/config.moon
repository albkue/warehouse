getenv = os.getenv

env_str = (key, default_val) ->
  v = getenv key
  if v == nil or v == ""
    default_val
  else
    v

env_int = (key, default_val) ->
  v = getenv key
  n = tonumber v
  if n == nil
    default_val
  else
    math.floor n

TPCH_TABLES = {
  "region"
  "nation"
  "supplier"
  "customer"
  "part"
  "partsupp"
  "orders"
  "lineitem"
}

TPCH_TOPICS = ["tpch.public.#{t}" for t in *TPCH_TABLES]

load = ->
  {
    source:
      host: env_str "SOURCE_DB_HOST", "postgres-source"
      port: env_int "SOURCE_DB_PORT", 5432
      database: env_str "SOURCE_DB_NAME", "tpch_source"
      user: env_str "SOURCE_DB_USER", "tpch"
      password: env_str "SOURCE_DB_PASSWORD", "tpch_pass"
    warehouse:
      host: env_str "WAREHOUSE_DB_HOST", "postgres-warehouse"
      port: env_int "WAREHOUSE_DB_PORT", 5432
      database: env_str "WAREHOUSE_DB_NAME", "warehouse"
      user: env_str "WAREHOUSE_DB_USER", "warehouse"
      password: env_str "WAREHOUSE_DB_PASSWORD", "warehouse_pass"
    kafka:
      brokers: env_str "KAFKA_BROKERS", "kafka:9092"
      group_id: env_str "KAFKA_GROUP_ID", "warehouse-moonscript-sink"
      batch_size: env_int "KAFKA_BATCH_SIZE", 2000
      topics: TPCH_TOPICS
    tpch:
      scale_mode: env_str "TPCH_SCALE_MODE", "dev"
      dev_orders: env_int "TPCH_DEV_ORDERS", 500
      data_dir: env_str "TPCH_DATA_DIR", "/app/data/tpch"
      base_url: env_str "TPCH_BASE_URL", "https://raw.githubusercontent.com/aleaugustoplus/tpch-data/master"
      tables: TPCH_TABLES
    connect_url: env_str "CONNECT_URL", "http://connect:8083"
  }

{
  :load
  :env_str
  :env_int
  :TPCH_TABLES
  :TPCH_TOPICS
}
