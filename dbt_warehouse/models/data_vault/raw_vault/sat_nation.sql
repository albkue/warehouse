{{ automate_dv.sat(
    src_pk="hk_nation",
    src_hashdiff={"source_column": "hd_nation", "alias": "hashdiff"},
    src_payload=["n_name", "n_regionkey", "n_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_nation"
) }}
