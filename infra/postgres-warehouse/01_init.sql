-- Warehouse PostgreSQL Initialization

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE SCHEMA IF NOT EXISTS raw_cdc;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS edw_3nf;
CREATE SCHEMA IF NOT EXISTS marts_inmon;
CREATE SCHEMA IF NOT EXISTS marts_kimball;
CREATE SCHEMA IF NOT EXISTS raw_vault;
CREATE SCHEMA IF NOT EXISTS business_vault;
CREATE SCHEMA IF NOT EXISTS bi;

CREATE TABLE IF NOT EXISTS raw_cdc.cdc_events (
    event_id        BIGSERIAL PRIMARY KEY,
    kafka_topic     TEXT NOT NULL,
    kafka_partition INT NOT NULL,
    kafka_offset    BIGINT NOT NULL,
    op              TEXT,
    ts_ms           BIGINT,
    message_key     JSONB,
    payload         JSONB,
    ingested_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_raw_cdc_kafka_coord UNIQUE (kafka_topic, kafka_partition, kafka_offset)
);

CREATE INDEX IF NOT EXISTS idx_raw_cdc_topic_order
    ON raw_cdc.cdc_events (kafka_topic, ts_ms, kafka_offset, event_id);
