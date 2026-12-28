#!/usr/bin/env python3
"""Summarize two complete, matched profile.py runs. No timing thresholds."""
import argparse
import csv
import json
import statistics
from pathlib import Path


def read_run(path):
    settings = json.loads((path / "settings.json").read_text())
    trials = settings["repeats"]
    cases = settings["scenarios"]
    keys = {(case, str(i)) for case in cases for i in range(1, trials + 1)}
    rows = {case: [] for case in cases}
    methods = set()
    with (path / "summary.csv").open(newline="") as stream:
        for row in csv.DictReader(stream):
            key = row["scenario"], row["trial"]
            if key not in keys:
                raise SystemExit(f"Unexpected or duplicate trial {key} in {path}")
            keys.remove(key)
            log = path / f"{key[1]}-{key[0]}.log"
            lines = log.read_text(errors="replace").splitlines()
            samples = [json.loads(line[7:]) for line in lines if line.startswith("RD030X ")]
            if len(samples) != 1 or samples[0]["scenario"] != key[0] or any("ERROR:" in line for line in lines):
                raise SystemExit(f"Failed or mismatched log {log}")
            methods.add(tuple(samples[0][k] for k in (
                "physics", "display", "driver", "renderer", "device", "viewport", "lighting", "warmup", "ticks", "hz")))
            rows[key[0]].append(row)
    if keys:
        raise SystemExit(f"Missing {len(keys)} trial(s) in {path}")
    if len(methods) != 1:
        raise SystemExit(f"Inconsistent engine or display path in {path}")
    settings["runtime"] = methods.pop()
    return settings, rows


def cell(rows, key, divisor=1):
    return statistics.median(float(row[key]) for row in rows) / divisor


def compare(before, after):
    left, a = read_run(before)
    right, b = read_run(after)
    for setting in ("probe_sha256", "retire_sha256", "engine", "runtime", "method", "cpu", "cpus", "system", "scenarios", "repeats"):
        if setting not in left or setting not in right or left[setting] != right[setting]:
            raise SystemExit(f"Mismatched {setting}. Repeat with matching settings")
    print(f"`{left['revision']}` → `{right['revision']}`")
    print(f"\n{left['method']} · median of {left['repeats']} per-trial statistics · 4 s simulated")
    print("\n| Load | Frame p50 ms | Frame p95 ms | Frame p99 ms | Physics callbacks p50 ms | Wall s | End static MiB |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    for name in a:
        columns = []
        for key, unit in (("frame_p50_ms", 1), ("frame_p95_ms", 1), ("frame_p99_ms", 1),
                          ("physics_p50_ms", 1), ("wall_ms", 1000), ("end_static_bytes", 2**20)):
            columns.append(f"{cell(a[name], key, unit):.2f} → {cell(b[name], key, unit):.2f}")
        print("| " + " | ".join([name, *columns]) + " |")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    options = parser.parse_args()
    compare(options.before, options.after)
