from collections.abc import Iterable
from functools import partial
from typing import Any

from warehouse_etl import db


def topo_sort(nodes: Iterable[dict[str, Any]]) -> list[dict[str, Any]]:
    by_name: dict[str, dict[str, Any]] = {}
    node_list = list(nodes)
    for node in node_list:
        name = node.get("name")
        if not isinstance(name, str) or not name:
            raise ValueError("DAG node must have a string name")
        if name in by_name:
            raise ValueError(f"Duplicate DAG node: {name}")
        by_name[name] = node

    state: dict[str, int] = {}
    ordered: list[dict[str, Any]] = []

    def visit(name: str) -> None:
        current_state = state.get(name, 0)
        if current_state == 2:
            return
        if current_state == 1:
            raise ValueError(f"Cycle detected in DAG involving node: {name}")
        node = by_name.get(name)
        if node is None:
            raise ValueError(f"Unknown DAG dependency: {name}")
        state[name] = 1
        for dependency in node.get("deps") or ():
            visit(dependency)
        state[name] = 2
        ordered.append(node)

    for node in node_list:
        visit(node["name"])
    return ordered


def run_dag(conn: Any, nodes: Iterable[dict[str, Any]]) -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    for node in topo_sort(nodes):
        result, duration_ms = db.measure_ms(partial(node["run"], conn))
        results.append(
            {"name": node["name"], "duration_ms": duration_ms, "details": result}
        )
    return results
