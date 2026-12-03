# Power BI Desktop Guide — TPC-H Multi-Architecture Warehouse

## Connect

1. Make sure the stack is up: `docker compose up -d postgres-warehouse`.
2. Double-click [warehouse_tpch.pbids](./warehouse_tpch.pbids) (server `localhost:15433`, database `warehouse`).
3. Choose **Database** authentication: user `warehouse`, password `warehouse_pass` (see `.env.example`).
4. Import these objects:

| Purpose | Objects |
| :--- | :--- |
| Cross-architecture parity (start here) | `bi.vw_kpi_architecture_comparison`, `bi.vw_kpi_by_architecture` |
| Inmon Sales / Finance marts | `bi.vw_revenue_by_region_segment`, `marts_inmon.mart_sales`, `marts_inmon.mart_finance_supply_chain` |
| Kimball star schema | `marts_kimball.fact_lineitem`, `fact_orders`, `dim_customer`, `dim_supplier`, `dim_part`, `dim_date`, `bi.vw_revenue_by_month` |
| Data Vault presentation | `business_vault.vw_sales_analytics` |

> Power BI's PostgreSQL connector needs the Npgsql provider. Install it if Power BI prompts for it.

## Kimball star-schema relationships

Create these in the model view (many-to-one, single direction). Filter SCD2 dimensions to `is_current = TRUE`, or keep all versions and relate on the surrogate key.

| From (fact) | To (dimension) |
| :--- | :--- |
| `fact_lineitem[customer_sk]` | `dim_customer[customer_sk]` |
| `fact_lineitem[supplier_sk]` | `dim_supplier[supplier_sk]` |
| `fact_lineitem[part_sk]` | `dim_part[part_sk]` |
| `fact_lineitem[order_date_key]` | `dim_date[date_key]` (active) |
| `fact_lineitem[ship_date_key]` | `dim_date[date_key]` (inactive; use `USERELATIONSHIP`) |
| `fact_lineitem[commit_date_key]` | `dim_date[date_key]` (inactive) |
| `fact_lineitem[receipt_date_key]` | `dim_date[date_key]` (inactive) |

## DAX verification measures

```dax
Discounted Revenue = SUMX(fact_lineitem, fact_lineitem[l_extendedprice] * (1 - fact_lineitem[l_discount]))
Net Taxed Charge   = SUMX(fact_lineitem, fact_lineitem[l_extendedprice] * (1 - fact_lineitem[l_discount]) * (1 + fact_lineitem[l_tax]))
Active Lineitems   = COUNTROWS(fact_lineitem)
Revenue by Ship Date = CALCULATE([Discounted Revenue], USERELATIONSHIP(fact_lineitem[ship_date_key], dim_date[date_key]))
```

The `Discounted Revenue` measure must equal the `discounted_revenue` row of `bi.vw_kpi_architecture_comparison` for all three architectures.

## Observed parity (live TPC-H CDC, `TPCH_SCALE_MODE=dev`)

Output of `SELECT * FROM bi.vw_kpi_architecture_comparison ORDER BY kpi`:

| kpi | inmon | kimball | data_vault | max_variance |
| :--- | ---: | ---: | ---: | ---: |
| active_customer_count | 491 | 491 | 491 | 0 |
| active_lineitem_count | 2012 | 2012 | 2012 | 0 |
| active_order_count | 507 | 507 | 507 | 0 |
| active_supplier_count | 2000 | 2000 | 2000 | 0 |
| discounted_revenue | 67144856.7325 | 67144856.7325 | 67144856.7325 | 0.0000 |
| gross_extended_price | 70696828.84 | 70696828.84 | 70696828.84 | 0.00 |
| net_taxed_charge | 69842813.2273 | 69842813.2273 | 69842813.2273 | 0.0000 |
| total_supply_cost | 25255293.8600 | 25255293.8600 | 25255293.8600 | 0.0000 |

The views are recreated at the end of every `python -m warehouse_etl.cli build`, so refresh the Power BI dataset after each pipeline run.
