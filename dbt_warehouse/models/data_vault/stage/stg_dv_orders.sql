{%- set yaml_metadata -%}
source_model: "stg_orders"
derived_columns:
  RECORD_SOURCE: "!tpch_cdc"
  LOAD_DATETIME: "event_ts"
hashed_columns:
  hk_orders: "o_orderkey"
  hk_customer: "o_custkey"
  hk_order_customer:
    - "o_orderkey"
    - "o_custkey"
  hd_orders:
    is_hashdiff: true
    columns:
      - "o_custkey"
      - "o_orderstatus"
      - "o_totalprice"
      - "o_orderdate"
      - "o_orderpriority"
      - "o_clerk"
      - "o_shippriority"
      - "o_comment"
      - "is_deleted"
{%- endset -%}

{% set metadata_dict = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true,
                     source_model=metadata_dict['source_model'],
                     derived_columns=metadata_dict['derived_columns'],
                     hashed_columns=metadata_dict['hashed_columns']) }}
