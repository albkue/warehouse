{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_hub_orders_pk ON {{ this }} (hk_orders)"]
) }}

{{ automate_dv.hub(
    src_pk="hk_orders",
    src_nk="o_orderkey",
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_orders"
) }}
