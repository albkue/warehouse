# Benchmark report

Generated from a results JSON (2026-12-06T04:01:14Z) by `warehouse-etl benchmark-report`. Protocol: `PROTOCOL.md`. Results are relative, not absolute: synthetic offsets, one laptop.

## Run metadata

| field | value |
|---|---|
| scale mode | dev |
| seed | 42 |
| warm samples (builds / queries) | 5 / 10 |
| git SHA | 78d2ee3cb074 (dirty tree) |
| host | Windows-11-10.0.26300-SP0 |
| power plan | Power Scheme GUID: 381b4222-f694-41f0-9685-ff5bb260df2e  (Balanced) |
| Docker | 29.1.2, 16 CPUs, 19.5 GiB |
| container limits | warehouse-lite-postgres-dw: 6.0 GiB, 4 CPU; warehouse-lite-python-etl: 1.0 GiB, 2 CPU; warehouse-lite-dbt: 1.5 GiB, 2 CPU |
| other containers running | none |
| PostgreSQL | PostgreSQL 16.15 on x86_64-pc-linux-musl, compiled by gcc (Alpine 15.2.0) 15.2.0, 64-bit |
| input fingerprint | 9,047 raw_cdc rows, checksum 607253940060979068363 |

## Gates (passed before timing)

| engine | idempotent build | result |
|---|---|---|
| python | True | 25/25 |
| dbt | True | dbt test passed |

## Build time

### Full load

Times in ms. Warm n=5 (p95 of n=5 equals the max).

| engine | architecture | cold | warm median | warm p95 |
|---|---|---|---|---|
| python | staging | 208.4 | 159.9 | 221.8 |
| python | inmon | 522.7 | 518.0 | 750.7 |
| python | kimball | 214.3 | 260.5 | 320.6 |
| python | data_vault | 1,115.3 | 1,070.8 | 1,163.3 |
| python | **total** | 2,060.8 | 1,973.2 | 2,354.2 |
| dbt | staging | 1,696.7 | 1,484.4 | 1,737.3 |
| dbt | inmon | 2,522.6 | 1,825.0 | 2,094.2 |
| dbt | kimball | 1,613.6 | 1,459.8 | 1,672.0 |
| dbt | data_vault | 6,326.9 | 5,802.8 | 6,319.9 |
| dbt | **total** | 12,159.8 | 10,503.5 | 11,637.9 |

### Incremental (after mutate)

Times in ms. Warm n=5 (p95 of n=5 equals the max).

| engine | architecture | cold | warm median | warm p95 |
|---|---|---|---|---|
| python | staging | 183.5 | 194.2 | 294.0 |
| python | inmon | 249.7 | 261.9 | 325.2 |
| python | kimball | 222.8 | 165.3 | 196.0 |
| python | data_vault | 531.4 | 487.5 | 664.0 |
| python | **total** | 1,187.4 | 1,095.9 | 1,384.9 |
| dbt | staging | 1,607.9 | 1,721.0 | 1,782.0 |
| dbt | inmon | 1,971.2 | 2,063.1 | 2,157.5 |
| dbt | kimball | 2,221.1 | 2,334.9 | 2,492.9 |
| dbt | data_vault | 7,823.6 | 8,368.5 | 8,665.7 |
| dbt | **total** | 13,623.8 | 14,477.3 | 14,868.2 |

### Idempotent rebuild (unchanged input)

Times in ms. Warm n=5 (p95 of n=5 equals the max).

| engine | architecture | cold | warm median | warm p95 |
|---|---|---|---|---|
| python | staging | 208.6 | 200.6 | 211.2 |
| python | inmon | 291.7 | 259.6 | 294.4 |
| python | kimball | 178.3 | 194.9 | 204.1 |
| python | data_vault | 510.8 | 465.1 | 543.6 |
| python | **total** | 1,189.4 | 1,143.9 | 1,184.3 |
| dbt | staging | 1,784.0 | 1,915.8 | 2,226.0 |
| dbt | inmon | 2,015.4 | 2,151.3 | 2,394.8 |
| dbt | kimball | 2,417.7 | 2,277.7 | 2,621.5 |
| dbt | data_vault | 7,935.7 | 8,000.4 | 8,305.9 |
| dbt | **total** | 14,152.8 | 14,521.4 | 14,837.0 |

## Python ETL vs dbt (warm median of total DAG time, ms)

| step | python | dbt | dbt / python |
|---|---|---|---|
| full load | 1,973.2 | 10,503.5 | 5.32x |
| incremental | 1,095.9 | 14,477.3 | 13.21x |
| idempotent rebuild | 1,143.9 | 14,521.4 | 12.69x |

## Query latency (ms, EXPLAIN ANALYZE execution time)

### python

Cell = cold / warm median / warm p95 (warm n=10).

| query | inmon | kimball | data_vault | row counts match |
|---|---|---|---|---|
| Q1 Pricing Summary Report | 1.3 / 1.3 / 1.6 | 1.7 / 1.1 / 1.5 | 5.2 / 5.0 / 6.3 | yes |
| Q3 Shipping Priority | 0.5 / 0.4 / 0.7 | 0.6 / 0.6 / 0.8 | 5.2 / 5.2 / 6.8 | yes |
| Q5 Local Supplier Volume | 1.0 / 1.0 / 1.3 | 12.4 / 12.7 / 17.5 | 2,114.4 / 2,275.5 / 2,909.4 | yes |
| Q6 Forecasting Revenue Change | 0.2 / 0.2 / 0.4 | 0.6 / 0.6 / 0.9 | 2.2 / 2.5 / 4.6 | yes |
| Q10 Returned Item Reporting | 0.5 / 0.5 / 0.6 | 0.5 / 0.7 / 1.1 | 25.9 / 28.0 / 44.0 | yes |

### dbt

Cell = cold / warm median / warm p95 (warm n=10).

| query | inmon | kimball | data_vault | row counts match |
|---|---|---|---|---|
| Q1 Pricing Summary Report | 1.5 / 1.1 / 1.5 | 1.5 / 0.9 / 1.3 | 3.3 / 3.1 / 3.4 | yes |
| Q3 Shipping Priority | 0.5 / 0.3 / 0.4 | 1.7 / 0.4 / 0.5 | 23.9 / 23.4 / 40.1 | yes |
| Q5 Local Supplier Volume | 1.0 / 0.7 / 0.9 | 12.4 / 12.9 / 14.3 | 138.0 / 113.9 / 120.1 | yes |
| Q6 Forecasting Revenue Change | 0.1 / 0.2 / 0.2 | 0.5 / 0.6 / 0.7 | 1.4 / 1.5 / 1.8 | yes |
| Q10 Returned Item Reporting | 0.6 / 0.6 / 0.7 | 0.5 / 0.6 / 0.9 | 3.7 / 3.8 / 4.4 | yes |


## Storage (MB, from pg_table_size / pg_indexes_size; rows are exact counts)

### python

| architecture | tables | views | rows | table MB | index MB | total MB |
|---|---|---|---|---|---|---|
| staging | 8 | 0 | 8,999 | 2.3 | 0.3 | 2.7 |
| inmon | 10 | 0 | 13,027 | 2.6 | 0.5 | 3.1 |
| kimball | 6 | 0 | 9,536 | 2.7 | 1.2 | 3.9 |
| data_vault | 22 | 17 | 23,562 | 5.0 | 1.9 | 6.9 |

raw_cdc.cdc_events total: 8.3 MB

### dbt

| architecture | tables | views | rows | table MB | index MB | total MB |
|---|---|---|---|---|---|---|
| staging | 8 | 0 | 8,999 | 2.3 | 0.0 | 2.3 |
| inmon | 10 | 0 | 13,027 | 3.3 | 0.2 | 3.6 |
| kimball | 9 | 0 | 13,994 | 3.9 | 1.1 | 5.0 |
| data_vault | 22 | 17 | 23,562 | 4.3 | 0.7 | 5.0 |

raw_cdc.cdc_events total: 8.4 MB


## Update and delete handling (row counts before and after the mutate batch)

### python

| architecture | metric | before | after | delta |
|---|---|---|---|---|
| inmon | orders_rows | 500 | 510 | +10 |
| inmon | orders_soft_deleted | 0 | 3 | +3 |
| inmon | lineitem_soft_deleted | 0 | 12 | +12 |
| inmon | customer_rows | 491 | 491 | +0 |
| kimball | dim_customer_rows | 491 | 496 | +5 |
| kimball | dim_customer_current | 491 | 491 | +0 |
| kimball | dim_supplier_rows | 2,000 | 2,003 | +3 |
| kimball | dim_part_rows | 1,954 | 1,959 | +5 |
| kimball | fact_lineitem_rows | 1,996 | 2,014 | +18 |
| data_vault | sat_customer_rows | 491 | 496 | +5 |
| data_vault | sat_supplier_rows | 2,000 | 2,003 | +3 |
| data_vault | sat_part_rows | 1,954 | 1,959 | +5 |
| data_vault | sat_orders_rows | 500 | 518 | +18 |
| data_vault | sat_orders_deleted_rows | 0 | 3 | +3 |
| data_vault | sat_lineitem_deleted_rows | 0 | 12 | +12 |

### dbt

