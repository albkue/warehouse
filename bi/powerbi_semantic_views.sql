-- Power BI semantic layer. Recreated at the end of every `build`
-- (marts are rebuilt with DROP ... CASCADE, which drops dependent views).

CREATE SCHEMA IF NOT EXISTS bi;

CREATE OR REPLACE VIEW bi.vw_kpi_by_architecture AS
SELECT
  'inmon'::TEXT AS architecture,
  (SELECT COUNT(*) FROM edw_3nf.orders WHERE NOT is_deleted)::BIGINT AS active_order_count,
  COUNT(*)::BIGINT AS active_lineitem_count,
  COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2) AS gross_extended_price,
  COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4) AS discounted_revenue,
  COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4) AS net_taxed_charge,
  COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4) AS total_supply_cost,
  (SELECT COUNT(*) FROM edw_3nf.customer WHERE NOT is_deleted)::BIGINT AS active_customer_count,
  (SELECT COUNT(*) FROM edw_3nf.supplier WHERE NOT is_deleted)::BIGINT AS active_supplier_count
FROM marts_inmon.mart_finance_supply_chain
UNION ALL
SELECT
  'kimball',
  (SELECT COUNT(*) FROM marts_kimball.fact_orders)::BIGINT,
  COUNT(*)::BIGINT,
  COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2),
  COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4),
  COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4),
  COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4),
  (SELECT COUNT(*) FROM marts_kimball.dim_customer WHERE is_current)::BIGINT,
  (SELECT COUNT(*) FROM marts_kimball.dim_supplier WHERE is_current)::BIGINT
FROM marts_kimball.fact_lineitem
UNION ALL
SELECT
  'data_vault',
  (SELECT COUNT(*) FROM business_vault.vw_orders)::BIGINT,
  COUNT(*)::BIGINT,
  COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2),
  COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4),
  COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4),
  COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4),
  (SELECT COUNT(*) FROM business_vault.vw_customer)::BIGINT,
  (SELECT COUNT(*) FROM business_vault.vw_supplier)::BIGINT
FROM business_vault.vw_sales_analytics;

CREATE OR REPLACE VIEW bi.vw_kpi_architecture_comparison AS
SELECT
  kpi,
  inmon,
  kimball,
  data_vault,
  (GREATEST(inmon, kimball, data_vault) - LEAST(inmon, kimball, data_vault)) AS max_variance
FROM (
  SELECT
    v.kpi,
    MAX(v.val) FILTER (WHERE k.architecture = 'inmon')      AS inmon,
    MAX(v.val) FILTER (WHERE k.architecture = 'kimball')    AS kimball,
    MAX(v.val) FILTER (WHERE k.architecture = 'data_vault') AS data_vault
  FROM bi.vw_kpi_by_architecture k
  CROSS JOIN LATERAL (VALUES
    ('active_order_count',     k.active_order_count::NUMERIC),
    ('active_lineitem_count',  k.active_lineitem_count::NUMERIC),
    ('gross_extended_price',   k.gross_extended_price::NUMERIC),
    ('discounted_revenue',     k.discounted_revenue::NUMERIC),
    ('net_taxed_charge',       k.net_taxed_charge::NUMERIC),
    ('total_supply_cost',      k.total_supply_cost::NUMERIC),
    ('active_customer_count',  k.active_customer_count::NUMERIC),
    ('active_supplier_count',  k.active_supplier_count::NUMERIC)
  ) AS v(kpi, val)
  GROUP BY v.kpi
) t;

CREATE OR REPLACE VIEW bi.vw_revenue_by_region_segment AS
SELECT
  customer_region,
  c_mktsegment,
  COUNT(DISTINCT l_orderkey) AS order_count,
  COUNT(*) AS lineitem_count,
  SUM(discounted_revenue)::NUMERIC(18,4) AS discounted_revenue
FROM marts_inmon.mart_sales
GROUP BY customer_region, c_mktsegment;

CREATE OR REPLACE VIEW bi.vw_revenue_by_month AS
SELECT
  d.year_num,
  d.month_num,
  COUNT(*) AS order_count,
  SUM(f.discounted_revenue)::NUMERIC(18,4) AS discounted_revenue,
  SUM(f.net_taxed_charge)::NUMERIC(18,4) AS net_taxed_charge
FROM marts_kimball.fact_orders f
JOIN marts_kimball.dim_date d ON d.date_key = f.order_date_key
GROUP BY d.year_num, d.month_num;
