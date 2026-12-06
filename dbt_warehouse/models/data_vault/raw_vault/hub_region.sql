{{ automate_dv.hub(
    src_pk="hk_region",
    src_nk="r_regionkey",
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_region"
) }}