| architecture | metric | before | after | delta |
|---|---|---|---|---|
| inmon | orders_rows | 500 | 510 | +10 |
| inmon | orders_soft_deleted | 0 | 3 | +3 |
| inmon | lineitem_soft_deleted | 0 | 12 | +12 |
| inmon | customer_rows | 491 | 491 | +0 |
| kimball | dim_customer_rows | 491 | 496 | +5 |
| kimball | dim_customer_current | 491 | 491 | +0 |
| kimball | dim_supplier_rows | 2,000 | 2,003 | +3 |
| kimball | dim_part_rows | 1,954 | 1,959 | +5 |
| kimball | fact_lineitem_rows | 1,996 | 2,014 | +18 |
| data_vault | sat_customer_rows | 491 | 496 | +5 |
| data_vault | sat_supplier_rows | 2,000 | 2,003 | +3 |
| data_vault | sat_part_rows | 1,954 | 1,959 | +5 |
| data_vault | sat_orders_rows | 500 | 518 | +18 |
| data_vault | sat_orders_deleted_rows | 0 | 3 | +3 |
| data_vault | sat_lineitem_deleted_rows | 0 | 12 | +12 |


## Complexity (non-blank lines; models counted from the real DAG / dbt manifest)

| architecture | python DAG nodes | python LOC | dbt models+snapshots | dbt SQL LOC | dbt YAML LOC |
|---|---|---|---|---|---|
| staging | 8 | 223 | 8 | 99 | 66 |
| inmon | 3 | 352 | 10 | 184 | 82 |
| kimball | 6 | 289 | 9 | 265 | 63 |
| data_vault | 31 | 530 | 39 | 579 | 52 |
| shared_engine | - | 181 | - | 168 | 0 |

## EXPLAIN (ANALYZE, BUFFERS) of the slowest queries

### python Q5 on data_vault (warm median 2,275.5 ms)

