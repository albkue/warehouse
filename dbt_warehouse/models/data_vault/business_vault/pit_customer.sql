{{ config(materialized='table') }}

WITH latest_customer AS (
  SELECT DISTINCT ON (hk_customer) *
  FROM {{ ref('sat_customer') }}
  ORDER BY hk_customer, load_datetime DESC
),
latest_nation AS (
  SELECT DISTINCT ON (hk_nation) *
  FROM {{ ref('sat_nation') }}
  ORDER BY hk_nation, load_datetime DESC
),
latest_region AS (
  SELECT DISTINCT ON (hk_region) *
  FROM {{ ref('sat_region') }}
  ORDER BY hk_region, load_datetime DESC
)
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
FROM {{ ref('hub_customer') }} hc
JOIN latest_customer sc ON sc.hk_customer = hc.hk_customer
JOIN {{ ref('link_customer_nation') }} lcn ON lcn.hk_customer = hc.hk_customer
JOIN latest_nation sn ON sn.hk_nation = lcn.hk_nation
JOIN {{ ref('link_nation_region') }} lnr ON lnr.hk_nation = lcn.hk_nation
JOIN latest_region sr ON sr.hk_region = lnr.hk_region
