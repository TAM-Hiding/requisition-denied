#!/usr/bin/env python3
"""Restore Park, Neutral, occupied input edges and unoccupied momentum across process exits."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "tests/fixtures/rd022c/rd022b-seated.json"
DIGEST = "2d457b66897f5796174900b6c518aec32d3af1dd1e59e7cc40d06bdaed3653c5"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--graphics", action="store_true")
    parser.add_argument("--evidence", type=Path)
    parser.add_argument("--seed", type=int, default=22031)
    args = parser.parse_args()
    assert hashlib.sha256(ARCHIVE.read_bytes()).hexdigest() == DIGEST
    with tempfile.TemporaryDirectory(prefix="rd022-restart-") as tmp:
        work = Path(tmp)
        evidence = args.evidence.resolve() if args.evidence else work / "results"
        evidence.mkdir(parents=True, exist_ok=True)
        env = dict(os.environ, XDG_DATA_HOME=str(work/"data"), XDG_CONFIG_HOME=str(work/"config"),
                   XDG_STATE_HOME=str(work/"state"), RD_RESTART_EVIDENCE=str(evidence),
                   RD_VEHICLE_SEED=str(args.seed))
        save = work / "data/godot/app_userdata/Requisition Denied/facility_world.json"
        save.parent.mkdir(parents=True)
        shutil.copyfile(ARCHIVE, save)
        flags = ["--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","960x600"] if args.graphics else ["--headless"]
        command = [os.environ.get("GODOT_BIN", "godot"), "--path", str(ROOT), *flags, "--fixed-fps","60",
                   "--script","tests/fixtures/rd022c/control_driver.gd"]
        pids = set()
        for phase in ("legacy", "park", "neutral", "moving", "braking"):
            env["RD_RESTART_STAGE"] = phase
            log = evidence / (phase + ".log")
            with log.open("w") as stream:
                result = subprocess.run(command, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=300)
            text = log.read_text()
            if result.returncode or "SCRIPT ERROR:" in text or "ERROR:" in text:
                raise RuntimeError(f"{phase}: {text[-3500:]}")
            report = json.loads((evidence/(phase+".json")).read_text())
            assert report["pid"] not in pids and not report["failures"], report
            pids.add(report["pid"])
            print(f"{phase}: {report['checks']} checks passed", flush=True)


if __name__ == "__main__":
    main()
