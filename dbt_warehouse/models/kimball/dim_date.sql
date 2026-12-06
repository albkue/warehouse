{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_dim_date_pk ON {{ this }} (date_key)"]
) }}

SELECT
  TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_key,
  d::DATE AS full_date,
  EXTRACT(YEAR FROM d)::INTEGER AS year_num,
  EXTRACT(QUARTER FROM d)::INTEGER AS quarter_num,
  EXTRACT(MONTH FROM d)::INTEGER AS month_num,
  TO_CHAR(d, 'Month') AS month_name,
  EXTRACT(DAY FROM d)::INTEGER AS day_of_month,
  EXTRACT(ISODOW FROM d)::INTEGER AS day_of_week
FROM GENERATE_SERIES(
  (SELECT LEAST(DATE '1992-01-01', MIN(d)) FROM (
     SELECT MIN(o_orderdate) AS d FROM {{ ref('stg_orders') }}
     UNION ALL SELECT MIN(l_shipdate) FROM {{ ref('stg_lineitem') }}
     UNION ALL SELECT MIN(l_commitdate) FROM {{ ref('stg_lineitem') }}
     UNION ALL SELECT MIN(l_receiptdate) FROM {{ ref('stg_lineitem') }}
  ) lo),
  (SELECT GREATEST(DATE '1998-12-31', MAX(d)) FROM (
     SELECT MAX(o_orderdate) AS d FROM {{ ref('stg_orders') }}
     UNION ALL SELECT MAX(l_shipdate) FROM {{ ref('stg_lineitem') }}
     UNION ALL SELECT MAX(l_commitdate) FROM {{ ref('stg_lineitem') }}
     UNION ALL SELECT MAX(l_receiptdate) FROM {{ ref('stg_lineitem') }}
  ) hi),
  INTERVAL '1 day'
) AS gs(d)
