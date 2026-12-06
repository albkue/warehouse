# CLAUDE.md — Open-Source Multi-Architecture Data Warehouse

Migrated from AGENTS.md + GEMINI.md. The ETL is now **Python** (`etl/warehouse_etl/`); MoonScript is retired.

## 1. Overview

End-to-end, zero-cost, open-source data warehouse benchmarked on **TPC-H** (`https://github.com/aleaugustoplus/tpch-data`). Postgres WAL CDC (Debezium -> Kafka) lands in `raw_cdc`, then the **same dataset** is materialized as **Inmon (3NF)**, **Kimball (star)** and **Data Vault 2.0**.

- **Primary ETL (Python 3.11+)**: TPC-H loader, RF1/RF2/SCD2 CDC mutator, Kafka micro-batch consumer, SQL DAG runner, SCD2 engine, DV2 macros, KPI parity tests, benchmark harness.
- **Comparison track**: `dbt Core` (`dbt-postgres`) + `AutomateDV` in `dbt_warehouse/`, writing isolated `dbt_*` schemas over the same `raw_cdc`. Benchmarks (a) Inmon vs Kimball vs DV2 on TPC-H Q1/Q3/Q5/Q6/Q10 and (b) Python ETL vs dbt.
- **BI**: Power BI Desktop via `bi/` semantic SQL views + `.pbids`.

## 2. Layout

```text
warehouse/
├── docker-compose.yml, .env.example, .gitattributes
├── data/tpch/                 # gitignored *.tbl.gz cache
├── infra/{postgres-source,postgres-warehouse,debezium}/
├── etl/                       # pyproject.toml, Dockerfile
│   ├── warehouse_etl/         # cli, config, db, loader/, ingest/, transform/ (dag, scd2, dv_macros),
│   │                          # models/ (staging, inmon, kimball, data_vault), seeds/, tests/ (KPI runner), benchmark/
│   └── tests/                 # pytest suite
├── dbt_warehouse/             # dbt + AutomateDV mirror
├── bi/                        # Power BI assets
├── benchmarks/                # results JSON + BENCHMARK_REPORT.md
└── .github/workflows/ci.yml   # pytest on push/PR
```

## 3. Schema contracts

All 8 TPC-H entities (`region, nation, supplier, customer, part, partsupp, orders, lineitem`) flow through every layer.

- Python schemas: `raw_cdc`, `staging`, `edw_3nf`, `marts_inmon`, `marts_kimball`, `raw_vault`, `business_vault`. dbt schemas: same names prefixed `dbt_` (via `generate_schema_name` override).
- **`raw_cdc`**: append-only; `payload JSONB`, `op` (c/u/d/r), `ts_ms`, `kafka_topic/partition/offset`, `ingested_at`; `UNIQUE (kafka_topic, kafka_partition, kafka_offset)` so retries use `ON CONFLICT DO NOTHING`.
- **`staging` (`stg_*`)**: typed columns from payload; `op='d'` and tombstones become soft deletes (`is_deleted`, `deleted_at`); dedupe per business key by `(ts_ms, kafka_offset)`.
- **Inmon**: `edw_3nf` strict 3NF with PK/FK tests; `marts_inmon` (Sales, Finance & Supply Chain) fed **only** from `edw_3nf`.
- **Kimball**: SCD2 `dim_customer/supplier/part`, role-playing `dim_date`, `fact_lineitem`, `fact_orders`, deterministic surrogate keys.
- **Data Vault 2.0**: pgcrypto hashes + `load_datetime` + `record_source`; hubs, links, satellites (hashdiff + soft-delete); `business_vault` PIT/bridge + presentation views (`vw_*`).

## 4. Engineering invariants

- Parameterized queries or `db.quote_ident`/`quote_literal` only; never interpolate payload values into SQL.
- TPC-H `.tbl.gz` rows end with a trailing `|`; the loader must strip it.
- `TPCH_SCALE_MODE=dev` (default; development, CI, CDC smoke tests) vs `full` (benchmark runs, chunked/throttled loading).
- Kafka consumer: `enable.auto.commit=false`, single DB transaction with `ON CONFLICT DO NOTHING`, commit offsets only after DB commit.
- Idempotency: running `build` (or `dbt build`) twice on unchanged input gives zero duplicate rows and identical metrics.
- Cross-architecture KPI parity (active order/lineitem counts, gross price, discounted revenue, net taxed charge, supply cost, active customer/supplier counts) across Inmon, Kimball, DV2, and between Python and `dbt_*`.
- Data-quality checks: unique, not_null, accepted_values, relationships.

## 5. Commands

Run from `etl/` (or `docker compose run --rm etl ...`):

- `pip install -e ".[test]"` then `pytest`
- `warehouse-etl <cmd>` (or `python -m warehouse_etl.cli <cmd>`): `seed`, `load-tpch`, `mutate`, `ingest`, `build` (run twice to prove idempotency), `test`, `reset-warehouse`, `benchmark`, `run` (ingest -> build -> test)
- Root: `docker compose config`, `docker compose ps`; Debezium status at `/connectors/<name>/status`; check `pg_replication_slots`, `SHOW wal_level`, `SHOW max_slot_wal_keep_size`.
- dbt (in `dbt_warehouse/`): `dbt deps`, `dbt build` (twice).

## 6. Working rules

- **Verify with real runs.** Do not call a loader, consumer, connector, dbt model or SQL query working from static inspection; run it and read the output.
- **Authentic benchmarks only.** `benchmarks/BENCHMARK_REPORT.md` uses observed numbers (`EXPLAIN (ANALYZE, BUFFERS)`, `pg_total_relation_size`, wall-clock timings, container usage, real LOC/model counts). Never estimate.
- **Windows host, Linux containers.** Write `.sh`, `.sql` and mounted config files with LF endings (`.gitattributes` enforces `eol=lf`); use forward slashes in compose mounts and configs.
- **Safety.** Always set `max_slot_wal_keep_size` on the source replication slot and memory limits on every container. Do not run `docker compose down -v` or drop warehouse schemas without explicit user confirmation once data is loaded.
- **Secrets/artifacts stay untracked**: `.env`, `profiles.yml`, `data/tpch/`, `dbt_warehouse/target/`, `dbt_packages/`, `logs/`. Commit only `.env.example` and `profiles.yml.example`.
