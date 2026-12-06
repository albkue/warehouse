{%- set yaml_metadata -%}
source_model: "stg_partsupp"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_part: "ps_partkey"
  hk_supplier: "ps_suppkey"
  hk_partsupp:
    - "ps_partkey"
    - "ps_suppkey"
  hd_partsupp:
    is_hashdiff: true
    columns:
      - "ps_availqty"
      - "ps_supplycost"
      - "ps_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
