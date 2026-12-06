import math
import os
from typing import Any


TPCH_TABLES = (
    "region",
    "nation",
    "supplier",
    "customer",
    "part",
    "partsupp",
    "orders",
    "lineitem",
)
TPCH_TOPICS = tuple(f"tpch.public.{table}" for table in TPCH_TABLES)


def env_str(key: str, default_val: str) -> str:
    value = os.getenv(key)
    return default_val if value is None or value == "" else value


def env_int(key: str, default_val: int) -> int:
    try:
        return math.floor(float(os.getenv(key, "")))
    except (OverflowError, ValueError):
        return default_val


def load() -> dict[str, Any]:
    return {
        "source": {
            "host": env_str("SOURCE_DB_HOST", "postgres-source"),
            "port": env_int("SOURCE_DB_PORT", 5432),
            "database": env_str("SOURCE_DB_NAME", "tpch_source"),
            "user": env_str("SOURCE_DB_USER", "tpch"),
            "password": env_str("SOURCE_DB_PASSWORD", "tpch_pass"),
        },
        "warehouse": {
            "host": env_str("WAREHOUSE_DB_HOST", "postgres-warehouse"),
            "port": env_int("WAREHOUSE_DB_PORT", 5432),
            "database": env_str("WAREHOUSE_DB_NAME", "warehouse"),
            "user": env_str("WAREHOUSE_DB_USER", "warehouse"),
            "password": env_str("WAREHOUSE_DB_PASSWORD", "warehouse_pass"),
        },
        "kafka": {
            "brokers": env_str("KAFKA_BROKERS", "kafka:9092"),
            "group_id": env_str("KAFKA_GROUP_ID", "warehouse-python-sink"),
            "batch_size": env_int("KAFKA_BATCH_SIZE", 2000),
            "topics": TPCH_TOPICS,
        },
        "tpch": {
            "scale_mode": env_str("TPCH_SCALE_MODE", "dev"),
            "dev_orders": env_int("TPCH_DEV_ORDERS", 500),
            "seed": env_int("RAW_CDC_SEED", 42),
            "data_dir": env_str("TPCH_DATA_DIR", "/app/data/tpch"),
            "base_url": env_str(
                "TPCH_BASE_URL",
                "https://raw.githubusercontent.com/aleaugustoplus/tpch-data/master",
            ),
            "tables": TPCH_TABLES,
        },
        "connect_url": env_str("CONNECT_URL", "http://connect:8083"),
    }