```
Sort  (cost=978.20..978.20 rows=1 width=100) (actual time=2448.717..2448.766 rows=3 loops=1)
  Sort Key: (sum(((s_3.l_extendedprice * ('1'::numeric - s_3.l_discount)))::numeric(18,4))) DESC
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=155661
  ->  GroupAggregate  (cost=978.16..978.19 rows=1 width=100) (actual time=2448.689..2448.739 rows=3 loops=1)
        Group Key: s_5.n_name
        Buffers: shared hit=155661
        ->  Sort  (cost=978.16..978.16 rows=1 width=104) (actual time=2448.626..2448.675 rows=4 loops=1)
              Sort Key: s_5.n_name
              Sort Method: quicksort  Memory: 25kB
              Buffers: shared hit=155661
              ->  Nested Loop  (cost=625.29..978.15 rows=1 width=104) (actual time=726.940..2448.643 rows=4 loops=1)
                    Join Filter: ((s_9.s_nationkey = h_1.n_nationkey) AND ((s_5.n_name)::text = (s_1.n_name)::text))
                    Rows Removed by Join Filter: 1411
                    Buffers: shared hit=155661
                    ->  Nested Loop  (cost=37.18..69.40 rows=1 width=72) (actual time=0.163..0.194 rows=5 loops=1)
                          Join Filter: (s_1.n_regionkey = h.r_regionkey)
                          Rows Removed by Join Filter: 20
                          Buffers: shared hit=5
                          ->  Nested Loop  (cost=17.07..27.73 rows=1 width=434) (actual time=0.062..0.069 rows=1 loops=1)
                                Buffers: shared hit=3
                                ->  Subquery Scan on s  (cost=16.92..19.55 rows=1 width=32) (actual time=0.037..0.043 rows=1 loops=1)
                                      Filter: ((NOT s.is_deleted) AND ((s.r_name)::text = 'ASIA'::text))
                                      Rows Removed by Filter: 4
                                      Buffers: shared hit=1
                                      ->  Unique  (cost=16.92..17.67 rows=150 width=495) (actual time=0.035..0.039 rows=5 loops=1)
                                            Buffers: shared hit=1
                                            ->  Sort  (cost=16.92..17.30 rows=150 width=495) (actual time=0.034..0.036 rows=5 loops=1)
                                                  Sort Key: sat_region.hk_region, sat_region.load_datetime DESC
                                                  Sort Method: quicksort  Memory: 25kB
                                                  Buffers: shared hit=1
                                                  ->  Seq Scan on sat_region  (cost=0.00..11.50 rows=150 width=495) (actual time=0.012..0.013 rows=5 loops=1)
                                                        Buffers: shared hit=1
                                ->  Index Scan using hub_region_pkey on hub_region h  (cost=0.15..8.17 rows=1 width=36) (actual time=0.023..0.023 rows=1 loops=1)
                                      Index Cond: (hk_region = s.hk_region)
                                      Buffers: shared hit=2
                          ->  Hash Join  (cost=20.11..39.97 rows=75 width=438) (actual time=0.089..0.109 rows=25 loops=1)
                                Hash Cond: (h_1.hk_nation = s_1.hk_nation)
                                Buffers: shared hit=2
                                ->  Seq Scan on hub_nation h_1  (cost=0.00..17.80 rows=780 width=36) (actual time=0.003..0.005 rows=25 loops=1)
                                      Buffers: shared hit=1
                                ->  Hash  (cost=19.17..19.17 rows=75 width=104) (actual time=0.050..0.051 rows=25 loops=1)
                                      Buckets: 1024  Batches: 1  Memory Usage: 10kB
                                      Buffers: shared hit=1
                                      ->  Subquery Scan on s_1  (cost=16.92..19.17 rows=75 width=104) (actual time=0.032..0.038 rows=25 loops=1)
                                            Filter: (NOT s_1.is_deleted)
                                            Buffers: shared hit=1
                                            ->  Unique  (cost=16.92..17.67 rows=150 width=499) (actual time=0.031..0.035 rows=25 loops=1)
                                                  Buffers: shared hit=1
                                                  ->  Sort  (cost=16.92..17.30 rows=150 width=499) (actual time=0.031..0.032 rows=25 loops=1)
                                                        Sort Key: sat_nation.hk_nation, sat_nation.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 27kB
                                                        Buffers: shared hit=1
                                                        ->  Seq Scan on sat_nation  (cost=0.00..11.50 rows=150 width=499) (actual time=0.004..0.006 rows=25 loops=1)
                                                              Buffers: shared hit=1
                    ->  Nested Loop  (cost=588.11..908.73 rows=1 width=108) (actual time=2.682..489.645 rows=283 loops=5)
                          Join Filter: (s_7.ps_suppkey = h_7.s_suppkey)
                          Rows Removed by Join Filter: 565717
                          Buffers: shared hit=155656
                          ->  Nested Loop  (cost=466.11..738.82 rows=1 width=112) (actual time=2.189..356.494 rows=283 loops=5)
                                Join Filter: (s_7.ps_partkey = h_6.p_partkey)
                                Rows Removed by Join Filter: 552699
                                Buffers: shared hit=123046
                                ->  Nested Loop  (cost=353.44..578.24 rows=1 width=120) (actual time=1.476..224.920 rows=283 loops=5)
                                      Join Filter: ((s_3.l_partkey = s_7.ps_partkey) AND (s_3.l_suppkey = s_7.ps_suppkey))
                                      Rows Removed by Join Filter: 562321
                                      Buffers: shared hit=90443
                                      ->  Nested Loop  (cost=224.81..383.97 rows=1 width=112) (actual time=0.994..88.567 rows=283 loops=5)
                                            Join Filter: (s_5.n_regionkey = h_5.r_regionkey)
                                            Rows Removed by Join Filter: 1132
                                            Buffers: shared hit=35192
                                            ->  Nested Loop  (cost=204.70..342.32 rows=1 width=116) (actual time=0.977..87.751 rows=283 loops=5)
                                                  Join Filter: (s_4.c_nationkey = h_4.n_nationkey)
                                                  Rows Removed by Join Filter: 6792
                                                  Buffers: shared hit=33776
                                                  ->  Nested Loop  (cost=184.59..300.66 rows=1 width=48) (actual time=0.959..85.574 rows=283 loops=5)
                                                        Join Filter: (s_2.o_custkey = h_3.c_custkey)
                                                        Rows Removed by Join Filter: 138670
                                                        Buffers: shared hit=32360
                                                        ->  Nested Loop  (cost=151.73..245.69 rows=1 width=48) (actual time=0.818..51.457 rows=283 loops=5)
                                                              Join Filter: (s_3.l_orderkey = h_2.o_orderkey)
                                                              Rows Removed by Join Filter: 164865
                                                              Buffers: shared hit=23852
                                                              ->  Nested Loop  (cost=28.88..41.27 rows=1 width=354) (actual time=0.092..1.231 rows=82 loops=5)
                                                                    Buffers: shared hit=1245
                                                                    ->  Subquery Scan on s_2  (cost=28.60..32.95 rows=1 width=36) (actual time=0.081..0.492 rows=82 loops=5)
                                                                          Filter: ((NOT s_2.is_deleted) AND (s_2.o_orderdate >= '1994-01-01'::date) AND (s_2.o_orderdate < '1995-01-01'::date))
                                                                          Rows Removed by Filter: 428
                                                                          Buffers: shared hit=15
                                                                          ->  Unique  (cost=28.60..29.95 rows=200 width=415) (actual time=0.080..0.390 rows=510 loops=5)
                                                                                Buffers: shared hit=15
                                                                                ->  Sort  (cost=28.60..29.28 rows=270 width=415) (actual time=0.080..0.224 rows=518 loops=5)
                                                                                      Sort Key: sat_orders.hk_orders, sat_orders.load_datetime DESC
                                                                                      Sort Method: quicksort  Memory: 73kB
                                                                                      Buffers: shared hit=15
                                                                                      ->  Seq Scan on sat_orders  (cost=0.00..17.70 rows=270 width=415) (actual time=0.007..0.085 rows=518 loops=1)
                                                                                            Buffers: shared hit=15
                                                                    ->  Index Scan using hub_orders_pkey on hub_orders h_2  (cost=0.28..8.29 rows=1 width=36) (actual time=0.006..0.006 rows=1 loops=410)
                                                                          Index Cond: (hk_orders = s_2.hk_orders)
                                                                          Buffers: shared hit=1230
                                                              ->  Hash Join  (cost=122.85..202.16 rows=100 width=496) (actual time=0.008..0.540 rows=2014 loops=410)
                                                                    Hash Cond: (l.hk_lineitem = s_3.hk_lineitem)
                                                                    Buffers: shared hit=22607
                                                                    ->  Seq Scan on link_lineitem l  (cost=0.00..74.25 rows=1925 width=32) (actual time=0.001..0.115 rows=2026 loops=410)
                                                                          Buffers: shared hit=22550
                                                                    ->  Hash  (cost=121.60..121.60 rows=100 width=80) (actual time=2.623..2.625 rows=2014 loops=1)
                                                                          Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 194kB
                                                                          Buffers: shared hit=57
                                                                          ->  Subquery Scan on s_3  (cost=114.75..121.60 rows=100 width=80) (actual time=1.839..2.239 rows=2014 loops=1)
                                                                                Filter: (NOT s_3.is_deleted)
                                                                                Rows Removed by Filter: 12
                                                                                Buffers: shared hit=57
                                                                                ->  Unique  (cost=114.75..119.60 rows=200 width=433) (actual time=1.837..2.070 rows=2026 loops=1)
                                                                                      Buffers: shared hit=57
                                                                                      ->  Sort  (cost=114.75..117.18 rows=969 width=433) (actual time=1.835..1.900 rows=2038 loops=1)
                                                                                            Sort Key: sat_lineitem.hk_lineitem, sat_lineitem.load_datetime DESC
                                                                                            Sort Method: quicksort  Memory: 271kB
                                                                                            Buffers: shared hit=57
                                                                                            ->  Seq Scan on sat_lineitem  (cost=0.00..66.69 rows=969 width=433) (actual time=0.005..0.397 rows=2038 loops=1)
                                                                                                  Buffers: shared hit=57
                                                        ->  Hash Join  (cost=32.87..52.72 rows=100 width=570) (actual time=0.002..0.101 rows=491 loops=1415)
                                                              Hash Cond: (h_3.hk_customer = s_4.hk_customer)
                                                              Buffers: shared hit=8508
                                                              ->  Seq Scan on hub_customer h_3  (cost=0.00..17.80 rows=780 width=36) (actual time=0.001..0.022 rows=491 loops=1415)
                                                                    Buffers: shared hit=8490
                                                              ->  Hash  (cost=31.62..31.62 rows=100 width=36) (actual time=0.614..0.616 rows=491 loops=1)
                                                                    Buckets: 1024  Batches: 1  Memory Usage: 42kB
                                                                    Buffers: shared hit=18
                                                                    ->  Subquery Scan on s_4  (cost=28.54..31.62 rows=100 width=36) (actual time=0.427..0.519 rows=491 loops=1)
                                                                          Filter: (NOT s_4.is_deleted)
                                                                          Buffers: shared hit=18
                                                                          ->  Unique  (cost=28.54..29.62 rows=200 width=631) (actual time=0.425..0.480 rows=491 loops=1)
                                                                                Buffers: shared hit=18
                                                                                ->  Sort  (cost=28.54..29.08 rows=216 width=631) (actual time=0.425..0.439 rows=496 loops=1)
                                                                                      Sort Key: sat_customer.hk_customer, sat_customer.load_datetime DESC
                                                                                      Sort Method: quicksort  Memory: 67kB
                                                                                      Buffers: shared hit=18
                                                                                      ->  Seq Scan on sat_customer  (cost=0.00..20.16 rows=216 width=631) (actual time=0.007..0.094 rows=496 loops=1)
                                                                                            Buffers: shared hit=18
                                                  ->  Hash Join  (cost=20.11..39.97 rows=75 width=438) (actual time=0.001..0.006 rows=25 loops=1415)
                                                        Hash Cond: (h_4.hk_nation = s_5.hk_nation)
                                                        Buffers: shared hit=1416
                                                        ->  Seq Scan on hub_nation h_4  (cost=0.00..17.80 rows=780 width=36) (actual time=0.000..0.001 rows=25 loops=1415)
                                                              Buffers: shared hit=1415
                                                        ->  Hash  (cost=19.17..19.17 rows=75 width=104) (actual time=0.056..0.071 rows=25 loops=1)
                                                              Buckets: 1024  Batches: 1  Memory Usage: 10kB
                                                              Buffers: shared hit=1
                                                              ->  Subquery Scan on s_5  (cost=16.92..19.17 rows=75 width=104) (actual time=0.039..0.059 rows=25 loops=1)
                                                                    Filter: (NOT s_5.is_deleted)
                                                                    Buffers: shared hit=1
                                                                    ->  Unique  (cost=16.92..17.67 rows=150 width=499) (actual time=0.038..0.056 rows=25 loops=1)
                                                                          Buffers: shared hit=1
                                                                          ->  Sort  (cost=16.92..17.30 rows=150 width=499) (actual time=0.037..0.038 rows=25 loops=1)
                                                                                Sort Key: sat_nation_1.hk_nation, sat_nation_1.load_datetime DESC
                                                                                Sort Method: quicksort  Memory: 27kB
                                                                                Buffers: shared hit=1
                                                                                ->  Seq Scan on sat_nation sat_nation_1  (cost=0.00..11.50 rows=150 width=499) (actual time=0.004..0.007 rows=25 loops=1)
                                                                                      Buffers: shared hit=1
                                            ->  Hash Join  (cost=20.11..39.97 rows=75 width=434) (actual time=0.001..0.002 rows=5 loops=1415)
                                                  Hash Cond: (h_5.hk_region = s_6.hk_region)
                                                  Buffers: shared hit=1416
                                                  ->  Seq Scan on hub_region h_5  (cost=0.00..17.80 rows=780 width=36) (actual time=0.000..0.001 rows=5 loops=1415)
                                                        Buffers: shared hit=1415
                                                  ->  Hash  (cost=19.17..19.17 rows=75 width=32) (actual time=0.031..0.032 rows=5 loops=1)
                                                        Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                                        Buffers: shared hit=1
                                                        ->  Subquery Scan on s_6  (cost=16.92..19.17 rows=75 width=32) (actual time=0.022..0.024 rows=5 loops=1)
                                                              Filter: (NOT s_6.is_deleted)
                                                              Buffers: shared hit=1
                                                              ->  Unique  (cost=16.92..17.67 rows=150 width=495) (actual time=0.021..0.022 rows=5 loops=1)
                                                                    Buffers: shared hit=1
                                                                    ->  Sort  (cost=16.92..17.30 rows=150 width=495) (actual time=0.020..0.021 rows=5 loops=1)
                                                                          Sort Key: sat_region_1.hk_region, sat_region_1.load_datetime DESC
                                                                          Sort Method: quicksort  Memory: 25kB
                                                                          Buffers: shared hit=1
                                                                          ->  Seq Scan on sat_region sat_region_1  (cost=0.00..11.50 rows=150 width=495) (actual time=0.003..0.003 rows=5 loops=1)
                                                                                Buffers: shared hit=1
                                      ->  Hash Join  (cost=128.63..191.76 rows=100 width=550) (actual time=0.003..0.403 rows=1988 loops=1415)
                                            Hash Cond: (l_1.hk_partsupp = s_7.hk_partsupp)
                                            Buffers: shared hit=55251
                                            ->  Seq Scan on link_partsupp l_1  (cost=0.00..58.11 rows=1911 width=32) (actual time=0.001..0.090 rows=1988 loops=1415)
                                                  Buffers: shared hit=55185
                                            ->  Hash  (cost=127.38..127.38 rows=100 width=40) (actual time=2.260..2.262 rows=1988 loops=1)
                                                  Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 158kB
                                                  Buffers: shared hit=66
                                                  ->  Subquery Scan on s_7  (cost=120.76..127.38 rows=100 width=40) (actual time=1.517..1.909 rows=1988 loops=1)
                                                        Filter: (NOT s_7.is_deleted)
                                                        Buffers: shared hit=66
                                                        ->  Unique  (cost=120.76..125.38 rows=200 width=551) (actual time=1.515..1.746 rows=1988 loops=1)
                                                              Buffers: shared hit=66
                                                              ->  Sort  (cost=120.76..123.07 rows=924 width=551) (actual time=1.514..1.580 rows=1988 loops=1)
                                                                    Sort Key: sat_partsupp.hk_partsupp, sat_partsupp.load_datetime DESC
                                                                    Sort Method: quicksort  Memory: 235kB
                                                                    Buffers: shared hit=66
                                                                    ->  Seq Scan on sat_partsupp  (cost=0.00..75.24 rows=924 width=551) (actual time=0.005..0.309 rows=1988 loops=1)
                                                                          Buffers: shared hit=66
                                ->  Hash Join  (cost=112.67..158.33 rows=100 width=470) (actual time=0.003..0.397 rows=1954 loops=1415)
                                      Hash Cond: (h_6.hk_part = s_8.hk_part)
                                      Buffers: shared hit=32603
                                      ->  Seq Scan on hub_part h_6  (cost=0.00..40.94 rows=1794 width=36) (actual time=0.001..0.083 rows=1954 loops=1415)
                                            Buffers: shared hit=32545
                                      ->  Hash  (cost=111.42..111.42 rows=100 width=32) (actual time=2.235..2.236 rows=1954 loops=1)
                                            Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 141kB
                                            Buffers: shared hit=58
                                            ->  Subquery Scan on s_8  (cost=105.36..111.42 rows=100 width=32) (actual time=1.585..1.932 rows=1954 loops=1)
                                                  Filter: (NOT s_8.is_deleted)
                                                  Buffers: shared hit=58
                                                  ->  Unique  (cost=105.36..109.42 rows=200 width=531) (actual time=1.583..1.806 rows=1954 loops=1)
                                                        Buffers: shared hit=58
                                                        ->  Sort  (cost=105.36..107.39 rows=812 width=531) (actual time=1.582..1.644 rows=1959 loops=1)
                                                              Sort Key: sat_part.hk_part, sat_part.load_datetime DESC
                                                              Sort Method: quicksort  Memory: 217kB
                                                              Buffers: shared hit=58
                                                              ->  Seq Scan on sat_part  (cost=0.00..66.12 rows=812 width=531) (actual time=0.006..0.310 rows=1959 loops=1)
                                                                    Buffers: shared hit=58
                          ->  Hash Join  (cost=122.00..167.66 rows=100 width=500) (actual time=0.003..0.401 rows=2000 loops=1415)
                                Hash Cond: (h_7.hk_supplier = s_9.hk_supplier)
                                Buffers: shared hit=32610
                                ->  Seq Scan on hub_supplier h_7  (cost=0.00..40.94 rows=1794 width=36) (actual time=0.001..0.086 rows=2000 loops=1415)
                                      Buffers: shared hit=32545
                                ->  Hash  (cost=120.75..120.75 rows=100 width=36) (actual time=2.319..2.321 rows=2000 loops=1)
                                      Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 151kB
                                      Buffers: shared hit=65
                                      ->  Subquery Scan on s_9  (cost=114.53..120.75 rows=100 width=36) (actual time=1.602..1.990 rows=2000 loops=1)
                                            Filter: (NOT s_9.is_deleted)
                                            Buffers: shared hit=65
                                            ->  Unique  (cost=114.53..118.75 rows=200 width=561) (actual time=1.600..1.828 rows=2000 loops=1)
                                                  Buffers: shared hit=65
                                                  ->  Sort  (cost=114.53..116.64 rows=845 width=561) (actual time=1.600..1.661 rows=2003 loops=1)
                                                        Sort Key: sat_supplier.hk_supplier, sat_supplier.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 221kB
                                                        Buffers: shared hit=65
                                                        ->  Seq Scan on sat_supplier  (cost=0.00..73.45 rows=845 width=561) (actual time=0.006..0.327 rows=2003 loops=1)
                                                              Buffers: shared hit=65
Planning Time: 2.203 ms
Execution Time: 2450.166 ms
```

