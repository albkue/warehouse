{{ automate_dv.hub(
    src_pk="hk_nation",
    src_nk="n_nationkey",
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_nation"
) }}
