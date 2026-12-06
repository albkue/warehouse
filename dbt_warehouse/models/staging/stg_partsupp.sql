{{ cdc_staging_model(
    'tpch.public.partsupp',
    [{'name': 'ps_partkey', 'type': 'INTEGER'}, {'name': 'ps_suppkey', 'type': 'INTEGER'}],
    [
      {'name': 'ps_availqty',   'expr': "(img->>'ps_availqty')::INTEGER"},
      {'name': 'ps_supplycost', 'expr': "(img->>'ps_supplycost')::NUMERIC(15,2)"},
      {'name': 'ps_comment',    'expr': "img->>'ps_comment'"}
    ]
) }}
