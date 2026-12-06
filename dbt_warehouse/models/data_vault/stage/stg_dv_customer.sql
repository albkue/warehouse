{%- set yaml_metadata -%}
source_model: "stg_customer"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_customer: "c_custkey"
  hk_nation: "c_nationkey"
  hk_customer_nation:
    - "c_custkey"
    - "c_nationkey"
  hd_customer:
    is_hashdiff: true
    columns:
      - "c_name"
      - "c_address"
      - "c_nationkey"
      - "c_phone"
      - "c_acctbal"
      - "c_mktsegment"
      - "c_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
