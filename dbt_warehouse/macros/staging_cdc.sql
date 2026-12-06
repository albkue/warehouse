{% macro parse_pg_date(expr) -%}
CASE
  WHEN ({{ expr }}) IS NULL THEN NULL
  WHEN ({{ expr }}) ~ '^-?\d+$' THEN (DATE '1970-01-01' + ({{ expr }})::INT)
  ELSE ({{ expr }})::DATE
END
{%- endmacro %}

{% macro cdc_staging_model(topic, pk_defs, non_pk_cols) -%}
{%- set pk_names = [] -%}
{%- for pk in pk_defs -%}
  {%- do pk_names.append(pk.name) -%}
{%- endfor -%}
{%- set pk_csv = pk_names | join(', ') -%}

WITH scoped AS (
  SELECT
    event_id,
    kafka_topic,
    kafka_partition,
    kafka_offset,
    COALESCE(op, CASE WHEN payload IS NULL THEN 't' ELSE payload->>'op' END) AS op,
    COALESCE(ts_ms, (payload->>'ts_ms')::BIGINT, 0) AS ts_ms,
    COALESCE(NULLIF(payload->'after', 'null'::jsonb), NULLIF(payload->'before', 'null'::jsonb)) AS img,
    {%- for pk in pk_defs %}
    (COALESCE(NULLIF(payload->'after', 'null'::jsonb), NULLIF(payload->'before', 'null'::jsonb), message_key)->>'{{ pk.name }}')::{{ pk.type }} AS {{ pk.name }}{{ "," if not loop.last else "" }}
    {%- endfor %}
  FROM {{ source('raw_cdc', 'cdc_events') }}
  WHERE kafka_topic = '{{ topic }}'
),
latest_event AS (
  SELECT DISTINCT ON ({{ pk_csv }})
    {{ pk_csv }},
    op AS cdc_op,
    ts_ms AS cdc_ts_ms,
    kafka_offset AS cdc_offset,
    TO_TIMESTAMP(ts_ms / 1000.0) AS event_ts,
    (op IN ('d', 't') OR img IS NULL) AS is_deleted,
    CASE WHEN op IN ('d', 't') OR img IS NULL THEN TO_TIMESTAMP(ts_ms / 1000.0) END AS deleted_at
  FROM scoped
  ORDER BY {{ pk_csv }}, ts_ms DESC, kafka_offset DESC, event_id DESC
),
latest_data AS (
  SELECT DISTINCT ON ({{ pk_csv }})
    {{ pk_csv }},
    {%- for col in non_pk_cols %}
    {{ col.expr }} AS {{ col.name }}{{ "," if not loop.last else "" }}
    {%- endfor %}
  FROM scoped
  WHERE img IS NOT NULL
  ORDER BY {{ pk_csv }}, ts_ms DESC, kafka_offset DESC, event_id DESC
)
SELECT
  {%- for pk in pk_defs %}
  le.{{ pk.name }},
  {%- endfor %}
  {%- for col in non_pk_cols %}
  ld.{{ col.name }},
  {%- endfor %}
  le.cdc_op,
  le.cdc_ts_ms,
  le.cdc_offset,
  le.event_ts,
  le.is_deleted,
  le.deleted_at
FROM latest_event le
LEFT JOIN latest_data ld
  ON {% for pk in pk_defs %}le.{{ pk.name }} = ld.{{ pk.name }}{{ " AND " if not loop.last else "" }}{% endfor %}
{%- endmacro %}
