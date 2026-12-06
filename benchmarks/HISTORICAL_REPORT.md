> **HISTORICAL — INVALID.** These numbers (dbt 56.3 s vs MoonScript 276.6 s) came from the retired MoonScript engine and a different method. They are kept for the record only. See `BENCHMARK_REPORT.md` (generated) and `PROTOCOL.md`.

# Benchmark Report — Open-Source Multi-Architecture Data Warehouse (TPC-H)

**Generated:** 2026-12-01 (`benchmarks/benchmark_results.json`)  
**Dataset:** `aleaugustoplus/tpch-data` (`TPCH_SCALE_MODE=full` + MoonScript RF1/RF2/SCD2 CDC Workload)  
**Host Environment:** Single-workstation Docker Desktop (`PostgreSQL 16`, `Apache Kafka 3.8.1 KRaft`, `Debezium 2.7.3.Final`, `LuaJIT + MoonScript`, `dbt-core 1.8.9 + dbt-postgres 1.8.2 + AutomateDV 0.11.0`)

---

## 1. Executive Summary

1. **100% KPI Parity Across All 3 Architectures & Both Engines**: After ingesting **1,732,134** live PostgreSQL WAL CDC events (`r=8,959`, `c=1,723,063`, `u=44`, `d=34`, `t=34`) into `raw_cdc.cdc_events`, **Inmon (3NF + Marts)**, **Kimball (Star Schema + SCD2)**, and **Data Vault 2.0 (Hubs/Links/Sats + Business Vault)** produced identical financial and operational KPIs (`0.0000` variance) across both **MoonScript Native ETL** and **`dbt Core` + `AutomateDV`**.
2. **Query Performance Winner — Kimball & Inmon (53–256 ms) vs. Virtual Data Vault (955–5,715 ms)**: Pre-deduplicated physical tables (`fact_lineitem`, `edw_3nf.lineitem`) executed TPC-H `Q1`, `Q3`, `Q5`, `Q6`, and `Q10` **10x–67x faster** than Data Vault 2.0 virtual `DISTINCT ON` presentation views.
3. **Storage Efficiency Winner — Kimball (`436–493 MB`)**: Kimball required the least warehouse disk space (`493 MB` MoonScript / `436 MB` dbt), followed by Inmon (`820 MB` / `743 MB` combined `edw_3nf + marts`), while insert-only Data Vault 2.0 (`1,459 MB` / `909 MB` combined `raw_vault + business_vault`) had the largest footprint due to hash keys, `hashdiff`, and multi-table normalization.
4. **Transformation Engine Winner — `dbt Core` + `AutomateDV` (`56.3s` vs. `276.6s`)**: `dbt build` (4-thread concurrency, `CREATE TABLE AS` in `edw_3nf`, and `BYTEA` MD5 hashes in `AutomateDV`) completed full build + 101 tests **4.9x faster** than MoonScript's single-threaded DAG (`276.6s` full / `163.3s` no-op re-run), while MoonScript required **zero Python/dbt runtime dependencies** and handled the entire Kafka ingestion, `.tbl.gz` loading, CDC workload, and benchmark orchestration in a `512 MiB` container.

---

## 2. Dataset & Cross-Engine KPI Parity

All six materialized stacks (MoonScript `Inmon`, `Kimball`, `Data Vault` and dbt `Inmon`, `Kimball`, `Data Vault`) passed automated parity assertions (`moon src/cli.moon test` 25/25 PASS; `dbt build` 167/167 PASS):

| Metric | Observed Value (All 6 Stacks) | Variance |
| :--- | ---: | ---: |
| `active_order_count` | 300,014 | 0 |
| `active_lineitem_count` | 1,199,982 | 0 |
| `gross_extended_price` | 43,489,120,278.44 | 0.00 |
| `discounted_revenue` | 41,313,199,590.927 | 0.0000 |
| `net_taxed_charge` | 42,966,532,261.909 | 0.0000 |
| `total_supply_cost` | 15,324,335,369.93 | 0.0000 |
| `active_customer_count` | 30,000 | 0 |
| `active_supplier_count` | 2,000 | 0 |

---

## 3. Architecture Comparison: Inmon vs. Kimball vs. Data Vault 2.0

### 3.1 Storage Footprint (`pg_total_relation_size`)

Shared landing zone `raw_cdc.cdc_events` (1,732,134 JSONB events): **2,263 MB** (`2,372,550,656` bytes).

