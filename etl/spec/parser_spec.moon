loader = require "loader.tpch_loader"

describe "loader.tpch_loader", ->
  it "strips the trailing pipe from dbgen rows", ->
    assert.are.equal "0|AFRICA|comment", loader.strip_trailing_pipe("0|AFRICA|comment|")
    assert.are.equal "a|b", loader.strip_trailing_pipe("a|b")

  it "parses a region row into exactly 3 fields", ->
    f = loader.parse_row "1|AMERICA|hs use ironic, even requests. s|", 3
    assert.are.same {"1", "AMERICA", "hs use ironic, even requests. s"}, f

  it "keeps empty trailing fields intact", ->
    f = loader.parse_row "1|x||", 3
    assert.are.same {"1", "x", ""}, f

  it "fails loudly on column count mismatch", ->
    assert.has_error -> loader.parse_row "1|only_two|", 3

  it "defines all 8 TPC-H tables with correct widths", ->
    widths = {region: 3, nation: 4, supplier: 7, customer: 8, part: 9, partsupp: 5, orders: 9, lineitem: 16}
    for t, w in pairs widths
      assert.are.equal w, #loader.TABLE_COLS[t]
