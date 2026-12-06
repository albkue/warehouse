{{ cdc_staging_model(
    'tpch.public.region',
    [{'name': 'r_regionkey', 'type': 'INTEGER'}],
    [
      {'name': 'r_name',    'expr': "img->>'r_name'"},
      {'name': 'r_comment', 'expr': "img->>'r_comment'"}
    ]
) }}
