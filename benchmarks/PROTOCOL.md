# Benchmark protocol

Rules every published benchmark number must follow. Numbers come from observed runs only; nothing is estimated.
The harness (`warehouse-etl benchmark`, Task 4) records the metadata below next to every result.

Scope:
- (a) Inmon vs Kimball vs Data Vault 2.0 on TPC-H Q1/Q3/Q5/Q6/Q10, build time, storage, update/delete handling, complexity.
- (b) Python ETL vs dbt Core + AutomateDV.

Results are **relative, not absolute**: LITE MODE uses synthetic Kafka offsets and one laptop.

## 1. Hardware and host

| Item | Value |
|---|---|
| Machine | HP OMEN Gaming Laptop 16-ap0xxx |
| CPU | AMD Ryzen 9 8940HX, 16 cores / 32 threads |
| RAM | 31.1 GB |
| Disk | Samsung MZVL81T0HFLB-00BH1 NVMe SSD, 954 GB |
| GPU | NVIDIA RTX 5070 Laptop + AMD Radeon 610M (listed only; unused, no engine here runs on GPU) |
| OS | Windows 11 Pro 10.0.26300 |
| Docker | Docker Desktop, engine 29.1.2, WSL2 backend |
| WSL2 (`.wslconfig`) | memory=20GB, processors=16, swap=8GB (Docker sees 16 CPUs, 19.07 GB) |

Host conditions for a timed session:
- Laptop **plugged in**, Windows power mode set to the highest performance setting. It was on "Balanced" when this protocol was written; record the active plan (`powercfg /getactivescheme`) in the result.
- No other heavy apps (browsers with many tabs, IDE indexing, video, other VMs). Stop every unrelated container (`docker ps` must list only the `warehouse-lite-*` containers).
- Do not use the machine during a run. Re-run the whole series if a run was disturbed.
- Record the Docker/WSL2 settings above in the result; re-read them from `docker info` at run time, do not copy from this file.

## 2. Container limits (from `docker-compose.lite.yml`)

| Container | Memory | CPUs | Notes |
|---|---|---|---|
| warehouse-lite-postgres-dw | 6g | 4 | shm 1g, shared_buffers 1536MB, work_mem 64MB, maintenance_work_mem 256MB, effective_cache_size 4GB, max_parallel_workers_per_gather 2 |
| warehouse-lite-python-etl | 1g | 2 | Python engine |
| warehouse-lite-dbt | 1536m | 2 | dbt-core 1.8.9, dbt-postgres 1.8.2, AutomateDV 0.11.0, dbt_utils 1.3.0 |

Engines run **one at a time**, never concurrently, against the same Postgres. The harness reads the effective limits with `docker inspect` and stores them.

## 3. Input

- `TPCH_SCALE_MODE=dev` (500 orders, `TPCH_DEV_ORDERS=500`): development and CI. Never quote as a benchmark headline.
- `TPCH_SCALE_MODE=full` (TPC-H SF1 files in `data/tpch/`): headline numbers. Every result states its scale mode.
- Input is fixed by the seeded loader: `warehouse-etl load-raw-cdc --phase snapshot` (deterministic from the files) and `--phase mutate --seed 42` (default seed). Same files + same seed = identical `raw_cdc` rows.
- The result stores: scale mode, seed, `count(*)` of `raw_cdc.cdc_events`, and an order-independent checksum (`sum(hashtextextended(topic|offset|op|ts_ms|payload, 0))`) over its rows. Two results are comparable only if these match.
- The real Kafka path is not used for benchmarks.

## 4. Run structure

Terms:
- **Reset**: `warehouse-etl reset-warehouse` plus dropping the `dbt_*` schemas. Both destroy data; the operator confirms the first reset of a session.
- **Cold sample**: Postgres container restarted (empty `shared_buffers`), then Reset, then the measured step. The OS/WSL2 page cache is not dropped, so "cold" means cold Postgres buffer cache only.
- **Warm sample**: same measured step, Postgres not restarted.

| Measurement | Samples | Procedure per sample |
|---|---|---|
| Full-load, incremental and idempotent-rebuild build time (per architecture, per engine) | 1 cold + at least 5 warm | Reset, `load-raw-cdc --phase snapshot`, timed full build, `load-raw-cdc --phase mutate`, timed incremental build, timed rebuild on unchanged input |
| Query latency Q1/Q3/Q5/Q6/Q10 (per architecture) | 1 cold + at least 5 warm (10 recommended) | On the warehouse left by the engine's last build sample; cold = first execution after a Postgres restart; `EXPLAIN (ANALYZE, BUFFERS)` execution time |
| Storage, row counts, update/delete state, LOC, model counts | 1 (deterministic) | After the engine's last sample (row counts of the update/delete metrics are read before and after the mutate step) |

Notes:
- Each sample needs its own Reset because the mutate step applies once: a second mutate with a different seed reuses the same synthetic offsets and would be skipped by `ON CONFLICT DO NOTHING`.
- Between engines (Python then dbt) repeat the same Reset + snapshot, so both start from the identical `raw_cdc`.
- Per-architecture build time is read from per-node DAG timings; the total DAG time is reported separately.
- The Python timed step is the SQL DAG (`dag.run_dag`); the dbt timed step is `dbt build --exclude resource_type:test` (models and snapshots, no tests). dbt per-model times come from `run_results.json`, grouped by model path. Tests run once, as a gate.

## 5. Gates before any timing

All must pass; otherwise the result is invalid and is not written to the report:
1. `warehouse-etl test`: all assertions pass, KPI parity across Inmon, Kimball and Data Vault (active order/lineitem counts, gross price, discounted revenue, net taxed charge, supply cost, active customer/supplier counts).
2. `dbt build`: all models and tests pass, including the cross-architecture parity test; its KPIs equal the Python ones.
3. Idempotency: `build` (and `dbt build`) twice on unchanged input gives identical row counts for every table and identical metrics.
4. Input fingerprint (section 3) recorded.

## 6. Statistics and reporting

- Report per metric: n, **median**, **p95** (nearest-rank), min, max, and all raw samples in the JSON. Cold sample is reported separately and never mixed into the warm statistics.
- With n = 5 the p95 equals the maximum; say so, and use more samples where cheap (queries).
- No outlier removal. A sample is dropped only if the run was disturbed (section 1), and then the whole series is redone.
- Wall-clock via `time.perf_counter` around the measured step; query time from `EXPLAIN (ANALYZE, BUFFERS)`; sizes from `pg_total_relation_size` / `pg_indexes_size`; container usage from `docker stats --no-stream` sampled during the run.
- `EXPLAIN (ANALYZE, BUFFERS)` plans are stored for the slowest queries.
- Result file: `benchmarks/results/<UTC timestamp>-<scale>-seed<seed>.json` with git SHA, tool versions, host/Docker metadata, limits, input fingerprint, gate results, samples and statistics. `BENCHMARK_REPORT.md` is generated from these files only.

## 7. Known limits

- TPC-H is read-heavy, star-shaped and single-source; it favors Kimball and says little about Data Vault's strengths (see the "add a new source" test in the report).
- Synthetic offsets and a single mutation batch; one machine, one Postgres version (16), one Docker backend.
- The OS page cache is not controlled; sibling process noise on a laptop is only reduced by the rules in section 1.
