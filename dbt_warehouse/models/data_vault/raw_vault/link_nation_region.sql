{{ automate_dv.link(
    src_pk="hk_nation_region",
    src_fk=["hk_nation", "hk_region"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_nation"
) }}