### python Q10 on data_vault (warm median 28.0 ms)

```
Limit  (cost=268.39..268.40 rows=1 width=588) (actual time=25.487..25.494 rows=20 loops=1)
  Buffers: shared hit=34641
  ->  Sort  (cost=268.39..268.40 rows=1 width=588) (actual time=25.486..25.491 rows=20 loops=1)
        Sort Key: (sum((s_2.l_extendedprice * ('1'::numeric - s_2.l_discount)))) DESC
        Sort Method: quicksort  Memory: 30kB
        Buffers: shared hit=34641
        ->  GroupAggregate  (cost=268.34..268.38 rows=1 width=588) (actual time=25.433..25.464 rows=21 loops=1)
              Group Key: h_1.c_custkey, s_1.c_name, s_1.c_acctbal, s_1.c_phone, s_3.n_name, s_1.c_address, s_1.c_comment
              Buffers: shared hit=34641
              ->  Sort  (cost=268.34..268.35 rows=1 width=592) (actual time=25.426..25.432 rows=62 loops=1)
                    Sort Key: h_1.c_custkey, s_1.c_name, s_1.c_acctbal, s_1.c_phone, s_3.n_name, s_1.c_address, s_1.c_comment
                    Sort Method: quicksort  Memory: 36kB
                    Buffers: shared hit=34641
                    ->  Nested Loop  (cost=196.88..268.33 rows=1 width=592) (actual time=3.402..25.372 rows=62 loops=1)
                          Join Filter: (s_1.c_nationkey = h_2.n_nationkey)
                          Rows Removed by Join Filter: 1488
                          Buffers: shared hit=34641
                          ->  Nested Loop  (cost=176.78..226.68 rows=1 width=528) (actual time=3.313..24.924 rows=62 loops=1)
                                Join Filter: (h.o_orderkey = s_2.l_orderkey)
                                Rows Removed by Join Filter: 11362
                                Buffers: shared hit=34578
                                ->  Nested Loop  (cost=61.74..96.25 rows=1 width=496) (actual time=1.095..3.666 rows=24 loops=1)
                                      Join Filter: (h_1.c_custkey = s.o_custkey)
                                      Rows Removed by Join Filter: 11760
                                      Buffers: shared hit=249
                                      ->  Nested Loop  (cost=28.88..41.27 rows=1 width=354) (actual time=0.372..0.532 rows=24 loops=1)
                                            Buffers: shared hit=87
                                            ->  Subquery Scan on s  (cost=28.60..32.95 rows=1 width=36) (actual time=0.351..0.465 rows=24 loops=1)
                                                  Filter: ((NOT s.is_deleted) AND (s.o_orderdate >= '1993-10-01'::date) AND (s.o_orderdate < '1994-01-01'::date))
                                                  Rows Removed by Filter: 486
                                                  Buffers: shared hit=15
                                                  ->  Unique  (cost=28.60..29.95 rows=200 width=415) (actual time=0.347..0.434 rows=510 loops=1)
                                                        Buffers: shared hit=15
                                                        ->  Sort  (cost=28.60..29.28 rows=270 width=415) (actual time=0.327..0.366 rows=518 loops=1)
                                                              Sort Key: sat_orders.hk_orders, sat_orders.load_datetime DESC
                                                              Sort Method: quicksort  Memory: 73kB
                                                              Buffers: shared hit=15
                                                              ->  Seq Scan on sat_orders  (cost=0.00..17.70 rows=270 width=415) (actual time=0.008..0.081 rows=518 loops=1)
                                                                    Buffers: shared hit=15
                                            ->  Index Scan using hub_orders_pkey on hub_orders h  (cost=0.28..8.29 rows=1 width=36) (actual time=0.002..0.002 rows=1 loops=24)
                                                  Index Cond: (hk_orders = s.hk_orders)
                                                  Buffers: shared hit=72
                                      ->  Hash Join  (cost=32.87..52.72 rows=100 width=570) (actual time=0.029..0.115 rows=491 loops=24)
                                            Hash Cond: (h_1.hk_customer = s_1.hk_customer)
                                            Buffers: shared hit=162
                                            ->  Seq Scan on hub_customer h_1  (cost=0.00..17.80 rows=780 width=36) (actual time=0.001..0.018 rows=491 loops=24)
                                                  Buffers: shared hit=144
                                            ->  Hash  (cost=31.62..31.62 rows=100 width=520) (actual time=0.671..0.672 rows=491 loops=1)
                                                  Buckets: 1024  Batches: 1  Memory Usage: 110kB
                                                  Buffers: shared hit=18
                                                  ->  Subquery Scan on s_1  (cost=28.54..31.62 rows=100 width=520) (actual time=0.426..0.527 rows=491 loops=1)
                                                        Filter: (NOT s_1.is_deleted)
                                                        Buffers: shared hit=18
                                                        ->  Unique  (cost=28.54..29.62 rows=200 width=631) (actual time=0.425..0.486 rows=491 loops=1)
                                                              Buffers: shared hit=18
                                                              ->  Sort  (cost=28.54..29.08 rows=216 width=631) (actual time=0.424..0.438 rows=496 loops=1)
                                                                    Sort Key: sat_customer.hk_customer, sat_customer.load_datetime DESC
                                                                    Sort Method: quicksort  Memory: 137kB
                                                                    Buffers: shared hit=18
                                                                    ->  Seq Scan on sat_customer  (cost=0.00..20.16 rows=216 width=631) (actual time=0.004..0.110 rows=496 loops=1)
                                                                          Buffers: shared hit=18
                                ->  Nested Loop  (cost=115.03..130.40 rows=1 width=496) (actual time=0.074..0.868 rows=476 loops=24)
                                      Buffers: shared hit=34329
                                      ->  Subquery Scan on s_2  (cost=114.75..122.10 rows=1 width=72) (actual time=0.070..0.416 rows=476 loops=24)
                                            Filter: ((NOT s_2.is_deleted) AND ((s_2.l_returnflag)::text = 'R'::text))
                                            Rows Removed by Filter: 1550
                                            Buffers: shared hit=57
                                            ->  Unique  (cost=114.75..119.60 rows=200 width=433) (actual time=0.070..0.285 rows=2026 loops=24)
                                                  Buffers: shared hit=57
                                                  ->  Sort  (cost=114.75..117.18 rows=969 width=433) (actual time=0.070..0.126 rows=2038 loops=24)
                                                        Sort Key: sat_lineitem.hk_lineitem, sat_lineitem.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 255kB
                                                        Buffers: shared hit=57
                                                        ->  Seq Scan on sat_lineitem  (cost=0.00..66.69 rows=969 width=433) (actual time=0.008..0.359 rows=2038 loops=1)
                                                              Buffers: shared hit=57
                                      ->  Index Only Scan using link_lineitem_pkey on link_lineitem l  (cost=0.28..8.29 rows=1 width=32) (actual time=0.001..0.001 rows=1 loops=11424)
                                            Index Cond: (hk_lineitem = s_2.hk_lineitem)
                                            Heap Fetches: 11424
                                            Buffers: shared hit=34272
                          ->  Hash Join  (cost=20.11..39.97 rows=75 width=438) (actual time=0.002..0.006 rows=25 loops=62)
                                Hash Cond: (h_2.hk_nation = s_3.hk_nation)
                                Buffers: shared hit=63
                                ->  Seq Scan on hub_nation h_2  (cost=0.00..17.80 rows=780 width=36) (actual time=0.000..0.001 rows=25 loops=62)
                                      Buffers: shared hit=62
                                ->  Hash  (cost=19.17..19.17 rows=75 width=100) (actual time=0.057..0.058 rows=25 loops=1)
                                      Buckets: 1024  Batches: 1  Memory Usage: 10kB
                                      Buffers: shared hit=1
                                      ->  Subquery Scan on s_3  (cost=16.92..19.17 rows=75 width=100) (actual time=0.038..0.044 rows=25 loops=1)
                                            Filter: (NOT s_3.is_deleted)
                                            Buffers: shared hit=1
                                            ->  Unique  (cost=16.92..17.67 rows=150 width=499) (actual time=0.037..0.041 rows=25 loops=1)
                                                  Buffers: shared hit=1
                                                  ->  Sort  (cost=16.92..17.30 rows=150 width=499) (actual time=0.037..0.038 rows=25 loops=1)
                                                        Sort Key: sat_nation.hk_nation, sat_nation.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 27kB
                                                        Buffers: shared hit=1
                                                        ->  Seq Scan on sat_nation  (cost=0.00..11.50 rows=150 width=499) (actual time=0.004..0.006 rows=25 loops=1)
                                                              Buffers: shared hit=1
Planning Time: 0.560 ms
Execution Time: 25.883 ms
```

