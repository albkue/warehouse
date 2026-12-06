{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_sat_customer_pk ON {{ this }} (hk_customer, load_datetime DESC)"]
) }}

{{ automate_dv.sat(
    src_pk="hk_customer",
    src_hashdiff={"source_column": "hd_customer", "alias": "hashdiff"},
    src_payload=["c_name", "c_address", "c_nationkey", "c_phone", "c_acctbal", "c_mktsegment", "c_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_customer"
) }}
