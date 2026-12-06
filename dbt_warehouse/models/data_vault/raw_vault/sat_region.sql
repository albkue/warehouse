{{ automate_dv.sat(
    src_pk="hk_region",
    src_hashdiff={"source_column": "hd_region", "alias": "hashdiff"},
    src_payload=["r_name", "r_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_region"
) }}
