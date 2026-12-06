from pathlib import Path


def count_loc(paths) -> int:
    total = 0
    for path in paths:
        with open(path, encoding="utf-8") as stream:
            total += sum(1 for line in stream if line.strip())
    return total


def python_loc(root: Path) -> dict[str, int]:
    pkg = root / "etl" / "warehouse_etl"
    groups = {
        "staging": [pkg / "models" / "staging.py"],
        "inmon": [pkg / "models" / "inmon.py"],
        "kimball": [pkg / "models" / "kimball.py"],
        "data_vault": [pkg / "models" / "data_vault.py", pkg / "transform" / "dv_macros.py"],
        "shared_engine": [pkg / "transform" / "dag.py", pkg / "transform" / "scd2.py"],
    }
    return {name: count_loc(files) for name, files in groups.items()}


def dbt_loc(root: Path) -> dict[str, dict[str, int]]:
    dbt = root / "dbt_warehouse"

    def of(*dirs: str) -> dict[str, int]:
        sql = [p for d in dirs for p in (dbt / d).rglob("*.sql")]
        yml = [p for d in dirs for p in (dbt / d).rglob("*.yml")]
        return {"sql": count_loc(sql), "yml": count_loc(yml)}

    return {
        "staging": of("models/staging"),
        "inmon": of("models/inmon"),
        "kimball": of("models/kimball", "snapshots"),
        "data_vault": of("models/data_vault"),
        "shared_engine": of("macros", "tests"),
    }
