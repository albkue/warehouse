dag = require "transform.dag"

describe "transform.dag", ->
  it "sorts nodes in topological dependency order", ->
    order = {}
    nodes = {
      { name: "mart", deps: {"edw"}, run: -> table.insert(order, "mart") }
      { name: "stg",  deps: {},      run: -> table.insert(order, "stg") }
      { name: "edw",  deps: {"stg"}, run: -> table.insert(order, "edw") }
    }
    sorted = dag.topo_sort nodes
    assert.are.equal "stg", sorted[1].name
    assert.are.equal "edw", sorted[2].name
    assert.are.equal "mart", sorted[3].name

  it "throws on cyclic dependencies", ->
    nodes = {
      { name: "a", deps: {"b"}, run: -> }
      { name: "b", deps: {"a"}, run: -> }
    }
    assert.has_error -> dag.topo_sort nodes

  it "throws on missing dependencies", ->
    nodes = {
      { name: "a", deps: {"nonexistent"}, run: -> }
    }
    assert.has_error -> dag.topo_sort nodes
