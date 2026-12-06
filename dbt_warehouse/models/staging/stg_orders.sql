{{ cdc_staging_model(
    'tpch.public.orders',
    [{'name': 'o_orderkey', 'type': 'INTEGER'}],
    [
      {'name': 'o_custkey',       'expr': "(img->>'o_custkey')::INTEGER"},
      {'name': 'o_orderstatus',   'expr': "img->>'o_orderstatus'"},
      {'name': 'o_totalprice',    'expr': "(img->>'o_totalprice')::NUMERIC(15,2)"},
      {'name': 'o_orderdate',     'expr': parse_pg_date("img->>'o_orderdate'")},
      {'name': 'o_orderpriority', 'expr': "img->>'o_orderpriority'"},
      {'name': 'o_clerk',         'expr': "img->>'o_clerk'"},
      {'name': 'o_shippriority',  'expr': "(img->>'o_shippriority')::INTEGER"},
      {'name': 'o_comment',       'expr': "img->>'o_comment'"}
    ]
) }}
