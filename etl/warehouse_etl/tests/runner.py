from warehouse_etl import db


ASSERTIONS = [
    {"name": "stg_region PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT r_regionkey FROM staging.stg_region GROUP BY 1 HAVING r_regionkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_nation PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT n_nationkey FROM staging.stg_nation GROUP BY 1 HAVING n_nationkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_supplier PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT s_suppkey FROM staging.stg_supplier GROUP BY 1 HAVING s_suppkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_customer PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT c_custkey FROM staging.stg_customer GROUP BY 1 HAVING c_custkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_part PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT p_partkey FROM staging.stg_part GROUP BY 1 HAVING p_partkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_partsupp PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT ps_partkey, ps_suppkey FROM staging.stg_partsupp GROUP BY 1, 2 HAVING ps_partkey IS NULL OR ps_suppkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_orders PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT o_orderkey FROM staging.stg_orders GROUP BY 1 HAVING o_orderkey IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_lineitem PK unique & not_null", "sql": "SELECT COUNT(*) AS bad FROM (SELECT l_orderkey, l_linenumber FROM staging.stg_lineitem GROUP BY 1, 2 HAVING l_orderkey IS NULL OR l_linenumber IS NULL OR COUNT(*) > 1) t"},
    {"name": "stg_orders.o_orderstatus accepted_values (O,F,P)", "sql": "SELECT COUNT(*) AS bad FROM staging.stg_orders WHERE o_orderstatus NOT IN ('O', 'F', 'P')"},
    {"name": "stg_lineitem.l_returnflag accepted_values (R,A,N)", "sql": "SELECT COUNT(*) AS bad FROM staging.stg_lineitem WHERE l_returnflag NOT IN ('R', 'A', 'N')"},
    {"name": "stg_lineitem.l_linestatus accepted_values (O,F)", "sql": "SELECT COUNT(*) AS bad FROM staging.stg_lineitem WHERE l_linestatus NOT IN ('O', 'F')"},
    {"name": "edw_3nf.orders -> customer relationship", "sql": "SELECT COUNT(*) AS bad FROM edw_3nf.orders o LEFT JOIN edw_3nf.customer c ON c.c_custkey = o.o_custkey WHERE c.c_custkey IS NULL"},
    {"name": "edw_3nf.lineitem -> orders relationship", "sql": "SELECT COUNT(*) AS bad FROM edw_3nf.lineitem l LEFT JOIN edw_3nf.orders o ON o.o_orderkey = l.l_orderkey WHERE o.o_orderkey IS NULL"},
    {"name": "edw_3nf.lineitem -> partsupp relationship", "sql": "SELECT COUNT(*) AS bad FROM edw_3nf.lineitem l LEFT JOIN edw_3nf.partsupp ps ON ps.ps_partkey = l.l_partkey AND ps.ps_suppkey = l.l_suppkey WHERE ps.ps_partkey IS NULL"},
    {"name": "kimball.dim_customer single active row per BK", "sql": "SELECT COUNT(*) AS bad FROM (SELECT c_custkey FROM marts_kimball.dim_customer WHERE is_current GROUP BY 1 HAVING COUNT(*) > 1) t"},
    {"name": "kimball.dim_supplier single active row per BK", "sql": "SELECT COUNT(*) AS bad FROM (SELECT s_suppkey FROM marts_kimball.dim_supplier WHERE is_current GROUP BY 1 HAVING COUNT(*) > 1) t"},
    {"name": "kimball.dim_part single active row per BK", "sql": "SELECT COUNT(*) AS bad FROM (SELECT p_partkey FROM marts_kimball.dim_part WHERE is_current GROUP BY 1 HAVING COUNT(*) > 1) t"},
    {"name": "kimball.fact_lineitem -> dim_customer relationship", "sql": "SELECT COUNT(*) AS bad FROM marts_kimball.fact_lineitem f LEFT JOIN marts_kimball.dim_customer d ON d.customer_sk = f.customer_sk WHERE d.customer_sk IS NULL"},
    {"name": "kimball.fact_lineitem -> dim_supplier relationship", "sql": "SELECT COUNT(*) AS bad FROM marts_kimball.fact_lineitem f LEFT JOIN marts_kimball.dim_supplier d ON d.supplier_sk = f.supplier_sk WHERE d.supplier_sk IS NULL"},
    {"name": "kimball.fact_lineitem -> dim_part relationship", "sql": "SELECT COUNT(*) AS bad FROM marts_kimball.fact_lineitem f LEFT JOIN marts_kimball.dim_part d ON d.part_sk = f.part_sk WHERE d.part_sk IS NULL"},
    {"name": "kimball.fact_lineitem -> dim_date (ship_date)", "sql": "SELECT COUNT(*) AS bad FROM marts_kimball.fact_lineitem f LEFT JOIN marts_kimball.dim_date d ON d.date_key = f.ship_date_key WHERE d.date_key IS NULL"},
    {"name": "raw_vault.hub_customer hk unique", "sql": "SELECT COUNT(*) AS bad FROM (SELECT hk_customer FROM raw_vault.hub_customer GROUP BY 1 HAVING COUNT(*) > 1) t"},
    {"name": "raw_vault.hub_orders hk unique", "sql": "SELECT COUNT(*) AS bad FROM (SELECT hk_orders FROM raw_vault.hub_orders GROUP BY 1 HAVING COUNT(*) > 1) t"},
    {"name": "raw_vault.link_lineitem -> hub_orders", "sql": "SELECT COUNT(*) AS bad FROM raw_vault.link_lineitem l LEFT JOIN raw_vault.hub_orders h ON h.hk_orders = l.hk_orders WHERE h.hk_orders IS NULL"},
    {"name": "raw_vault.link_order_customer -> hub_customer", "sql": "SELECT COUNT(*) AS bad FROM raw_vault.link_order_customer l LEFT JOIN raw_vault.hub_customer h ON h.hk_customer = l.hk_customer WHERE h.hk_customer IS NULL"},
]

