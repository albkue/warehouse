{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_link_partsupp_pk ON {{ this }} (hk_partsupp)"]
) }}

{{ automate_dv.link(
    src_pk="hk_partsupp",
    src_fk=["hk_part", "hk_supplier"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_partsupp"
) }}
