{%- set yaml_metadata -%}
source_model: "stg_nation"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_nation: "n_nationkey"
  hk_region: "n_regionkey"
  hk_nation_region:
    - "n_nationkey"
    - "n_regionkey"
  hd_nation:
    is_hashdiff: true
    columns:
      - "n_name"
      - "n_regionkey"
      - "n_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
