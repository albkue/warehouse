{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_sat_orders_pk ON {{ this }} (hk_orders, load_datetime DESC)"]
) }}

{{ automate_dv.sat(
    src_pk="hk_orders",
    src_hashdiff={"source_column": "hd_orders", "alias": "hashdiff"},
    src_payload=["o_custkey", "o_orderstatus", "o_totalprice", "o_orderdate", "o_orderpriority", "o_clerk", "o_shippriority", "o_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_orders"
) }}