### python Q5 on kimball (warm median 12.7 ms)

```
Sort  (cost=117.72..117.73 rows=1 width=100) (actual time=12.132..12.134 rows=3 loops=1)
  Sort Key: (sum(f.discounted_revenue)) DESC
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=31073
  ->  GroupAggregate  (cost=117.69..117.71 rows=1 width=100) (actual time=12.112..12.115 rows=3 loops=1)
        Group Key: s.n_name
        Buffers: shared hit=31073
        ->  Sort  (cost=117.69..117.70 rows=1 width=88) (actual time=12.104..12.106 rows=4 loops=1)
              Sort Key: s.n_name
              Sort Method: quicksort  Memory: 25kB
              Buffers: shared hit=31073
              ->  Nested Loop  (cost=82.23..117.68 rows=1 width=88) (actual time=5.522..12.092 rows=4 loops=1)
                    Join Filter: (f.supplier_sk = s.supplier_sk)
                    Rows Removed by Join Filter: 5277
                    Buffers: shared hit=31073
                    ->  Hash Join  (cost=81.95..104.74 rows=4 width=132) (actual time=0.524..1.255 rows=9753 loops=1)
                          Hash Cond: (c.n_nationkey = s.n_nationkey)
                          Buffers: shared hit=92
                          ->  Seq Scan on dim_customer c  (cost=0.00..22.00 rows=200 width=36) (actual time=0.005..0.083 rows=496 loops=1)
                                Buffers: shared hit=20
                          ->  Hash  (cost=81.90..81.90 rows=4 width=104) (actual time=0.505..0.506 rows=450 loops=1)
                                Buckets: 1024  Batches: 1  Memory Usage: 43kB
                                Buffers: shared hit=72
                                ->  Seq Scan on dim_supplier s  (cost=0.00..81.90 rows=4 width=104) (actual time=0.039..0.429 rows=450 loops=1)
                                      Filter: ((r_name)::text = 'ASIA'::text)
                                      Rows Removed by Filter: 1553
                                      Buffers: shared hit=72
                    ->  Index Scan using idx_fact_lineitem_cust_sk on fact_lineitem f  (cost=0.28..3.22 rows=1 width=84) (actual time=0.001..0.001 rows=1 loops=9753)
                          Index Cond: (customer_sk = c.customer_sk)
                          Filter: ((o_orderdate >= '1994-01-01'::date) AND (o_orderdate < '1995-01-01'::date))
                          Rows Removed by Filter: 4
                          Buffers: shared hit=30981
Planning Time: 0.147 ms
Execution Time: 12.244 ms
```

### dbt Q5 on data_vault (warm median 113.9 ms)

