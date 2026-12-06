{{ cdc_staging_model(
    'tpch.public.nation',
    [{'name': 'n_nationkey', 'type': 'INTEGER'}],
    [
      {'name': 'n_name',      'expr': "img->>'n_name'"},
      {'name': 'n_regionkey', 'expr': "(img->>'n_regionkey')::INTEGER"},
      {'name': 'n_comment',   'expr': "img->>'n_comment'"}
    ]
) }}