| Layer / Schema | MoonScript Tables / Views | MoonScript Size | dbt Tables / Views | dbt Size |
| :--- | :---: | ---: | :---: | ---: |
| **Staging** (`staging` / `dbt_staging`) | 8T / 0V | 342 MB | 8T / 0V | 305 MB |
| **Inmon Core** (`edw_3nf` / `dbt_edw_3nf`) | 8T / 0V | 322 MB | 8T / 0V | 296 MB |
| **Inmon Marts** (`marts_inmon` / `dbt_marts_inmon`) | 2T / 0V | 498 MB | 2T / 0V | 447 MB |
| **Inmon Total** | **10T / 0V** | **820 MB** | **10T / 0V** | **743 MB** |
| **Kimball** (`marts_kimball` / `dbt_marts_kimball`) | **6T / 0V** | **493 MB** | **9T / 0V** | **436 MB** |
| **Raw Vault** (`raw_vault` / `dbt_raw_vault`) | 20T / 8V | 1,100 MB | 20T / 8V | 734 MB |
| **Business Vault** (`business_vault` / `dbt_business_vault`) | 2T / 9V | 359 MB | 2T / 9V | 175 MB |
| **Data Vault 2.0 Total** | **22T / 17V** | **1,459 MB** | **22T / 17V** | **909 MB** |

> **Why MoonScript `raw_vault` uses 366 MB more than `dbt_raw_vault`:** MoonScript `dv_macros` stores uppercase hex `TEXT` hash keys/hashdiffs (32+ bytes) with B-tree primary keys on every hub, link, and satellite, whereas `AutomateDV 0.11.0` stores binary `BYTEA` MD5 hashes (16 bytes) and only creates indexes where `post_hook`s were added.

### 3.2 TPC-H Analytical Query Latency (`EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)`)

Each query ran 1 warm-up + 3 measured executions; table reports **median execution time (ms)** and **median shared buffer hits / reads** (`8 KiB` blocks).

#### Track A — MoonScript Native Schemas
| Query | Description | Rows | Inmon (`edw_3nf`) | Kimball (`marts_kimball`) | Data Vault 2.0 (`business_vault`) |
| :--- | :--- | ---: | ---: | ---: | ---: |
| **Q1** | Pricing Summary Report | 4 | **249.09 ms** (208 hit / 20,839 read) | **192.43 ms** (208 hit / 42,688 read) | **2,461.66 ms** (3,638,721 hit / 32,241 read) |
| **Q3** | Shipping Priority | 10 | **90.39 ms** (126,550 hit / 1,879 read) | **80.34 ms** (1,371 hit / 42,688 read) | **2,037.47 ms** (4,628,279 hit / 32,241 read) |
| **Q5** | Local Supplier Volume | 5 | **59.11 ms** (156,362 hit / 0 read) | **84.69 ms** (1,685 hit / 42,688 read) | **5,715.13 ms** (5,022,810 hit / 65,152 read) |
| **Q6** | Forecasting Revenue Change | 1 | **64.15 ms** (192 hit / 20,839 read) | **92.76 ms** (192 hit / 42,688 read) | **1,335.01 ms** (1,282,041 hit / 0 read) |
| **Q10** | Returned Item Reporting | 20 | **80.56 ms** (53,844 hit / 0 read) | **98.90 ms** (1,469 hit / 42,688 read) | **2,364.41 ms** (2,410,225 hit / 40,022 read) |

#### Track B — `dbt Core` + `AutomateDV` Schemas
| Query | Description | Rows | dbt Inmon (`dbt_edw_3nf`) | dbt Kimball (`dbt_marts_kimball`) | dbt Data Vault (`dbt_business_vault`) |
| :--- | :--- | ---: | ---: | ---: | ---: |
| **Q1** | Pricing Summary Report | 4 | **256.42 ms** (208 hit / 20,864 read) | **198.62 ms** (208 hit / 42,688 read) | **2,081.06 ms** (3,621,598 hit / 20,544 read) |
| **Q3** | Shipping Priority | 10 | **77.68 ms** (128,664 hit / 0 read) | **78.39 ms** (1,250 hit / 42,688 read) | **1,775.98 ms** (4,587,532 hit / 20,544 read) |
| **Q5** | Local Supplier Volume | 5 | **95.50 ms** (112,148 hit / 4,679 read) | **85.67 ms** (1,580 hit / 42,688 read) | **3,054.08 ms** (4,558,572 hit / 20,640 read) |
| **Q6** | Forecasting Revenue Change | 1 | **53.07 ms** (20,046 hit / 0 read) | **79.42 ms** (192 hit / 42,688 read) | **954.74 ms** (1,276,353 hit / 0 read) |
| **Q10** | Returned Item Reporting | 20 | **100.05 ms** (25,243 hit / 3,756 read) | **100.38 ms** (1,388 hit / 42,688 read) | **1,682.35 ms** (2,442,962 hit / 0 read) |