```
Sort  (cost=1556.93..1556.93 rows=1 width=64) (actual time=114.942..114.989 rows=3 loops=1)
  Sort Key: (sum(((s_4.l_extendedprice * ('1'::numeric - s_4.l_discount)))::numeric(18,4))) DESC
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=6533
  ->  GroupAggregate  (cost=1556.81..1556.92 rows=1 width=64) (actual time=114.907..114.969 rows=3 loops=1)
        Group Key: s_7.n_name
        Buffers: shared hit=6533
        ->  Merge Join  (cost=1556.81..1556.89 rows=1 width=44) (actual time=114.889..114.956 rows=4 loops=1)
              Merge Cond: ((s.n_name = s_7.n_name) AND (h.n_nationkey = s_3.s_nationkey))
              Buffers: shared hit=6533
              ->  Sort  (cost=118.43..118.45 rows=8 width=36) (actual time=0.178..0.187 rows=5 loops=1)
                    Sort Key: s.n_name, h.n_nationkey
                    Sort Method: quicksort  Memory: 25kB
                    Buffers: shared hit=4
                    ->  Hash Join  (cost=92.98..118.31 rows=8 width=36) (actual time=0.155..0.167 rows=5 loops=1)
                          Hash Cond: (s.n_regionkey = sr.r_regionkey)
                          Buffers: shared hit=4
                          ->  Hash Join  (cost=36.54..56.43 rows=390 width=112) (actual time=0.070..0.078 rows=25 loops=1)
                                Hash Cond: (h.hk_nation = s.hk_nation)
                                Buffers: shared hit=2
                                ->  Seq Scan on hub_nation h  (cost=0.00..17.80 rows=780 width=36) (actual time=0.003..0.004 rows=25 loops=1)
                                      Buffers: shared hit=1
                                ->  Hash  (cost=35.29..35.29 rows=100 width=68) (actual time=0.042..0.044 rows=25 loops=1)
                                      Buckets: 1024  Batches: 1  Memory Usage: 10kB
                                      Buffers: shared hit=1
                                      ->  Subquery Scan on s  (cost=31.29..35.29 rows=100 width=68) (actual time=0.026..0.033 rows=25 loops=1)
                                            Filter: (NOT s.is_deleted)
                                            Buffers: shared hit=1
                                            ->  Unique  (cost=31.29..33.29 rows=200 width=173) (actual time=0.025..0.029 rows=25 loops=1)
                                                  Buffers: shared hit=1
                                                  ->  Sort  (cost=31.29..32.29 rows=400 width=173) (actual time=0.025..0.026 rows=25 loops=1)
                                                        Sort Key: sat_nation.hk_nation, sat_nation.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 26kB
                                                        Buffers: shared hit=1
                                                        ->  Seq Scan on sat_nation  (cost=0.00..14.00 rows=400 width=173) (actual time=0.003..0.005 rows=25 loops=1)
                                                              Buffers: shared hit=1
                          ->  Hash  (cost=56.39..56.39 rows=4 width=4) (actual time=0.061..0.064 rows=1 loops=1)
                                Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                Buffers: shared hit=2
                                ->  Subquery Scan on sr  (cost=36.46..56.39 rows=4 width=4) (actual time=0.054..0.057 rows=1 loops=1)
                                      Buffers: shared hit=2
                                      ->  Hash Join  (cost=36.46..56.35 rows=4 width=108) (actual time=0.054..0.057 rows=1 loops=1)
                                            Hash Cond: (h_1.hk_region = s_1.hk_region)
                                            Buffers: shared hit=2
                                            ->  Seq Scan on hub_region h_1  (cost=0.00..17.80 rows=780 width=36) (actual time=0.003..0.003 rows=5 loops=1)
                                                  Buffers: shared hit=1
                                            ->  Hash  (cost=36.44..36.44 rows=1 width=32) (actual time=0.031..0.032 rows=1 loops=1)
                                                  Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                                  Buffers: shared hit=1
                                                  ->  Subquery Scan on s_1  (cost=31.89..36.44 rows=1 width=32) (actual time=0.024..0.026 rows=1 loops=1)
                                                        Filter: ((NOT s_1.is_deleted) AND (s_1.r_name = 'ASIA'::text))
                                                        Rows Removed by Filter: 4
                                                        Buffers: shared hit=1
                                                        ->  Unique  (cost=31.89..33.94 rows=200 width=169) (actual time=0.023..0.024 rows=5 loops=1)
                                                              Buffers: shared hit=1
                                                              ->  Sort  (cost=31.89..32.92 rows=410 width=169) (actual time=0.023..0.023 rows=5 loops=1)
                                                                    Sort Key: sat_region.hk_region, sat_region.load_datetime DESC
                                                                    Sort Method: quicksort  Memory: 25kB
                                                                    Buffers: shared hit=1
                                                                    ->  Seq Scan on sat_region  (cost=0.00..14.10 rows=410 width=169) (actual time=0.002..0.002 rows=5 loops=1)
                                                                          Buffers: shared hit=1
              ->  Sort  (cost=1438.38..1438.39 rows=1 width=48) (actual time=114.701..114.746 rows=282 loops=1)
                    Sort Key: s_7.n_name, s_3.s_nationkey
                    Sort Method: quicksort  Memory: 39kB
                    Buffers: shared hit=6529
                    ->  Nested Loop  (cost=1245.86..1438.37 rows=1 width=48) (actual time=7.763..114.534 rows=283 loops=1)
                          Join Filter: (s_2.ps_partkey = h_7.p_partkey)
                          Rows Removed by Join Filter: 552699
                          Buffers: shared hit=6529
                          ->  Nested Loop  (cost=1023.36..1150.21 rows=1 width=56) (actual time=6.433..9.088 rows=283 loops=1)
                                Join Filter: (s_7.n_regionkey = h_6.r_regionkey)
                                Rows Removed by Join Filter: 1132
                                Buffers: shared hit=1101
                                ->  Nested Loop  (cost=986.17..1084.35 rows=1 width=60) (actual time=6.380..8.555 rows=283 loops=1)
                                      Join Filter: (s_5.c_nationkey = h_5.n_nationkey)
                                      Rows Removed by Join Filter: 6792
                                      Buffers: shared hit=817
                                      ->  Hash Join  (cost=949.63..1019.15 rows=1 width=28) (actual time=6.317..6.943 rows=283 loops=1)
                                            Hash Cond: ((s_2.ps_partkey = s_4.l_partkey) AND (s_2.ps_suppkey = s_4.l_suppkey))
                                            Buffers: shared hit=533
                                            ->  Hash Join  (cost=230.04..282.15 rows=994 width=166) (actual time=1.297..1.738 rows=1988 loops=1)
                                                  Hash Cond: (l.hk_partsupp = s_2.hk_partsupp)
                                                  Buffers: shared hit=86
                                                  ->  Seq Scan on link_partsupp l  (cost=0.00..46.88 rows=1988 width=17) (actual time=0.002..0.085 rows=1988 loops=1)
                                                        Buffers: shared hit=27
                                                  ->  Hash  (cost=217.61..217.61 rows=994 width=25) (actual time=1.271..1.289 rows=1988 loops=1)
                                                        Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 127kB
                                                        Buffers: shared hit=59
                                                        ->  Subquery Scan on s_2  (cost=187.79..217.61 rows=994 width=25) (actual time=0.725..1.043 rows=1988 loops=1)
                                                              Filter: (NOT s_2.is_deleted)
                                                              Buffers: shared hit=59
                                                              ->  Unique  (cost=187.79..197.73 rows=1988 width=152) (actual time=0.724..0.910 rows=1988 loops=1)
                                                                    Buffers: shared hit=59
                                                                    ->  Sort  (cost=187.79..192.76 rows=1988 width=152) (actual time=0.724..0.775 rows=1988 loops=1)
                                                                          Sort Key: sat_partsupp.hk_partsupp, sat_partsupp.load_datetime DESC
                                                                          Sort Method: quicksort  Memory: 188kB
                                                                          Buffers: shared hit=59
                                                                          ->  Seq Scan on sat_partsupp  (cost=0.00..78.88 rows=1988 width=152) (actual time=0.006..0.214 rows=1988 loops=1)
                                                                                Buffers: shared hit=59
                                            ->  Hash  (cost=719.52..719.52 rows=5 width=32) (actual time=4.998..5.012 rows=283 loops=1)
                                                  Buckets: 1024  Batches: 1  Memory Usage: 27kB
                                                  Buffers: shared hit=447
                                                  ->  Hash Join  (cost=661.46..719.52 rows=5 width=32) (actual time=4.547..4.966 rows=283 loops=1)
                                                        Hash Cond: (h_2.s_suppkey = s_4.l_suppkey)
                                                        Buffers: shared hit=447
                                                        ->  Hash Join  (cost=229.16..273.42 rows=1000 width=194) (actual time=1.452..1.766 rows=2000 loops=1)
                                                              Hash Cond: (h_2.hk_supplier = s_3.hk_supplier)
                                                              Buffers: shared hit=76
                                                              ->  Seq Scan on hub_supplier h_2  (cost=0.00..39.00 rows=2000 width=21) (actual time=0.003..0.072 rows=2000 loops=1)
                                                                    Buffers: shared hit=19
                                                              ->  Hash  (cost=216.66..216.66 rows=1000 width=21) (actual time=1.429..1.431 rows=2000 loops=1)
                                                                    Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 120kB
                                                                    Buffers: shared hit=57
                                                                    ->  Subquery Scan on s_3  (cost=186.66..216.66 rows=1000 width=21) (actual time=0.892..1.202 rows=2000 loops=1)
                                                                          Filter: (NOT s_3.is_deleted)
                                                                          Buffers: shared hit=57
                                                                          ->  Unique  (cost=186.66..196.66 rows=2000 width=240) (actual time=0.891..1.078 rows=2000 loops=1)
                                                                                Buffers: shared hit=57
                                                                                ->  Sort  (cost=186.66..191.66 rows=2000 width=240) (actual time=0.890..0.945 rows=2003 loops=1)
                                                                                      Sort Key: sat_supplier.hk_supplier, sat_supplier.load_datetime DESC
                                                                                      Sort Method: quicksort  Memory: 189kB
                                                                                      Buffers: shared hit=57
                                                                                      ->  Seq Scan on sat_supplier  (cost=0.00..77.00 rows=2000 width=240) (actual time=0.002..0.361 rows=2003 loops=1)
                                                                                            Buffers: shared hit=57
                                                        ->  Hash  (cost=432.24..432.24 rows=5 width=24) (actual time=3.067..3.077 rows=283 loops=1)
                                                              Buckets: 1024  Batches: 1  Memory Usage: 25kB
                                                              Buffers: shared hit=371
                                                              ->  Hash Join  (cost=358.25..432.24 rows=5 width=24) (actual time=2.522..3.025 rows=283 loops=1)
                                                                    Hash Cond: (s_4.l_orderkey = ord.o_orderkey)
                                                                    Buffers: shared hit=371
                                                                    ->  Hash Join  (cost=225.61..285.82 rows=998 width=404) (actual time=1.569..1.970 rows=2014 loops=1)
                                                                          Hash Cond: (l_1.hk_lineitem = s_4.hk_lineitem)
                                                                          Buffers: shared hit=85
                                                                          ->  Seq Scan on link_lineitem l_1  (cost=0.00..54.96 rows=1996 width=17) (actual time=0.002..0.092 rows=2026 loops=1)
                                                                                Buffers: shared hit=35
                                                                          ->  Hash  (cost=212.88..212.88 rows=1018 width=41) (actual time=1.545..1.547 rows=2014 loops=1)
                                                                                Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 163kB
                                                                                Buffers: shared hit=50
                                                                                ->  Subquery Scan on s_4  (cost=182.33..212.88 rows=1018 width=41) (actual time=0.834..1.251 rows=2014 loops=1)
                                                                                      Filter: (NOT s_4.is_deleted)
                                                                                      Rows Removed by Filter: 12
                                                                                      Buffers: shared hit=50
                                                                                      ->  Unique  (cost=182.33..192.51 rows=2037 width=326) (actual time=0.833..1.071 rows=2026 loops=1)
                                                                                            Buffers: shared hit=50
                                                                                            ->  Sort  (cost=182.33..187.42 rows=2037 width=326) (actual time=0.831..0.928 rows=2038 loops=1)
                                                                                                  Sort Key: sat_lineitem.hk_lineitem, sat_lineitem.load_datetime DESC
                                                                                                  Sort Method: quicksort  Memory: 224kB
                                                                                                  Buffers: shared hit=50
                                                                                                  ->  Seq Scan on sat_lineitem  (cost=0.00..70.37 rows=2037 width=326) (actual time=0.003..0.274 rows=2038 loops=1)
                                                                                                        Buffers: shared hit=50
                                                                    ->  Hash  (cost=132.64..132.64 rows=1 width=8) (actual time=0.930..0.936 rows=82 loops=1)
                                                                          Buckets: 1024  Batches: 1  Memory Usage: 12kB
                                                                          Buffers: shared hit=286
                                                                          ->  Hash Join  (cost=115.03..132.64 rows=1 width=8) (actual time=0.805..0.917 rows=82 loops=1)
                                                                                Hash Cond: (h_3.c_custkey = ord.o_custkey)
                                                                                Buffers: shared hit=286
                                                                                ->  Hash Join  (cost=53.30..67.51 rows=246 width=226) (actual time=0.379..0.465 rows=491 loops=1)
                                                                                      Hash Cond: (h_3.hk_customer = s_5.hk_customer)
                                                                                      Buffers: shared hit=24
                                                                                      ->  Seq Scan on hub_customer h_3  (cost=0.00..12.91 rows=491 width=21) (actual time=0.003..0.028 rows=491 loops=1)
                                                                                            Buffers: shared hit=8
                                                                                      ->  Hash  (cost=50.22..50.22 rows=246 width=21) (actual time=0.359..0.360 rows=491 loops=1)
                                                                                            Buckets: 1024  Batches: 1  Memory Usage: 34kB
                                                                                            Buffers: shared hit=16
                                                                                            ->  Subquery Scan on s_5  (cost=42.86..50.22 rows=246 width=21) (actual time=0.228..0.308 rows=491 loops=1)
                                                                                                  Filter: (NOT s_5.is_deleted)
                                                                                                  Buffers: shared hit=16
                                                                                                  ->  Unique  (cost=42.86..45.31 rows=491 width=272) (actual time=0.227..0.278 rows=491 loops=1)
                                                                                                        Buffers: shared hit=16
                                                                                                        ->  Sort  (cost=42.86..44.08 rows=491 width=272) (actual time=0.227..0.242 rows=496 loops=1)
                                                                                                              Sort Key: sat_customer.hk_customer, sat_customer.load_datetime DESC
                                                                                                              Sort Method: quicksort  Memory: 59kB
                                                                                                              Buffers: shared hit=16
                                                                                                              ->  Seq Scan on sat_customer  (cost=0.00..20.91 rows=491 width=272) (actual time=0.003..0.074 rows=496 loops=1)
                                                                                                                    Buffers: shared hit=16
                                                                                ->  Hash  (cost=61.72..61.72 rows=1 width=8) (actual time=0.405..0.407 rows=82 loops=1)
                                                                                      Buckets: 1024  Batches: 1  Memory Usage: 12kB
                                                                                      Buffers: shared hit=262
                                                                                      ->  Subquery Scan on ord  (cost=43.69..61.72 rows=1 width=8) (actual time=0.217..0.392 rows=82 loops=1)
                                                                                            Buffers: shared hit=262
                                                                                            ->  Nested Loop  (cost=43.69..61.71 rows=1 width=202) (actual time=0.216..0.388 rows=82 loops=1)
                                                                                                  Buffers: shared hit=262
                                                                                                  ->  Subquery Scan on s_6  (cost=43.41..53.41 rows=1 width=21) (actual time=0.199..0.280 rows=82 loops=1)
                                                                                                        Filter: ((NOT s_6.is_deleted) AND (s_6.o_orderdate >= '1994-01-01'::date) AND (s_6.o_orderdate < '1995-01-01'::date))
                                                                                                        Rows Removed by Filter: 428
                                                                                                        Buffers: shared hit=16
                                                                                                        ->  Unique  (cost=43.41..45.91 rows=500 width=248) (actual time=0.198..0.251 rows=510 loops=1)
                                                                                                              Buffers: shared hit=16
                                                                                                              ->  Sort  (cost=43.41..44.66 rows=500 width=248) (actual time=0.198..0.212 rows=518 loops=1)
                                                                                                                    Sort Key: sat_orders.hk_orders, sat_orders.load_datetime DESC
                                                                                                                    Sort Method: quicksort  Memory: 61kB
                                                                                                                    Buffers: shared hit=16
                                                                                                                    ->  Seq Scan on sat_orders  (cost=0.00..21.00 rows=500 width=248) (actual time=0.004..0.061 rows=518 loops=1)
                                                                                                                          Buffers: shared hit=16
                                                                                                  ->  Index Scan using idx_dbt_hub_orders_pk on hub_orders h_4  (cost=0.27..8.29 rows=1 width=21) (actual time=0.001..0.001 rows=1 loops=82)
                                                                                                        Index Cond: (hk_orders = s_6.hk_orders)
                                                                                                        Buffers: shared hit=246
                                      ->  Hash Join  (cost=36.54..56.43 rows=390 width=112) (actual time=0.001..0.004 rows=25 loops=283)
                                            Hash Cond: (h_5.hk_nation = s_7.hk_nation)
                                            Buffers: shared hit=284
                                            ->  Seq Scan on hub_nation h_5  (cost=0.00..17.80 rows=780 width=36) (actual time=0.000..0.001 rows=25 loops=283)
                                                  Buffers: shared hit=283
                                            ->  Hash  (cost=35.29..35.29 rows=100 width=68) (actual time=0.037..0.039 rows=25 loops=1)
                                                  Buckets: 1024  Batches: 1  Memory Usage: 10kB
                                                  Buffers: shared hit=1
                                                  ->  Subquery Scan on s_7  (cost=31.29..35.29 rows=100 width=68) (actual time=0.022..0.028 rows=25 loops=1)
                                                        Filter: (NOT s_7.is_deleted)
                                                        Buffers: shared hit=1
                                                        ->  Unique  (cost=31.29..33.29 rows=200 width=173) (actual time=0.021..0.025 rows=25 loops=1)
                                                              Buffers: shared hit=1
                                                              ->  Sort  (cost=31.29..32.29 rows=400 width=173) (actual time=0.021..0.022 rows=25 loops=1)
                                                                    Sort Key: sat_nation_1.hk_nation, sat_nation_1.load_datetime DESC
                                                                    Sort Method: quicksort  Memory: 26kB
                                                                    Buffers: shared hit=1
                                                                    ->  Seq Scan on sat_nation sat_nation_1  (cost=0.00..14.00 rows=400 width=173) (actual time=0.002..0.003 rows=25 loops=1)
                                                                          Buffers: shared hit=1
                                ->  Hash Join  (cost=37.19..57.08 rows=390 width=108) (actual time=0.000..0.001 rows=5 loops=283)
                                      Hash Cond: (h_6.hk_region = s_8.hk_region)
                                      Buffers: shared hit=284
                                      ->  Seq Scan on hub_region h_6  (cost=0.00..17.80 rows=780 width=36) (actual time=0.000..0.000 rows=5 loops=283)
                                            Buffers: shared hit=283
                                      ->  Hash  (cost=35.94..35.94 rows=100 width=32) (actual time=0.024..0.025 rows=5 loops=1)
                                            Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                            Buffers: shared hit=1
                                            ->  Subquery Scan on s_8  (cost=31.89..35.94 rows=100 width=32) (actual time=0.017..0.019 rows=5 loops=1)
                                                  Filter: (NOT s_8.is_deleted)
                                                  Buffers: shared hit=1
                                                  ->  Unique  (cost=31.89..33.94 rows=200 width=169) (actual time=0.016..0.018 rows=5 loops=1)
                                                        Buffers: shared hit=1
                                                        ->  Sort  (cost=31.89..32.92 rows=410 width=169) (actual time=0.016..0.017 rows=5 loops=1)
                                                              Sort Key: sat_region_1.hk_region, sat_region_1.load_datetime DESC
                                                              Sort Method: quicksort  Memory: 25kB
                                                              Buffers: shared hit=1
                                                              ->  Seq Scan on sat_region sat_region_1  (cost=0.00..14.10 rows=410 width=169) (actual time=0.001..0.002 rows=5 loops=1)
                                                                    Buffers: shared hit=1
                          ->  Hash Join  (cost=222.50..266.18 rows=977 width=258) (actual time=0.005..0.315 rows=1954 loops=283)
                                Hash Cond: (h_7.hk_part = s_9.hk_part)
                                Buffers: shared hit=5428
                                ->  Seq Scan on hub_part h_7  (cost=0.00..38.54 rows=1954 width=21) (actual time=0.000..0.060 rows=1954 loops=283)
                                      Buffers: shared hit=5377
                                ->  Hash  (cost=210.05..210.05 rows=996 width=17) (actual time=1.268..1.269 rows=1954 loops=1)
                                      Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 110kB
                                      Buffers: shared hit=51
                                      ->  Subquery Scan on s_9  (cost=180.15..210.05 rows=996 width=17) (actual time=0.735..1.049 rows=1954 loops=1)
                                            Filter: (NOT s_9.is_deleted)
                                            Buffers: shared hit=51
                                            ->  Unique  (cost=180.15..190.12 rows=1993 width=304) (actual time=0.734..0.932 rows=1954 loops=1)
                                                  Buffers: shared hit=51
                                                  ->  Sort  (cost=180.15..185.14 rows=1993 width=304) (actual time=0.734..0.801 rows=1959 loops=1)
                                                        Sort Key: sat_part.hk_part, sat_part.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 171kB
                                                        Buffers: shared hit=51
                                                        ->  Seq Scan on sat_part  (cost=0.00..70.93 rows=1993 width=304) (actual time=0.003..0.262 rows=1959 loops=1)
                                                              Buffers: shared hit=51
Planning Time: 1.385 ms
Execution Time: 116.225 ms
```

