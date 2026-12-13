#!/usr/bin/env python3
"""Exercise the actual Continue, backup and development-recovery buttons in independent processes."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "tests/fixtures/rd022b/rd022a-occupied.json"
DIGEST = "d8ba53639408717a5cca2e7b7feb3b837f5e67b0494f02d2a5048f0496ccab9a"


def relative_pose(records, a, b):
    left, right = records[a]["pose"], records[b]["pose"]
    origin_delta = [right[3][i] - left[3][i] for i in range(3)]
    return [sum(x*y for x, y in zip(axis, vector))
            for vector in [*right[:3], origin_delta] for axis in left[:3]]


def check_old_connections(original, current):
    new_bolts = {b["id"]: b for b in current["connections"]["bolts"]}
    old_records = original["entities"]["records"]
    new_records = current["entities"]["records"]
    for bolt in original["connections"]["bolts"]:
        newer = new_bolts[bolt["id"]]
        for key in ("a", "b", "back", "head", "grade", "group", "broken"):
            assert bolt[key] == newer[key], (bolt["id"], key)
        assert abs(bolt["length"] - newer["length"]) < 1e-7
        if bolt["a"] in old_records and bolt["b"] in old_records:
            before = relative_pose(old_records, bolt["a"], bolt["b"])
            after = relative_pose(new_records, bolt["a"], bolt["b"])
            assert max(abs(x-y) for x, y in zip(before, after)) < 0.001, bolt["id"]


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
                   "--script","tests/fixtures/rd022b/custom_driver.gd"]
        pids = set()
        phases = ["construct", "operate", "restore", "recovery", "backup"]
        if env.get("RD022B_PROFILE") == "1":
            phases.insert(0, "benchmark")
        for phase in phases:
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
            if phase == "construct":
                check_old_connections(json.loads(ARCHIVE.read_text())["world"], json.loads(save.read_text())["world"])
            if phase == "operate":
                manual = hashlib.sha256(save.read_bytes()).hexdigest()
            if phase in ("restore", "recovery", "backup"):
                assert hashlib.sha256(save.read_bytes()).hexdigest() == manual, "Read or recovery overwrote manual save"


if __name__ == "__main__":
    main()
