dv = require "transform.dv_macros"

describe "transform.dv_macros", ->
  it "generates deterministic pgcrypto MD5 hash expressions", ->
    expr = dv.hash_sql {"c_custkey"}, "src"
    assert.is_truthy expr\match("DIGEST%(CONCAT_WS%('||'")
    assert.is_truthy expr\match("'md5'")
    assert.is_truthy expr\match('src%."c_custkey"')

  it "handles composite keys in link hash expressions", ->
    expr = dv.hash_sql {"ps_partkey", "ps_suppkey"}, "s"
    assert.is_truthy expr\match('s%."ps_partkey"')
    assert.is_truthy expr\match('s%."ps_suppkey"')