> **Architectural Takeaway:** Data Vault 2.0's virtual presentation views (`vw_lineitem`, `vw_orders`, `vw_sales_analytics`) touch **1.28M–5.02M shared buffer blocks** per query because each view runs `DISTINCT ON (hk_*) ... ORDER BY hk_*, load_datetime DESC` dynamically over insert-only Satellites. Materialized Business Vault tables (such as `bridge_order_lineitem`) or downstream Kimball marts eliminate that runtime penalty.

---

## 4. Engine Comparison: MoonScript Native ETL vs. `dbt Core` + `AutomateDV`

| Metric | MoonScript Native ETL (`LuaJIT + pgmoon`) | `dbt Core` + `AutomateDV` (`dbt_*`) |
| :--- | :--- | :--- |
| **Full Build Wall-Clock Time** | **276.63s** (`276,628.6 ms`, 48 DAG nodes) | **56.33s** (`167` tasks incl. 101 tests, `threads=4`) |
| **Incremental / No-Op Re-Run Time** | **163.27s** (`163,265.8 ms`, `changed=0`, 0 inserts) | **56.56s** (`167` tasks, `sat_lineitem` `INSERT 0 0` in 28.56s) |
| **Data Quality & Parity Test Time** | `19.56s` (`25/25` assertions, separate CLI call) | Included inside `56.33s` / `56.56s` `dbt build` |
| **Idempotency Verified (2x Consecutive)** | Yes (`changed=0`, 0 SCD2/Hub/Link/Sat inserts) | Yes (`INSERT 0 0`, identical table counts) |
| **Cross-Engine KPI Parity** | 100% (`0.0000` variance) | 100% (`assert_moonscript_vs_dbt_kpi_parity` PASS) |
| **Source Code Footprint (Transform + Models + Tests)** | **8 `.moon` files** / **1,975** total lines (**1,866** non-empty) | **75 `.sql`/`.yml` files** / **1,598** total lines (**1,558** non-empty) |
| **Full ETL Repo Footprint (`etl/src/**/*.moon`)** | **17 `.moon` files** / **3,328** total lines (**3,108** non-empty) | N/A (MoonScript handles load, mutate, ingest, benchmark) |
| **Container Memory Limit** | **512 MiB** | **1,536 MiB** |

### Why `dbt Core` Ran 4.9x Faster on Build & Key Engineering Tradeoffs
- **Concurrency & `CTAS` vs. `UPSERT`**: MoonScript executes its DAG sequentially on 1 database connection and updates `edw_3nf` via `INSERT ... ON CONFLICT DO UPDATE` (`98.3s` on Pass 1, `31.1s` on Pass 2). `dbt Core` executes with `threads=4` and rebuilds `dbt_edw_3nf` via `CREATE TABLE AS` (`4.0s` for `lineitem`).
- **Operational Tuning Discovered**:
  1. `dbt_edw_3nf` tables needed explicit `ANALYZE {{ this }}` post-hooks so Postgres wouldn't misplan `mart_finance_supply_chain`.
  2. `postgres-warehouse` needed `shm_size: 512m` in `docker-compose.yml` because Docker's default 64 MB `/dev/shm` caused parallel Postgres workers under `threads=4` to fail with `could not resize shared memory segment ... No space left on device`.
  3. `AutomateDV` raw vault tables have no default indexes, so adding `post_hook` indexes on `hub_orders`, `link_lineitem`, `sat_orders`, and `sat_lineitem` was required for `bridge_order_lineitem` to finish in `5.95s` instead of stalling.

---

## 5. Pipeline Resource & Ingestion Footprint

- **MoonScript CDC Ingestion (`moon src/cli.moon ingest`)**: Consumed **1,732,123** Kafka messages across **867** micro-batches (`KAFKA_BATCH_SIZE=2000`), inserting **1,723,072** new rows and skipping **9,051** already-committed offsets via `ON CONFLICT DO NOTHING`.
- **Source Postgres WAL Lag**: `85 MB` on `debezium_tpch_slot` (`max_slot_wal_keep_size = 1024MB`).
- **Live Container Resource Snapshot (`docker stats --no-stream`)**:
  - `warehouse-postgres-source`: `328.1 MiB / 768 MiB` (`42.73%`), `2.50% CPU`
  - `warehouse-postgres-dw`: `958.6 MiB / 1.5 GiB` (`62.41%`), `304.22% CPU` (during benchmark queries)
  - `warehouse-kafka`: `530.5 MiB / 1 GiB` (`51.81%`), `1.12% CPU`
  - `warehouse-debezium-connect`: `688.2 MiB / 1.25 GiB` (`53.77%`), `0.65% CPU`
