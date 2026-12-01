db = require "db"
dv = require "transform.dv_macros"

-- Data Vault 2.0 (MoonScript Macros):
--   Stage Views  -> raw_vault.stg_dv_*
--   Raw Vault    -> 6 Hubs, 6 Links, 8 Satellites (strictly insert-only)
--   Business Vault -> pit_customer, bridge_order_lineitem, virtual presentation views

STAGE_SPECS = {
  {
    name: "stg_dv_region"
    deps: { "staging.stg_region" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_region"
    hashes: {
      {name: "hk_region", cols: {"r_regionkey"}}
    }
    hashdiffs: {
      {name: "hd_region", cols: {"r_name", "r_comment"}}
    }
  }
  {
    name: "stg_dv_nation"
    deps: { "staging.stg_nation" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_nation"
    hashes: {
      {name: "hk_nation", cols: {"n_nationkey"}}
      {name: "hk_region", cols: {"n_regionkey"}}
      {name: "hk_nation_region", cols: {"n_nationkey", "n_regionkey"}}
    }
    hashdiffs: {
      {name: "hd_nation", cols: {"n_name", "n_regionkey", "n_comment"}}
    }
  }
  {
    name: "stg_dv_supplier"
    deps: { "staging.stg_supplier" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_supplier"
    hashes: {
      {name: "hk_supplier", cols: {"s_suppkey"}}
      {name: "hk_nation", cols: {"s_nationkey"}}
      {name: "hk_supplier_nation", cols: {"s_suppkey", "s_nationkey"}}
    }
    hashdiffs: {
      {name: "hd_supplier", cols: {"s_name", "s_address", "s_nationkey", "s_phone", "s_acctbal", "s_comment"}}
    }
  }
  {
    name: "stg_dv_customer"
    deps: { "staging.stg_customer" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_customer"
    hashes: {
      {name: "hk_customer", cols: {"c_custkey"}}
      {name: "hk_nation", cols: {"c_nationkey"}}
      {name: "hk_customer_nation", cols: {"c_custkey", "c_nationkey"}}
    }
    hashdiffs: {
      {name: "hd_customer", cols: {"c_name", "c_address", "c_nationkey", "c_phone", "c_acctbal", "c_mktsegment", "c_comment"}}
    }
  }
  {
    name: "stg_dv_part"
    deps: { "staging.stg_part" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_part"
    hashes: {
      {name: "hk_part", cols: {"p_partkey"}}
    }
    hashdiffs: {
      {name: "hd_part", cols: {"p_name", "p_mfgr", "p_brand", "p_type", "p_size", "p_container", "p_retailprice", "p_comment"}}
    }
  }
  {
    name: "stg_dv_partsupp"
    deps: { "staging.stg_partsupp" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_partsupp"
    hashes: {
      {name: "hk_part", cols: {"ps_partkey"}}
      {name: "hk_supplier", cols: {"ps_suppkey"}}
      {name: "hk_partsupp", cols: {"ps_partkey", "ps_suppkey"}}
    }
    hashdiffs: {
      {name: "hd_partsupp", cols: {"ps_availqty", "ps_supplycost", "ps_comment"}}
    }
  }
  {
    name: "stg_dv_orders"
    deps: { "staging.stg_orders" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_orders"
    hashes: {
      {name: "hk_orders", cols: {"o_orderkey"}}
      {name: "hk_customer", cols: {"o_custkey"}}
      {name: "hk_order_customer", cols: {"o_orderkey", "o_custkey"}}
    }
    hashdiffs: {
      {name: "hd_orders", cols: {"o_custkey", "o_orderstatus", "o_totalprice", "o_orderdate", "o_orderpriority", "o_clerk", "o_shippriority", "o_comment"}}
    }
  }
  {
    name: "stg_dv_lineitem"
    deps: { "staging.stg_lineitem" }
    source_sql: "SELECT *, event_ts AS load_datetime, 'tpch_cdc'::TEXT AS record_source FROM staging.stg_lineitem"
    hashes: {
      {name: "hk_orders", cols: {"l_orderkey"}}
      {name: "hk_part", cols: {"l_partkey"}}
      {name: "hk_supplier", cols: {"l_suppkey"}}
      {name: "hk_partsupp", cols: {"l_partkey", "l_suppkey"}}
      {name: "hk_lineitem", cols: {"l_orderkey", "l_linenumber", "l_partkey", "l_suppkey"}}
    }
    hashdiffs: {
      {name: "hd_lineitem", cols: {"l_partkey", "l_suppkey", "l_quantity", "l_extendedprice", "l_discount", "l_tax", "l_returnflag", "l_linestatus", "l_shipdate", "l_commitdate", "l_receiptdate", "l_shipinstruct", "l_shipmode", "l_comment"}}
    }
  }
}

HUB_SPECS = {
  {name: "hub_region",   hashkey: "hk_region",   business_keys: {{name: "r_regionkey", sql_type: "INTEGER"}}, source_relation: "raw_vault.stg_dv_region",   deps: {"dv.stg_dv_region"}}
  {name: "hub_nation",   hashkey: "hk_nation",   business_keys: {{name: "n_nationkey", sql_type: "INTEGER"}}, source_relation: "raw_vault.stg_dv_nation",   deps: {"dv.stg_dv_nation"}}
  {name: "hub_supplier", hashkey: "hk_supplier", business_keys: {{name: "s_suppkey",   sql_type: "INTEGER"}}, source_relation: "raw_vault.stg_dv_supplier", deps: {"dv.stg_dv_supplier"}}
  {name: "hub_customer", hashkey: "hk_customer", business_keys: {{name: "c_custkey",   sql_type: "INTEGER"}}, source_relation: "raw_vault.stg_dv_customer", deps: {"dv.stg_dv_customer"}}
  {name: "hub_part",     hashkey: "hk_part",     business_keys: {{name: "p_partkey",   sql_type: "INTEGER"}}, source_relation: "raw_vault.stg_dv_part",     deps: {"dv.stg_dv_part"}}
  {name: "hub_orders",   hashkey: "hk_orders",   business_keys: {{name: "o_orderkey",  sql_type: "INTEGER"}}, source_relation: "raw_vault.stg_dv_orders",   deps: {"dv.stg_dv_orders"}}
}

LINK_SPECS = {
  {name: "link_nation_region",   hashkey: "hk_nation_region",   fks: {"hk_nation", "hk_region"},                           source_relation: "raw_vault.stg_dv_nation",   deps: {"dv.hub_nation", "dv.hub_region"}}
  {name: "link_supplier_nation", hashkey: "hk_supplier_nation", fks: {"hk_supplier", "hk_nation"},                         source_relation: "raw_vault.stg_dv_supplier", deps: {"dv.hub_supplier", "dv.hub_nation"}}
  {name: "link_customer_nation", hashkey: "hk_customer_nation", fks: {"hk_customer", "hk_nation"},                         source_relation: "raw_vault.stg_dv_customer", deps: {"dv.hub_customer", "dv.hub_nation"}}
  {name: "link_partsupp",        hashkey: "hk_partsupp",        fks: {"hk_part", "hk_supplier"},                           source_relation: "raw_vault.stg_dv_partsupp", deps: {"dv.hub_part", "dv.hub_supplier"}}
  {name: "link_order_customer",  hashkey: "hk_order_customer",  fks: {"hk_orders", "hk_customer"},                         source_relation: "raw_vault.stg_dv_orders",   deps: {"dv.hub_orders", "dv.hub_customer"}}
  {name: "link_lineitem",        hashkey: "hk_lineitem",        fks: {"hk_orders", "hk_part", "hk_supplier", "hk_partsupp"}, source_relation: "raw_vault.stg_dv_lineitem", deps: {"dv.hub_orders", "dv.hub_part", "dv.hub_supplier", "dv.link_partsupp"}}
}

SAT_SPECS = {
  {
    name: "sat_region"
    parent_hashkey: "hk_region"
    hashdiff: "hd_region"
    source_relation: "raw_vault.stg_dv_region"
    deps: {"dv.hub_region"}
    payload: {
      {name: "r_name",    sql_type: "VARCHAR(25)"}
      {name: "r_comment", sql_type: "VARCHAR(152)"}
    }
  }
  {
    name: "sat_nation"
    parent_hashkey: "hk_nation"
    hashdiff: "hd_nation"
    source_relation: "raw_vault.stg_dv_nation"
    deps: {"dv.hub_nation"}
    payload: {
      {name: "n_name",      sql_type: "VARCHAR(25)"}
      {name: "n_regionkey", sql_type: "INTEGER"}
      {name: "n_comment",   sql_type: "VARCHAR(152)"}
    }
  }
  {
    name: "sat_supplier"
    parent_hashkey: "hk_supplier"
    hashdiff: "hd_supplier"
    source_relation: "raw_vault.stg_dv_supplier"
    deps: {"dv.hub_supplier"}
    payload: {
      {name: "s_name",      sql_type: "VARCHAR(25)"}
      {name: "s_address",   sql_type: "VARCHAR(40)"}
      {name: "s_nationkey", sql_type: "INTEGER"}
      {name: "s_phone",     sql_type: "VARCHAR(15)"}
      {name: "s_acctbal",   sql_type: "NUMERIC(15,2)"}
      {name: "s_comment",   sql_type: "VARCHAR(101)"}
    }
  }
  {
    name: "sat_customer"
    parent_hashkey: "hk_customer"
    hashdiff: "hd_customer"
    source_relation: "raw_vault.stg_dv_customer"
    deps: {"dv.hub_customer"}
    payload: {
      {name: "c_name",       sql_type: "VARCHAR(25)"}
      {name: "c_address",    sql_type: "VARCHAR(40)"}
      {name: "c_nationkey",  sql_type: "INTEGER"}
      {name: "c_phone",      sql_type: "VARCHAR(15)"}
      {name: "c_acctbal",    sql_type: "NUMERIC(15,2)"}
      {name: "c_mktsegment", sql_type: "VARCHAR(10)"}
      {name: "c_comment",    sql_type: "VARCHAR(117)"}
    }
  }
  {
    name: "sat_part"
    parent_hashkey: "hk_part"
    hashdiff: "hd_part"
    source_relation: "raw_vault.stg_dv_part"
    deps: {"dv.hub_part"}
    payload: {
      {name: "p_name",        sql_type: "VARCHAR(55)"}
      {name: "p_mfgr",        sql_type: "VARCHAR(25)"}
      {name: "p_brand",       sql_type: "VARCHAR(10)"}
      {name: "p_type",        sql_type: "VARCHAR(25)"}
      {name: "p_size",        sql_type: "INTEGER"}
      {name: "p_container",   sql_type: "VARCHAR(10)"}
      {name: "p_retailprice", sql_type: "NUMERIC(15,2)"}
      {name: "p_comment",     sql_type: "VARCHAR(23)"}
    }
  }
  {
    name: "sat_partsupp"
    parent_hashkey: "hk_partsupp"
    hashdiff: "hd_partsupp"
    source_relation: "raw_vault.stg_dv_partsupp"
    deps: {"dv.link_partsupp"}
    payload: {
      {name: "ps_partkey",    sql_type: "INTEGER"}
      {name: "ps_suppkey",    sql_type: "INTEGER"}
      {name: "ps_availqty",   sql_type: "INTEGER"}
      {name: "ps_supplycost", sql_type: "NUMERIC(15,2)"}
      {name: "ps_comment",    sql_type: "VARCHAR(199)"}
    }
  }
  {
    name: "sat_orders"
    parent_hashkey: "hk_orders"
    hashdiff: "hd_orders"
    source_relation: "raw_vault.stg_dv_orders"
    deps: {"dv.hub_orders"}
    payload: {
      {name: "o_custkey",       sql_type: "INTEGER"}
      {name: "o_orderstatus",   sql_type: "VARCHAR(1)"}
      {name: "o_totalprice",    sql_type: "NUMERIC(15,2)"}
      {name: "o_orderdate",     sql_type: "DATE"}
      {name: "o_orderpriority", sql_type: "VARCHAR(15)"}
      {name: "o_clerk",         sql_type: "VARCHAR(15)"}
      {name: "o_shippriority",  sql_type: "INTEGER"}
      {name: "o_comment",       sql_type: "VARCHAR(79)"}
    }
  }
  {
    name: "sat_lineitem"
    parent_hashkey: "hk_lineitem"
    hashdiff: "hd_lineitem"
    source_relation: "raw_vault.stg_dv_lineitem"
    deps: {"dv.link_lineitem"}
    payload: {
      {name: "l_orderkey",      sql_type: "INTEGER"}
      {name: "l_partkey",       sql_type: "INTEGER"}
      {name: "l_suppkey",       sql_type: "INTEGER"}
      {name: "l_linenumber",    sql_type: "INTEGER"}
      {name: "l_quantity",      sql_type: "NUMERIC(15,2)"}
      {name: "l_extendedprice", sql_type: "NUMERIC(15,2)"}
      {name: "l_discount",      sql_type: "NUMERIC(15,2)"}
      {name: "l_tax",           sql_type: "NUMERIC(15,2)"}
      {name: "l_returnflag",    sql_type: "VARCHAR(1)"}
      {name: "l_linestatus",    sql_type: "VARCHAR(1)"}
      {name: "l_shipdate",      sql_type: "DATE"}
      {name: "l_commitdate",    sql_type: "DATE"}
      {name: "l_receiptdate",   sql_type: "DATE"}
      {name: "l_shipinstruct",  sql_type: "VARCHAR(25)"}
      {name: "l_shipmode",      sql_type: "VARCHAR(10)"}
      {name: "l_comment",       sql_type: "VARCHAR(44)"}
    }
  }
}

BV_VIEWS_SQL = [[
  CREATE SCHEMA IF NOT EXISTS business_vault;

  CREATE OR REPLACE VIEW business_vault.vw_region AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_region) *
    FROM raw_vault.sat_region
    ORDER BY hk_region, load_datetime DESC
  )
  SELECT h.hk_region, h.r_regionkey, s.r_name, s.r_comment, s.load_datetime
  FROM raw_vault.hub_region h
  JOIN latest s ON s.hk_region = h.hk_region
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_nation AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_nation) *
    FROM raw_vault.sat_nation
    ORDER BY hk_nation, load_datetime DESC
  )
  SELECT h.hk_nation, h.n_nationkey, s.n_name, s.n_regionkey, s.n_comment, s.load_datetime
  FROM raw_vault.hub_nation h
  JOIN latest s ON s.hk_nation = h.hk_nation
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_supplier AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_supplier) *
    FROM raw_vault.sat_supplier
    ORDER BY hk_supplier, load_datetime DESC
  )
  SELECT h.hk_supplier, h.s_suppkey, s.s_name, s.s_address, s.s_nationkey, s.s_phone, s.s_acctbal, s.s_comment, s.load_datetime
  FROM raw_vault.hub_supplier h
  JOIN latest s ON s.hk_supplier = h.hk_supplier
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_customer AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_customer) *
    FROM raw_vault.sat_customer
    ORDER BY hk_customer, load_datetime DESC
  )
  SELECT h.hk_customer, h.c_custkey, s.c_name, s.c_address, s.c_nationkey, s.c_phone, s.c_acctbal, s.c_mktsegment, s.c_comment, s.load_datetime
  FROM raw_vault.hub_customer h
  JOIN latest s ON s.hk_customer = h.hk_customer
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_part AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_part) *
    FROM raw_vault.sat_part
    ORDER BY hk_part, load_datetime DESC
  )
  SELECT h.hk_part, h.p_partkey, s.p_name, s.p_mfgr, s.p_brand, s.p_type, s.p_size, s.p_container, s.p_retailprice, s.p_comment, s.load_datetime
  FROM raw_vault.hub_part h
  JOIN latest s ON s.hk_part = h.hk_part
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_partsupp AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_partsupp) *
    FROM raw_vault.sat_partsupp
    ORDER BY hk_partsupp, load_datetime DESC
  )
  SELECT l.hk_partsupp, l.hk_part, l.hk_supplier, s.ps_partkey, s.ps_suppkey, s.ps_availqty, s.ps_supplycost, s.ps_comment, s.load_datetime
  FROM raw_vault.link_partsupp l
  JOIN latest s ON s.hk_partsupp = l.hk_partsupp
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_orders AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_orders) *
    FROM raw_vault.sat_orders
    ORDER BY hk_orders, load_datetime DESC
  )
  SELECT h.hk_orders, h.o_orderkey, s.o_custkey, s.o_orderstatus, s.o_totalprice, s.o_orderdate, s.o_orderpriority, s.o_clerk, s.o_shippriority, s.o_comment, s.load_datetime
  FROM raw_vault.hub_orders h
  JOIN latest s ON s.hk_orders = h.hk_orders
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_lineitem AS
  WITH latest AS (
    SELECT DISTINCT ON (hk_lineitem) *
    FROM raw_vault.sat_lineitem
    ORDER BY hk_lineitem, load_datetime DESC
  )
  SELECT
    l.hk_lineitem, l.hk_orders, l.hk_part, l.hk_supplier, l.hk_partsupp,
    s.l_orderkey, s.l_partkey, s.l_suppkey, s.l_linenumber,
    s.l_quantity, s.l_extendedprice, s.l_discount, s.l_tax,
    s.l_returnflag, s.l_linestatus, s.l_shipdate, s.l_commitdate, s.l_receiptdate,
    s.l_shipinstruct, s.l_shipmode, s.l_comment, s.load_datetime
  FROM raw_vault.link_lineitem l
  JOIN latest s ON s.hk_lineitem = l.hk_lineitem
  WHERE NOT s.is_deleted;

  CREATE OR REPLACE VIEW business_vault.vw_sales_analytics AS
  SELECT
    li.l_orderkey,
    li.l_linenumber,
    ord.o_orderdate,
    ord.o_orderstatus,
    ord.o_orderpriority,
    c.c_custkey,
    c.c_name AS customer_name,
    c.c_mktsegment,
    cn.n_name AS customer_nation,
    cr.r_name AS customer_region,
    s.s_suppkey,
    s.s_name AS supplier_name,
    sn.n_name AS supplier_nation,
    sr.r_name AS supplier_region,
    p.p_partkey,
    p.p_mfgr,
    li.l_shipdate,
    li.l_returnflag,
    li.l_linestatus,
    li.l_shipmode,
    li.l_quantity,
    li.l_extendedprice,
    li.l_discount,
    li.l_tax,
    ps.ps_supplycost,
    (li.l_extendedprice * (1 - li.l_discount))::NUMERIC(18,4) AS discounted_revenue,
    (li.l_extendedprice * (1 - li.l_discount) * (1 + li.l_tax))::NUMERIC(18,4) AS net_taxed_charge,
    (ps.ps_supplycost * li.l_quantity)::NUMERIC(18,4) AS total_supply_cost
  FROM business_vault.vw_lineitem li
  JOIN business_vault.vw_orders ord     ON ord.o_orderkey = li.l_orderkey
  JOIN business_vault.vw_customer c     ON c.c_custkey = ord.o_custkey
  JOIN business_vault.vw_nation cn      ON cn.n_nationkey = c.c_nationkey
  JOIN business_vault.vw_region cr      ON cr.r_regionkey = cn.n_regionkey
  JOIN business_vault.vw_partsupp ps    ON ps.ps_partkey = li.l_partkey AND ps.ps_suppkey = li.l_suppkey
  JOIN business_vault.vw_part p         ON p.p_partkey = ps.ps_partkey
  JOIN business_vault.vw_supplier s     ON s.s_suppkey = ps.ps_suppkey
  JOIN business_vault.vw_nation sn      ON sn.n_nationkey = s.s_nationkey
  JOIN business_vault.vw_region sr      ON sr.r_regionkey = sn.n_regionkey;
]]

