#!/usr/bin/env python3
"""Replay the identical checked-in Facility cases with both installed CPU profiles."""
import argparse
import json
from pathlib import Path
import subprocess
import sys
import time

import llm


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("cases", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--profiles", nargs="+", choices=("small", "medium"), default=("small", "medium"))
    args = ap.parse_args()
    cases = json.loads(args.cases.read_text())
    with args.output.open("w") as f:
        for profile in args.profiles:
            if not llm.available(profile):
                sys.exit("install profile first: " + profile)
            for case in cases:
                data = case["request"]
                row = {"case": case["case"], "profile": profile}
                started = time.monotonic()
                try:
                    raw, stats = llm.run(profile, data)
                    row.update(raw=raw, **stats)
                    row["output"] = llm.validate(json.loads(raw), data["observation_id"])
                except (ValueError, OSError, RuntimeError, subprocess.SubprocessError) as e:
                    row["rejected"] = str(e)
                    row.setdefault("wall_s", round(time.monotonic() - started, 3))
                f.write(json.dumps(row, separators=(",", ":")) + "\n")
                f.flush()


if __name__ == "__main__":
    main()
