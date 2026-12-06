{{ cdc_staging_model(
    'tpch.public.lineitem',
    [{'name': 'l_orderkey', 'type': 'INTEGER'}, {'name': 'l_linenumber', 'type': 'INTEGER'}],
    [
      {'name': 'l_partkey',       'expr': "(img->>'l_partkey')::INTEGER"},
      {'name': 'l_suppkey',       'expr': "(img->>'l_suppkey')::INTEGER"},
      {'name': 'l_quantity',      'expr': "(img->>'l_quantity')::NUMERIC(15,2)"},
      {'name': 'l_extendedprice', 'expr': "(img->>'l_extendedprice')::NUMERIC(15,2)"},
      {'name': 'l_discount',      'expr': "(img->>'l_discount')::NUMERIC(15,2)"},
      {'name': 'l_tax',           'expr': "(img->>'l_tax')::NUMERIC(15,2)"},
      {'name': 'l_returnflag',    'expr': "img->>'l_returnflag'"},
      {'name': 'l_linestatus',    'expr': "img->>'l_linestatus'"},
      {'name': 'l_shipdate',      'expr': parse_pg_date("img->>'l_shipdate'")},
      {'name': 'l_commitdate',    'expr': parse_pg_date("img->>'l_commitdate'")},
      {'name': 'l_receiptdate',   'expr': parse_pg_date("img->>'l_receiptdate'")},
      {'name': 'l_shipinstruct',  'expr': "img->>'l_shipinstruct'"},
      {'name': 'l_shipmode',      'expr': "img->>'l_shipmode'"},
      {'name': 'l_comment',       'expr': "img->>'l_comment'"}
    ]
) }}