### dbt Q3 on data_vault (warm median 23.4 ms)

```
Limit  (cost=419.16..419.16 rows=2 width=44) (actual time=22.448..22.451 rows=3 loops=1)
  Buffers: shared hit=2649
  ->  Sort  (cost=419.16..419.16 rows=2 width=44) (actual time=22.448..22.450 rows=3 loops=1)
        Sort Key: (sum((s_2.l_extendedprice * ('1'::numeric - s_2.l_discount)))) DESC, s_1.o_orderdate
        Sort Method: quicksort  Memory: 25kB
        Buffers: shared hit=2649
        ->  GroupAggregate  (cost=419.09..419.15 rows=2 width=44) (actual time=22.435..22.441 rows=3 loops=1)
              Group Key: s_2.l_orderkey, s_1.o_orderdate, s_1.o_shippriority
              Buffers: shared hit=2649
              ->  Sort  (cost=419.09..419.09 rows=2 width=24) (actual time=22.430..22.433 rows=13 loops=1)
                    Sort Key: s_2.l_orderkey, s_1.o_orderdate, s_1.o_shippriority
                    Sort Method: quicksort  Memory: 25kB
                    Buffers: shared hit=2649
                    ->  Nested Loop  (cost=318.55..419.08 rows=2 width=24) (actual time=5.275..22.418 rows=13 loops=1)
                          Join Filter: (h_1.o_orderkey = s_2.l_orderkey)
                          Rows Removed by Join Filter: 51461
                          Buffers: shared hit=2649
                          ->  Nested Loop  (cost=96.33..129.15 rows=1 width=12) (actual time=0.748..6.769 rows=46 loops=1)
                                Join Filter: (h.c_custkey = s_1.o_custkey)
                                Rows Removed by Join Filter: 20834
                                Buffers: shared hit=989
                                ->  Nested Loop  (cost=43.13..59.75 rows=1 width=226) (actual time=0.222..0.467 rows=87 loops=1)
                                      Buffers: shared hit=277
                                      ->  Subquery Scan on s  (cost=42.86..51.45 rows=1 width=17) (actual time=0.204..0.310 rows=87 loops=1)
                                            Filter: ((NOT s.is_deleted) AND (s.c_mktsegment = 'BUILDING'::text))
                                            Rows Removed by Filter: 404
                                            Buffers: shared hit=16
                                            ->  Unique  (cost=42.86..45.31 rows=491 width=250) (actual time=0.203..0.277 rows=491 loops=1)
                                                  Buffers: shared hit=16
                                                  ->  Sort  (cost=42.86..44.08 rows=491 width=250) (actual time=0.203..0.224 rows=496 loops=1)
                                                        Sort Key: sat_customer.hk_customer, sat_customer.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 59kB
                                                        Buffers: shared hit=16
                                                        ->  Seq Scan on sat_customer  (cost=0.00..20.91 rows=491 width=250) (actual time=0.006..0.081 rows=496 loops=1)
                                                              Buffers: shared hit=16
                                      ->  Index Scan using idx_dbt_hub_customer_pk on hub_customer h  (cost=0.27..8.29 rows=1 width=21) (actual time=0.001..0.001 rows=1 loops=87)
                                            Index Cond: (hk_customer = s.hk_customer)
                                            Buffers: shared hit=261
                                ->  Hash Join  (cost=53.20..67.53 rows=83 width=202) (actual time=0.005..0.065 rows=240 loops=87)
                                      Hash Cond: (h_1.hk_orders = s_1.hk_orders)
                                      Buffers: shared hit=712
                                      ->  Seq Scan on hub_orders h_1  (cost=0.00..13.00 rows=500 width=21) (actual time=0.001..0.017 rows=510 loops=87)
                                            Buffers: shared hit=696
                                      ->  Hash  (cost=52.16..52.16 rows=83 width=29) (actual time=0.303..0.303 rows=240 loops=1)
                                            Buckets: 1024  Batches: 1  Memory Usage: 23kB
                                            Buffers: shared hit=16
                                            ->  Subquery Scan on s_1  (cost=43.41..52.16 rows=83 width=29) (actual time=0.190..0.270 rows=240 loops=1)
                                                  Filter: ((NOT s_1.is_deleted) AND (s_1.o_orderdate < '1995-03-15'::date))
                                                  Rows Removed by Filter: 270
                                                  Buffers: shared hit=16
                                                  ->  Unique  (cost=43.41..45.91 rows=500 width=248) (actual time=0.188..0.238 rows=510 loops=1)
                                                        Buffers: shared hit=16
                                                        ->  Sort  (cost=43.41..44.66 rows=500 width=248) (actual time=0.188..0.201 rows=518 loops=1)
                                                              Sort Key: sat_orders.hk_orders, sat_orders.load_datetime DESC
                                                              Sort Method: quicksort  Memory: 65kB
                                                              Buffers: shared hit=16
                                                              ->  Seq Scan on sat_orders  (cost=0.00..21.00 rows=500 width=248) (actual time=0.004..0.066 rows=518 loops=1)
                                                                    Buffers: shared hit=16
                          ->  Hash Join  (cost=222.22..282.43 rows=333 width=404) (actual time=0.031..0.307 rows=1119 loops=46)
                                Hash Cond: (l.hk_lineitem = s_2.hk_lineitem)
                                Buffers: shared hit=1660
                                ->  Seq Scan on link_lineitem l  (cost=0.00..54.96 rows=1996 width=17) (actual time=0.000..0.063 rows=2026 loops=46)
                                      Buffers: shared hit=1610
                                ->  Hash  (cost=217.97..217.97 rows=340 width=33) (actual time=1.391..1.391 rows=1119 loops=1)
                                      Buckets: 2048 (originally 1024)  Batches: 1 (originally 1)  Memory Usage: 89kB
                                      Buffers: shared hit=50
                                      ->  Subquery Scan on s_2  (cost=182.33..217.97 rows=340 width=33) (actual time=0.920..1.242 rows=1119 loops=1)
                                            Filter: ((NOT s_2.is_deleted) AND (s_2.l_shipdate > '1995-03-15'::date))
                                            Rows Removed by Filter: 907
                                            Buffers: shared hit=50
                                            ->  Unique  (cost=182.33..192.51 rows=2037 width=326) (actual time=0.918..1.104 rows=2026 loops=1)
                                                  Buffers: shared hit=50
                                                  ->  Sort  (cost=182.33..187.42 rows=2037 width=326) (actual time=0.917..0.969 rows=2038 loops=1)
                                                        Sort Key: sat_lineitem.hk_lineitem, sat_lineitem.load_datetime DESC
                                                        Sort Method: quicksort  Memory: 224kB
                                                        Buffers: shared hit=50
                                                        ->  Seq Scan on sat_lineitem  (cost=0.00..70.37 rows=2037 width=326) (actual time=0.003..0.366 rows=2038 loops=1)
                                                              Buffers: shared hit=50
Planning Time: 0.242 ms
Execution Time: 22.751 ms
```

