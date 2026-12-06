{{ config(
    post_hook=["CREATE INDEX IF NOT EXISTS idx_dbt_sat_lineitem_pk ON {{ this }} (hk_lineitem, load_datetime DESC)"]
) }}

{{ automate_dv.sat(
    src_pk="hk_lineitem",
    src_hashdiff={"source_column": "hd_lineitem", "alias": "hashdiff"},
    src_payload=[
      "l_orderkey", "l_partkey", "l_suppkey", "l_linenumber",
      "l_quantity", "l_extendedprice", "l_discount", "l_tax",
      "l_returnflag", "l_linestatus", "l_shipdate", "l_commitdate",
      "l_receiptdate", "l_shipinstruct", "l_shipmode", "l_comment", "is_deleted"
    ],
    src_ldts="load_datetime",
    src_source="record_source",
    source_model="stg_dv_lineitem"
) }}
