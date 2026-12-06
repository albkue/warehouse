{%- set yaml_metadata -%}
source_model: "stg_supplier"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_supplier: "s_suppkey"
  hk_nation: "s_nationkey"
  hk_supplier_nation:
    - "s_suppkey"
    - "s_nationkey"
  hd_supplier:
    is_hashdiff: true
    columns:
      - "s_name"
      - "s_address"
      - "s_nationkey"
      - "s_phone"
      - "s_acctbal"
      - "s_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
