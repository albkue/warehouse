{{ cdc_staging_model(
    'tpch.public.part',
    [{'name': 'p_partkey', 'type': 'INTEGER'}],
    [
      {'name': 'p_name',        'expr': "img->>'p_name'"},
      {'name': 'p_mfgr',        'expr': "img->>'p_mfgr'"},
      {'name': 'p_brand',       'expr': "img->>'p_brand'"},
      {'name': 'p_type',        'expr': "img->>'p_type'"},
      {'name': 'p_size',        'expr': "(img->>'p_size')::INTEGER"},
      {'name': 'p_container',   'expr': "img->>'p_container'"},
      {'name': 'p_retailprice', 'expr': "(img->>'p_retailprice')::NUMERIC(15,2)"},
      {'name': 'p_comment',     'expr': "img->>'p_comment'"}
    ]
) }}
