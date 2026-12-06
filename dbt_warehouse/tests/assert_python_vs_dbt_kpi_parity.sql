WITH python_kpi AS (
  SELECT
    (SELECT COUNT(*) FROM marts_kimball.fact_orders)::BIGINT AS active_order_count,
    COUNT(*)::BIGINT AS active_lineitem_count,
    COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2) AS gross_extended_price,
    COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4) AS discounted_revenue,
    COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4) AS net_taxed_charge,
    COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4) AS total_supply_cost,
    (SELECT COUNT(*) FROM marts_kimball.dim_customer WHERE is_current)::BIGINT AS active_customer_count,
    (SELECT COUNT(*) FROM marts_kimball.dim_supplier WHERE is_current)::BIGINT AS active_supplier_count
  FROM marts_kimball.fact_lineitem
),
dbt_kpi AS (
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
)
SELECT d.*
FROM dbt_kpi d
CROSS JOIN python_kpi m
WHERE d.active_order_count IS DISTINCT FROM m.active_order_count
   OR d.active_lineitem_count IS DISTINCT FROM m.active_lineitem_count
   OR d.gross_extended_price IS DISTINCT FROM m.gross_extended_price
   OR d.discounted_revenue IS DISTINCT FROM m.discounted_revenue
   OR d.net_taxed_charge IS DISTINCT FROM m.net_taxed_charge
   OR d.total_supply_cost IS DISTINCT FROM m.total_supply_cost
   OR d.active_customer_count IS DISTINCT FROM m.active_customer_count
   OR d.active_supplier_count IS DISTINCT FROM m.active_supplier_count
