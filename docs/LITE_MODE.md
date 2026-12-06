# LITE MODE

Runs the whole warehouse pipeline on one small Postgres, without Kafka, Kafka Connect, Debezium or the source Postgres.
`raw_cdc.cdc_events` is filled by `warehouse-etl load-raw-cdc` instead of the Kafka consumer.

The real CDC path (`ingest`, Debezium, `docker-compose.yml`) is unchanged. Test it separately at small scale.
Do not mix both sources in one warehouse database: LITE MODE uses synthetic Kafka offsets that would collide with real ones.

## Containers (`docker-compose.lite.yml`, compose project `warehouse-lite`)

| Service | Memory | CPUs | Notes |
|---|---|---|---|
| postgres-warehouse | 6g | 4 | shm 1g, shared_buffers 1536MB, work_mem 64MB, effective_cache_size 4GB, max_parallel_workers_per_gather 2 |
| etl | 1g | 2 | |
| dbt | 1536m | 2 | |

Data lives in the separate volume `warehouse-lite_pg_warehouse_lite_data`. Host port 15433 is shared with the full stack, so do not run both at once.

## Commands

```bash
docker compose -f docker-compose.lite.yml up -d --build

# fill raw_cdc (seeded, deterministic, idempotent)
docker compose -f docker-compose.lite.yml exec etl warehouse-etl load-raw-cdc              # snapshot + mutate
docker compose -f docker-compose.lite.yml exec etl warehouse-etl load-raw-cdc --phase snapshot
docker compose -f docker-compose.lite.yml exec etl warehouse-etl load-raw-cdc --phase mutate --seed 7

# Python engine
docker compose -f docker-compose.lite.yml exec etl warehouse-etl build    # run twice: identical metrics
docker compose -f docker-compose.lite.yml exec etl warehouse-etl test     # KPI parity

# dbt engine
docker compose -f docker-compose.lite.yml exec dbt dbt build              # run twice

docker compose -f docker-compose.lite.yml exec etl pytest                 # includes a Postgres idempotency test
docker compose -f docker-compose.lite.yml down                            # keeps data; never add -v without deciding to wipe
```

Env knobs: `TPCH_SCALE_MODE` (`dev` default, `full`), `TPCH_DEV_ORDERS` (500), `RAW_CDC_SEED` (42). Needs `data/tpch/*.tbl.gz` (downloaded by `load-tpch`, or placed manually).

## What `load-raw-cdc` writes

- **snapshot**: one `op='r'` event per TPC-H row (same dev/full filter as `load-tpch`), topic `tpch.public.<table>`, partition 0, offset = row position in file order, fixed `ts_ms`. Payload is a Debezium envelope with dates as epoch days and decimals as strings.
- **mutate**: RF1 (10 new orders x 3 lineitems, `c`), updates on 5 customers, 3 suppliers, 5 parts, 5 orders (`u` with before and after), RF2 (3 orders and their lineitems, `d` plus `t` tombstone). Victims are chosen by `random.Random(seed)`; offsets continue after the snapshot.
- Writes in chunks of 2000, one transaction each, `ON CONFLICT (kafka_topic, kafka_partition, kafka_offset) DO NOTHING`. A second run inserts 0 rows.

Limitations: offsets are synthetic, so timings are relative, not absolute. The mutation batch runs once per seed; the same seed yields the same events.
