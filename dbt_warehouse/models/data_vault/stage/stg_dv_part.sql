{%- set yaml_metadata -%}
source_model: "stg_part"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_part: "p_partkey"
  hd_part:
    is_hashdiff: true
    columns:
      - "p_name"
      - "p_mfgr"
      - "p_brand"
      - "p_type"
      - "p_size"
      - "p_container"
      - "p_retailprice"
      - "p_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
