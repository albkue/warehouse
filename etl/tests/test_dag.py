import pytest

from warehouse_etl.transform import dag


def test_sorts_nodes_in_topological_dependency_order():
    executed = []
    nodes = [
        {"name": "mart", "deps": ["edw"], "run": lambda: executed.append("mart")},
        {"name": "stg", "deps": [], "run": lambda: executed.append("stg")},
        {"name": "edw", "deps": ["stg"], "run": lambda: executed.append("edw")},
    ]

    ordered = dag.topo_sort(nodes)

    assert [node["name"] for node in ordered] == ["stg", "edw", "mart"]


def test_throws_on_cycle():
    with pytest.raises(ValueError, match="Cycle detected"):
        dag.topo_sort(
            [
                {"name": "a", "deps": ["b"]},
                {"name": "b", "deps": ["a"]},
            ]
        )


def test_throws_on_missing_dependency():
    with pytest.raises(ValueError, match="Unknown DAG dependency"):
        dag.topo_sort([{"name": "a", "deps": ["nonexistent"]}])


def test_throws_on_duplicate_names():
    with pytest.raises(ValueError, match="Duplicate DAG node"):
        dag.topo_sort([{"name": "a"}, {"name": "a"}])
