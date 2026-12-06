{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_hub_customer_pk ON {{ this }} (hk_customer)"]
) }}

{{ automate_dv.hub(
    src_pk="hk_customer",
    src_nk="c_custkey",
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_customer"
) }}