dag_nodes = ->
  nodes = {}

  for spec in *STAGE_SPECS
    table.insert nodes, {
      name: "dv.#{spec.name}"
      deps: spec.deps
      run: (pg) ->
        dv.build_stage_view pg, {
          schema: "raw_vault"
          name: spec.name
          source_sql: spec.source_sql
          hashes: spec.hashes
          hashdiffs: spec.hashdiffs
        }
        { view: spec.name }
    }

  for spec in *HUB_SPECS
    table.insert nodes, {
      name: "dv.#{spec.name}"
      deps: spec.deps
      run: (pg) -> dv.build_hub pg, spec
    }

  for spec in *LINK_SPECS
    table.insert nodes, {
      name: "dv.#{spec.name}"
      deps: spec.deps
      run: (pg) -> dv.build_link pg, spec
    }

  for spec in *SAT_SPECS
    table.insert nodes, {
      name: "dv.#{spec.name}"
      deps: spec.deps
      run: (pg) -> dv.build_sat pg, spec
    }

  table.insert nodes, {
    name: "dv.pit_customer"
    deps: { "dv.hub_customer", "dv.sat_customer", "dv.link_customer_nation", "dv.sat_nation", "dv.sat_region" }
    run: (pg) ->
      dv.build_pit pg, {
        schema: "business_vault"
        name: "pit_customer"
        as_sql: [[
          SELECT
            hc.hk_customer,
            hc.c_custkey,
            sc.load_datetime AS sat_customer_ldts,
            sc.hashdiff AS sat_customer_hd,
            sc.c_name,
            sc.c_mktsegment,
            sc.c_acctbal,
            sc.is_deleted,
            sn.n_name AS nation_name,
            sr.r_name AS region_name
          FROM raw_vault.hub_customer hc
          JOIN LATERAL (
            SELECT * FROM raw_vault.sat_customer sc0
            WHERE sc0.hk_customer = hc.hk_customer
            ORDER BY sc0.load_datetime DESC
            LIMIT 1
          ) sc ON TRUE
          JOIN raw_vault.link_customer_nation lcn ON lcn.hk_customer = hc.hk_customer
          JOIN LATERAL (
            SELECT * FROM raw_vault.sat_nation sn0
            WHERE sn0.hk_nation = lcn.hk_nation
            ORDER BY sn0.load_datetime DESC
            LIMIT 1
          ) sn ON TRUE
          JOIN raw_vault.link_nation_region lnr ON lnr.hk_nation = lcn.hk_nation
          JOIN LATERAL (
            SELECT * FROM raw_vault.sat_region sr0
            WHERE sr0.hk_region = lnr.hk_region
            ORDER BY sr0.load_datetime DESC
            LIMIT 1
          ) sr ON TRUE
        ]]
        indexes: {
          "ALTER TABLE business_vault.pit_customer ADD PRIMARY KEY (hk_customer);"
        }
      }
  }

  table.insert nodes, {
    name: "dv.bridge_order_lineitem"
    deps: { "dv.hub_orders", "dv.link_order_customer", "dv.link_lineitem", "dv.sat_orders", "dv.sat_lineitem" }
    run: (pg) ->
      dv.build_bridge pg, {
        schema: "business_vault"
        name: "bridge_order_lineitem"
        as_sql: [[
          SELECT
            ll.hk_lineitem,
            ll.hk_orders,
            loc.hk_customer,
            ll.hk_part,
            ll.hk_supplier,
            ll.hk_partsupp,
            ho.o_orderkey,
            sl.l_linenumber,
            so.o_orderdate,
            sl.l_shipdate
          FROM raw_vault.link_lineitem ll
          JOIN raw_vault.hub_orders ho ON ho.hk_orders = ll.hk_orders
          JOIN raw_vault.link_order_customer loc ON loc.hk_orders = ll.hk_orders
          JOIN LATERAL (
            SELECT * FROM raw_vault.sat_orders so0
            WHERE so0.hk_orders = ll.hk_orders
            ORDER BY so0.load_datetime DESC
            LIMIT 1
          ) so ON TRUE
          JOIN LATERAL (
            SELECT * FROM raw_vault.sat_lineitem sl0
            WHERE sl0.hk_lineitem = ll.hk_lineitem
            ORDER BY sl0.load_datetime DESC
            LIMIT 1
          ) sl ON TRUE
          WHERE NOT so.is_deleted AND NOT sl.is_deleted
        ]]
        indexes: {
          "ALTER TABLE business_vault.bridge_order_lineitem ADD PRIMARY KEY (hk_lineitem);"
        }
      }
  }

  table.insert nodes, {
    name: "dv.presentation_views"
    deps: {
      "dv.sat_region", "dv.sat_nation", "dv.sat_supplier", "dv.sat_customer",
      "dv.sat_part", "dv.sat_partsupp", "dv.sat_orders", "dv.sat_lineitem"
    }
    run: (pg) ->
      db.with_transaction pg, (tx) ->
        db.query tx, BV_VIEWS_SQL
        { views: 9 }
  }

  nodes

{
  :dag_nodes
}
