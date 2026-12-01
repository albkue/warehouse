SELECT 'raw_cdc.cdc_events' t, COUNT(*) FROM raw_cdc.cdc_events
UNION ALL SELECT 'edw_3nf.orders', COUNT(*) FROM edw_3nf.orders
UNION ALL SELECT 'edw_3nf.lineitem', COUNT(*) FROM edw_3nf.lineitem
UNION ALL SELECT 'marts_inmon.mart_sales', COUNT(*) FROM marts_inmon.mart_sales
UNION ALL SELECT 'marts_kimball.dim_customer', COUNT(*) FROM marts_kimball.dim_customer
UNION ALL SELECT 'marts_kimball.dim_supplier', COUNT(*) FROM marts_kimball.dim_supplier
UNION ALL SELECT 'marts_kimball.dim_part', COUNT(*) FROM marts_kimball.dim_part
UNION ALL SELECT 'marts_kimball.fact_lineitem', COUNT(*) FROM marts_kimball.fact_lineitem
UNION ALL SELECT 'raw_vault.hub_customer', COUNT(*) FROM raw_vault.hub_customer
UNION ALL SELECT 'raw_vault.link_lineitem', COUNT(*) FROM raw_vault.link_lineitem
UNION ALL SELECT 'raw_vault.sat_customer', COUNT(*) FROM raw_vault.sat_customer
UNION ALL SELECT 'raw_vault.sat_orders', COUNT(*) FROM raw_vault.sat_orders
UNION ALL SELECT 'raw_vault.sat_lineitem', COUNT(*) FROM raw_vault.sat_lineitem
UNION ALL SELECT 'business_vault.pit_customer', COUNT(*) FROM business_vault.pit_customer
ORDER BY 1;
