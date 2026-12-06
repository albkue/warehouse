# warehouse

TPC-H data warehouse built three ways from one CDC landing zone, so the architectures can be compared on the same data:

- **Inmon** — 3NF EDW plus subject-area marts
- **Kimball** — star schema with SCD Type 2 dimensions
- **Data Vault 2.0** — raw vault plus business vault

The whole pipeline (loader, Kafka ingest, SQL DAG runner, tests, benchmarks) is written in Python. A `dbt Core` + AutomateDV track is planned for benchmarking (Phase 4).
```text
Source Postgres --Debezium--> Kafka --ingest--> raw_cdc --DAG--> staging -> inmon / kimball / data vault -> bi views
```

## Requirements

- Docker with Compose v2
- ~2 GB free RAM (the ETL container is capped at 512 MB)

## Quick start

```bash
cp .env.example .env          # dev defaults, edit if needed
docker compose up -d --build  # source PG, warehouse PG, Kafka, Debezium, ETL container

# run commands inside the ETL container
docker compose exec etl python -m warehouse_etl.cli seed    # load the static TPC-H slice into raw_cdc
docker compose exec etl python -m warehouse_etl.cli build   # run the full SQL DAG
docker compose exec etl python -m warehouse_etl.cli test    # integrity + cross-architecture KPI parity
```

TPC-H data is **not committed**. `data/tpch/*.tbl.gz` is gitignored and `load-tpch` fetches it from `TPCH_BASE_URL` (see `.env`) into `data/tpch/`.

## CLI commands

Run as `docker compose exec etl python -m warehouse_etl.cli <command>`.

| Command | What it does |
| :--- | :--- |
| `seed` | Load the static TPC-H slice into `raw_cdc` |
| `build` (`transform`) | Run the DAG: staging → inmon → kimball → data vault, then recreate BI views |
| `test` | Schema integrity and KPI parity across architectures |
| `reset-warehouse` | Drop and recreate all warehouse schemas |
| `load-tpch` | Load TPC-H into the source Postgres |
| `mutate` | Emit RF1/RF2/SCD2 changes on the source (generates CDC) |
| `ingest` | Consume Kafka CDC micro-batches into `raw_cdc` |
| `run` | `ingest` → `build` → `test` |
| `benchmark` | `EXPLAIN (ANALYZE, BUFFERS)` and footprint metrics (Phase 4, in progress) |

Unit tests: `docker compose exec etl pytest` (from `/app/etl`).

## Ports (host)

| Service | Port | Env var |
| :--- | :--- | :--- |
| Source Postgres | 15432 | `SOURCE_PG_PORT` |
| Warehouse Postgres | 15433 | `WAREHOUSE_PG_PORT` |
| Kafka | 19092 | `KAFKA_PORT` |
| Debezium Connect | 18083 | `CONNECT_PORT` |

## Layout

```text
etl/       Python ETL package (cli, db, ingest, loader, models, transform, tests)
infra/     Postgres init SQL, Debezium connector config
bi/        Power BI views, .pbids connection, guide
data/      TPC-H files (gitignored)
benchmarks/ benchmark output
```

## Power BI

See [bi/POWERBI_GUIDE.md](bi/POWERBI_GUIDE.md). Connect to `localhost:15433`, database `warehouse`.

## Configuration

All settings live in `.env` (template: `.env.example`). `TPCH_SCALE_MODE=dev` loads only `TPCH_DEV_ORDERS` orders; set `full` for the whole dataset. The passwords in `.env.example` are throwaway dev defaults. Change them for anything non-local.
