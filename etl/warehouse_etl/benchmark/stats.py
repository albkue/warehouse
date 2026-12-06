import math
from statistics import median


def p95(values: list[float]) -> float:
    ordered = sorted(values)
    return ordered[math.ceil(0.95 * len(ordered)) - 1]


def summarize(samples: list[float]) -> dict:
    if not samples:
        return {"n": 0, "median": None, "p95": None, "min": None, "max": None, "samples": []}
    return {
        "n": len(samples),
        "median": median(samples),
        "p95": p95(samples),
        "min": min(samples),
        "max": max(samples),
        "samples": samples,
    }


def sum_by_arch(items: list[tuple[str, float]]) -> dict:
    """items: (architecture, ms) pairs -> {'by_arch': {...}, 'total_ms': ...}"""
    by_arch: dict[str, float] = {}
    for arch, ms in items:
        by_arch[arch] = by_arch.get(arch, 0.0) + ms
    return {"by_arch": by_arch, "total_ms": sum(by_arch.values())}


def summarize_timings(samples: list[dict]) -> dict:
    """samples[0] is the cold sample; the rest are warm."""
    warm = samples[1:]
    archs = sorted({a for s in samples for a in s["by_arch"]})
    return {
        "cold": samples[0] if samples else None,
        "warm_total_ms": summarize([s["total_ms"] for s in warm]),
        "warm_by_arch": {
            a: summarize([s["by_arch"].get(a, 0.0) for s in warm]) for a in archs
        },
    }
