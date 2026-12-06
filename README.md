# warehouse

TPC-H data warehouse built three ways from one CDC landing zone, so the architectures can be compared on the same data:

- **Inmon** — 3NF EDW plus subject-area marts
- **Kimball** — star schema with SCD Type 2 dimensions
- **Data Vault 2.0** — raw vault plus business vault

The whole pipeline (loader, Kafka ingest, SQL DAG runner, tests, benchmarks) is written in Python. A `dbt Core` + AutomateDV mirror in `dbt_warehouse/` builds the same models into isolated `dbt_*` schemas over the same `raw_cdc`, so the Python engine and dbt can be benchmarked against each other.
```text
Source Postgres --Debezium--> Kafka --ingest--> raw_cdc --DAG--> staging -> inmon / kimball / data vault -> bi views
                      (LITE MODE: load-raw-cdc writes raw_cdc directly, no Kafka)
```

## Status

| Area | State |
| :--- | :--- |
| Python ETL, 3 architectures, KPI parity tests | done |
| dbt + AutomateDV mirror (`dbt_warehouse/`) | done; `dbt build` passes 167/167 at dev scale |
| LITE MODE (no Kafka, seeded synthetic CDC, 6 GB Postgres) | done, see [docs/LITE_MODE.md](docs/LITE_MODE.md) |
| Benchmark protocol and harness | done, see [benchmarks/PROTOCOL.md](benchmarks/PROTOCOL.md); verified with a dev-scale run |
| Benchmark at full (SF1) scale | not run yet; `benchmarks/BENCHMARK_REPORT.md` currently holds a dev-scale harness check, not headline numbers |
| CI (ruff lint + pytest) | `.github/workflows/ci.yml` |
| Tech stack review, final comparison report | planned |

The earlier MoonScript-era numbers are invalid and kept only in `benchmarks/HISTORICAL_REPORT.md`.

## Requirements

- Docker with Compose v2
- Full stack: ~4 GB free RAM for Docker. LITE MODE: the warehouse Postgres alone is capped at 6 GB, plus 1 GB (ETL) and 1.5 GB (dbt)
- Python 3.11+ for running tests or the benchmark harness on the host

## Quick start

```bash
cp .env.example .env          # dev defaults, edit if needed
docker compose up -d --build  # source PG, warehouse PG, Kafka, Debezium, ETL container

# run commands inside the ETL container
docker compose exec etl python -m warehouse_etl.cli seed    # load the static TPC-H slice into raw_cdc
docker compose exec etl python -m warehouse_etl.cli build   # run the full SQL DAG
docker compose exec etl python -m warehouse_etl.cli test    # integrity + cross-architecture KPI parity
```

### LITE MODE (no Kafka, Debezium or source Postgres)

For small machines. Starts only the warehouse Postgres, the ETL container and the dbt container, and fills `raw_cdc` with seeded synthetic CDC events:

```bash
docker compose -f docker-compose.lite.yml up -d --build
docker compose -f docker-compose.lite.yml exec etl warehouse-etl load-raw-cdc   # snapshot + mutate, seed 42
docker compose -f docker-compose.lite.yml exec etl warehouse-etl build          # run twice: identical results
docker compose -f docker-compose.lite.yml exec etl warehouse-etl test           # KPI parity
docker compose -f docker-compose.lite.yml exec dbt dbt build
```

Details, limits and knobs: [docs/LITE_MODE.md](docs/LITE_MODE.md). The real Kafka path is unchanged; do not mix both sources in one warehouse database.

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
| `load-raw-cdc` | LITE MODE: write seeded Debezium-shaped CDC events into `raw_cdc` without Kafka (`--phase snapshot\|mutate\|all`, `--seed N`) |
| `ingest` | Consume Kafka CDC micro-batches into `raw_cdc` |
| `run` | `ingest` → `build` → `test` |
| `benchmark` | Run the benchmark protocol (build times, query latency, storage, update/delete handling, complexity, Python vs dbt). Runs on the host; needs `--confirm-reset` because it drops warehouse and `dbt_*` schemas |
| `benchmark-report` | Render `benchmarks/BENCHMARK_REPORT.md` from the latest `benchmarks/results/*.json` |

Unit tests: `docker compose exec etl pytest` (from `/app/etl`). Lint: `ruff check .` from `etl/` (`pip install -e ".[test,lint]"`). CI runs both on push and pull request.

## Benchmarks

The protocol is in [benchmarks/PROTOCOL.md](benchmarks/PROTOCOL.md): fixed seeded input, a KPI-parity gate before any timing, 1 cold + at least 5 warm samples, median and p95, and a reset between samples. Results are relative, not absolute.

```bash
# from etl/, in a venv with pip install -e ".[test]"; the lite stack must be up
$env:PYTHONUNBUFFERED="1"; $env:WAREHOUSE_DB_HOST="localhost"; $env:WAREHOUSE_DB_PORT="15433"
$env:TPCH_DATA_DIR="<repo>/data/tpch"                    # PowerShell; use export on Linux/macOS
warehouse-etl benchmark --confirm-reset --scale dev      # scale: dev | full
warehouse-etl benchmark-report
```

Each run writes `benchmarks/results/<UTC>-<scale>-seed<seed>.json`; the report is generated from that JSON only. Only `full`-scale runs should be quoted as headline numbers.

## Ports (host)

| Service | Port | Env var |
| :--- | :--- | :--- |
| Source Postgres | 15432 | `SOURCE_PG_PORT` |
| Warehouse Postgres | 15433 | `WAREHOUSE_PG_PORT` |
| Kafka | 19092 | `KAFKA_PORT` |
| Debezium Connect | 18083 | `CONNECT_PORT` |

## Layout

```text
etl/            Python ETL package (cli, db, ingest, loader, models, transform, benchmark, tests)
dbt_warehouse/  dbt Core + AutomateDV mirror (isolated dbt_* schemas)
infra/          Postgres init SQL, Debezium connector config
bi/             Power BI views, .pbids connection, guide
docs/           LITE_MODE.md
data/           TPC-H files (gitignored)
benchmarks/     PROTOCOL.md, BENCHMARK_REPORT.md (generated), HISTORICAL_REPORT.md, results/*.json
docker-compose.yml        full stack
docker-compose.lite.yml   LITE MODE stack
```

## Power BI

See [bi/POWERBI_GUIDE.md](bi/POWERBI_GUIDE.md). Connect to `localhost:15433`, database `warehouse`.

## Configuration

All settings live in `.env` (template: `.env.example`). `TPCH_SCALE_MODE=dev` loads only `TPCH_DEV_ORDERS` orders; set `full` for the whole dataset. `RAW_CDC_SEED` (default 42) fixes the LITE MODE input. The Kafka consumer group default is `warehouse-python-sink`; changing the group id replays from the start, which is safe because ingest is idempotent. The passwords in `.env.example` are throwaway dev defaults. Change them for anything non-local.
