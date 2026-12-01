db = require "db"

describe "db quoting", ->
  it "quotes identifiers safely", ->
    assert.are.equal '"orders"', db.quote_ident("orders")
    assert.are.equal '"weird""col"', db.quote_ident('weird"col')

  it "quotes literals safely including nil and apostrophes", ->
    assert.are.equal "NULL", db.quote_literal(nil)
    assert.are.equal "42", db.quote_literal(42)
    assert.are.equal "TRUE", db.quote_literal(true)
    assert.are.equal "'O''Brien'", db.quote_literal("O'Brien")
