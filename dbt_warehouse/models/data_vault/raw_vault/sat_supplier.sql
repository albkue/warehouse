{{ automate_dv.sat(
    src_pk="hk_supplier",
    src_hashdiff={"source_column": "hd_supplier", "alias": "hashdiff"},
    src_payload=["s_name", "s_address", "s_nationkey", "s_phone", "s_acctbal", "s_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_supplier"
) }}
