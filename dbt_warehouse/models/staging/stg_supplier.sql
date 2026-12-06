{{ cdc_staging_model(
    'tpch.public.supplier',
    [{'name': 's_suppkey', 'type': 'INTEGER'}],
    [
      {'name': 's_name',      'expr': "img->>'s_name'"},
      {'name': 's_address',   'expr': "img->>'s_address'"},
      {'name': 's_nationkey', 'expr': "(img->>'s_nationkey')::INTEGER"},
      {'name': 's_phone',     'expr': "img->>'s_phone'"},
      {'name': 's_acctbal',   'expr': "(img->>'s_acctbal')::NUMERIC(15,2)"},
      {'name': 's_comment',   'expr': "img->>'s_comment'"}
    ]
) }}
