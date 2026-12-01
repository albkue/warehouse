db = require "db"

-- Dependency-ordered SQL/MoonScript DAG runner

topo_sort = (nodes) ->
  by_name = {}
  for n in *nodes
    assert n.name and type(n.name) == "string", "DAG node must have a string name"
    assert by_name[n.name] == nil, "Duplicate DAG node: #{n.name}"
    by_name[n.name] = n

  state = {} -- nil = unvisited, 1 = visiting, 2 = visited
  ordered = {}

  visit = (name) ->
    st = state[name]
    if st == 2
      return
    if st == 1
      error "Cycle detected in DAG involving node: #{name}"
    node = by_name[name]
    unless node
      error "Unknown DAG dependency: #{name}"
    state[name] = 1
    for dep in *(node.deps or {})
      visit dep
    state[name] = 2
    table.insert ordered, node

  for n in *nodes
    visit n.name

  ordered

run_dag = (pg, nodes) ->
  ordered = topo_sort nodes
  results = {}
  for node in *ordered
    res, dt_ms = db.measure_ms -> node.run pg
    table.insert results, {
      name: node.name
      duration_ms: dt_ms
      details: res
    }
  results

{
  :topo_sort
  :run_dag
}
