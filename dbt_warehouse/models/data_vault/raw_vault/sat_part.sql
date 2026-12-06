{{ automate_dv.sat(
    src_pk="hk_part",
    src_hashdiff={"source_column": "hd_part", "alias": "hashdiff"},
    src_payload=["p_name", "p_mfgr", "p_brand", "p_type", "p_size", "p_container", "p_retailprice", "p_comment", "is_deleted"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_part"
) }}
