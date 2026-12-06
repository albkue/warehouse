{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_link_oc_pk ON {{ this }} (hk_orders)"]
) }}

{{ automate_dv.link(
    src_pk="hk_order_customer",
    src_fk=["hk_orders", "hk_customer"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_orders"
) }}
