WITH inmon_kpi AS (
  SELECT
    (SELECT COUNT(*) FROM {{ ref('edw_orders') }} WHERE NOT is_deleted)::BIGINT AS active_order_count,
    COUNT(*)::BIGINT AS active_lineitem_count,
    COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2) AS gross_extended_price,
    COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4) AS discounted_revenue,
    COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4) AS net_taxed_charge,
    COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4) AS total_supply_cost,
    (SELECT COUNT(*) FROM {{ ref('edw_customer') }} WHERE NOT is_deleted)::BIGINT AS active_customer_count,
    (SELECT COUNT(*) FROM {{ ref('edw_supplier') }} WHERE NOT is_deleted)::BIGINT AS active_supplier_count
  FROM {{ ref('mart_finance_supply_chain') }}
),
kimball_kpi AS (
  SELECT
    (SELECT COUNT(*) FROM {{ ref('fact_orders') }})::BIGINT AS active_order_count,
    COUNT(*)::BIGINT AS active_lineitem_count,
    COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2) AS gross_extended_price,
    COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4) AS discounted_revenue,
    COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4) AS net_taxed_charge,
    COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4) AS total_supply_cost,
    (SELECT COUNT(*) FROM {{ ref('dim_customer') }} WHERE is_current)::BIGINT AS active_customer_count,
    (SELECT COUNT(*) FROM {{ ref('dim_supplier') }} WHERE is_current)::BIGINT AS active_supplier_count
  FROM {{ ref('fact_lineitem') }}
),
dv_kpi AS (
  SELECT
    (SELECT COUNT(*) FROM {{ ref('vw_orders') }})::BIGINT AS active_order_count,
    COUNT(*)::BIGINT AS active_lineitem_count,
    COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2) AS gross_extended_price,
    COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4) AS discounted_revenue,
    COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4) AS net_taxed_charge,
    COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4) AS total_supply_cost,
    (SELECT COUNT(*) FROM {{ ref('vw_customer') }})::BIGINT AS active_customer_count,
    (SELECT COUNT(*) FROM {{ ref('vw_supplier') }})::BIGINT AS active_supplier_count
  FROM {{ ref('vw_sales_analytics') }}
)
SELECT 'kimball' AS compared_to_inmon, k.*
FROM kimball_kpi k
CROSS JOIN inmon_kpi i
WHERE k.active_order_count IS DISTINCT FROM i.active_order_count
   OR k.active_lineitem_count IS DISTINCT FROM i.active_lineitem_count
   OR k.gross_extended_price IS DISTINCT FROM i.gross_extended_price
   OR k.discounted_revenue IS DISTINCT FROM i.discounted_revenue
   OR k.net_taxed_charge IS DISTINCT FROM i.net_taxed_charge
   OR k.total_supply_cost IS DISTINCT FROM i.total_supply_cost
   OR k.active_customer_count IS DISTINCT FROM i.active_customer_count
   OR k.active_supplier_count IS DISTINCT FROM i.active_supplier_count
UNION ALL
SELECT 'data_vault' AS compared_to_inmon, d.*
FROM dv_kpi d
CROSS JOIN inmon_kpi i
WHERE d.active_order_count IS DISTINCT FROM i.active_order_count
   OR d.active_lineitem_count IS DISTINCT FROM i.active_lineitem_count
   OR d.gross_extended_price IS DISTINCT FROM i.gross_extended_price
   OR d.discounted_revenue IS DISTINCT FROM i.discounted_revenue
   OR d.net_taxed_charge IS DISTINCT FROM i.net_taxed_charge
   OR d.total_supply_cost IS DISTINCT FROM i.total_supply_cost
   OR d.active_customer_count IS DISTINCT FROM i.active_customer_count
   OR d.active_supplier_count IS DISTINCT FROM i.active_supplier_count
