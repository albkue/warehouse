{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_link_lineitem_pk ON {{ this }} (hk_lineitem)"]
) }}

{{ automate_dv.link(
    src_pk="hk_lineitem",
    src_fk=["hk_orders", "hk_part", "hk_supplier", "hk_partsupp"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_lineitem"
) }}
