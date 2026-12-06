{%- set yaml_metadata -%}
source_model: "stg_lineitem"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_orders: "l_orderkey"
  hk_part: "l_partkey"
  hk_supplier: "l_suppkey"
  hk_partsupp:
    - "l_partkey"
    - "l_suppkey"
  hk_lineitem:
    - "l_orderkey"
    - "l_linenumber"
    - "l_partkey"
    - "l_suppkey"
  hd_lineitem:
    is_hashdiff: true
    columns:
      - "l_partkey"
      - "l_suppkey"
      - "l_quantity"
      - "l_extendedprice"
      - "l_discount"
      - "l_tax"
      - "l_returnflag"
      - "l_linestatus"
      - "l_shipdate"
      - "l_commitdate"
      - "l_receiptdate"
      - "l_shipinstruct"
      - "l_shipmode"
      - "l_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
