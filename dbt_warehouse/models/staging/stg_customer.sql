{{ cdc_staging_model(
    'tpch.public.customer',
    [{'name': 'c_custkey', 'type': 'INTEGER'}],
    [
      {'name': 'c_name',       'expr': "img->>'c_name'"},
      {'name': 'c_address',    'expr': "img->>'c_address'"},
      {'name': 'c_nationkey',  'expr': "(img->>'c_nationkey')::INTEGER"},
      {'name': 'c_phone',      'expr': "img->>'c_phone'"},
      {'name': 'c_acctbal',    'expr': "(img->>'c_acctbal')::NUMERIC(15,2)"},
      {'name': 'c_mktsegment', 'expr': "img->>'c_mktsegment'"},
      {'name': 'c_comment',    'expr': "img->>'c_comment'"}
    ]
) }}
