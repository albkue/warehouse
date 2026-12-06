{{ automate_dv.link(
    src_pk="hk_supplier_nation",
    src_fk=["hk_supplier", "hk_nation"],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_supplier"
) }}