### dbt Q5 on kimball (warm median 12.9 ms)

```
Sort  (cost=168.57..168.57 rows=1 width=64) (actual time=12.454..12.455 rows=3 loops=1)
  Sort Key: (sum(f.discounted_revenue)) DESC
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=58150
  ->  GroupAggregate  (cost=168.54..168.56 rows=1 width=64) (actual time=12.445..12.447 rows=3 loops=1)
        Group Key: s.n_name
        Buffers: shared hit=58150
        ->  Sort  (cost=168.54..168.54 rows=1 width=52) (actual time=12.441..12.442 rows=4 loops=1)
              Sort Key: s.n_name
              Sort Method: quicksort  Memory: 25kB
              Buffers: shared hit=58150
              ->  Nested Loop  (cost=89.44..168.53 rows=1 width=52) (actual time=5.244..12.433 rows=4 loops=1)
                    Join Filter: (f.supplier_sk = s.supplier_sk)
                    Rows Removed by Join Filter: 5277
                    Buffers: shared hit=58150
                    ->  Hash Join  (cost=89.16..128.23 rows=25 width=96) (actual time=0.379..1.020 rows=9753 loops=1)
                          Hash Cond: (c.n_nationkey = s.n_nationkey)
                          Buffers: shared hit=96
                          ->  Seq Scan on dim_customer c  (cost=0.00..36.96 rows=496 width=36) (actual time=0.004..0.056 rows=496 loops=1)
                                Buffers: shared hit=32
                          ->  Hash  (cost=89.04..89.04 rows=10 width=68) (actual time=0.361..0.361 rows=450 loops=1)
                                Buckets: 1024  Batches: 1  Memory Usage: 43kB
                                Buffers: shared hit=64
                                ->  Seq Scan on dim_supplier s  (cost=0.00..89.04 rows=10 width=68) (actual time=0.009..0.307 rows=450 loops=1)
                                      Filter: (r_name = 'ASIA'::text)
                                      Rows Removed by Filter: 1553
                                      Buffers: shared hit=64
                    ->  Index Scan using idx_dbt_fact_lineitem_cust on fact_lineitem f  (cost=0.28..1.60 rows=1 width=84) (actual time=0.001..0.001 rows=1 loops=9753)
                          Index Cond: (customer_sk = c.customer_sk)
                          Filter: ((o_orderdate >= '1994-01-01'::date) AND (o_orderdate < '1995-01-01'::date))
                          Rows Removed by Filter: 4
                          Buffers: shared hit=58054
Planning Time: 0.106 ms
Execution Time: 12.540 ms
```