KPI_PARITY_SQL = """
  WITH inmon_kpi AS (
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
  ),
  kimball_kpi AS (
    SELECT
      'kimball'::TEXT AS architecture,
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
  dv_kpi AS (
    SELECT
      'data_vault'::TEXT AS architecture,
      (SELECT COUNT(*) FROM business_vault.vw_orders)::BIGINT AS active_order_count,
      COUNT(*)::BIGINT AS active_lineitem_count,
      COALESCE(SUM(l_extendedprice), 0)::NUMERIC(18,2) AS gross_extended_price,
      COALESCE(SUM(discounted_revenue), 0)::NUMERIC(18,4) AS discounted_revenue,
      COALESCE(SUM(net_taxed_charge), 0)::NUMERIC(18,4) AS net_taxed_charge,
      COALESCE(SUM(total_supply_cost), 0)::NUMERIC(18,4) AS total_supply_cost,
      (SELECT COUNT(*) FROM business_vault.vw_customer)::BIGINT AS active_customer_count,
      (SELECT COUNT(*) FROM business_vault.vw_supplier)::BIGINT AS active_supplier_count
    FROM business_vault.vw_sales_analytics
  )
  SELECT * FROM inmon_kpi
  UNION ALL
  SELECT * FROM kimball_kpi
  UNION ALL
  SELECT * FROM dv_kpi
  ORDER BY architecture;
"""

KPI_FIELDS = (
    "active_order_count",
    "active_lineitem_count",
    "gross_extended_price",
    "discounted_revenue",
    "net_taxed_charge",
    "total_supply_cost",
    "active_customer_count",
    "active_supplier_count",
)


def run(conn) -> dict:
    failures = []
    passed = 0
    for assertion in ASSERTIONS:
        result = db.query(conn, assertion["sql"])
        bad = int(result[0]["bad"] or 0)
        if bad == 0:
            passed += 1
        else:
            failures.append(f"{assertion['name']}: {bad} failing rows")

    kpis = db.query(conn, KPI_PARITY_SQL)
    if len(kpis) != 3:
        raise AssertionError(
            "Expected 3 KPI rows (inmon, kimball, data_vault), "
            f"got {len(kpis)}"
        )
    by_arch = {row["architecture"]: row for row in kpis}
    ref = by_arch["inmon"]
    if int(ref["active_order_count"] or 0) <= 0:
        raise AssertionError("active_order_count must be > 0")
    if int(ref["active_lineitem_count"] or 0) <= 0:
        raise AssertionError("active_lineitem_count must be > 0")

    for architecture in ("kimball", "data_vault"):
        current = by_arch[architecture]
        for field in KPI_FIELDS:
            ref_value = float(ref[field])
            current_value = float(current[field])
            if abs(ref_value - current_value) > 0.0001:
                failures.append(
                    f"KPI parity mismatch [{field}]: inmon={ref[field]} "
                    f"vs {architecture}={current[field]}"
                )
    return {
        "passed": passed,
        "total_assertions": len(ASSERTIONS),
        "failures": failures,
        "kpis": kpis,
    }
