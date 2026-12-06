{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_sat_partsupp_pk ON {{ this }} (hk_partsupp, load_datetime DESC)"]
) }}

{{ automate_dv.sat(
    src_pk="hk_partsupp",
    src_hashdiff={"source_column": "hd_partsupp", "alias": "hashdiff"},
    src_payload=["ps_partkey", "ps_suppkey", "ps_availqty", "ps_supplycost", "ps_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_partsupp"
) }}
