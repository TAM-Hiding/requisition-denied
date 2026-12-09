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
ARCHIVE = ROOT / "tests/fixtures/rd022a/rd022-suspended.json"
DIGEST = "6db33a291091dba09adf0da0204943b9f8cf4a7c0557ca2829dc3e18b42aa379"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--graphics", action="store_true")
    parser.add_argument("--evidence", type=Path)
    parser.add_argument("--seed", type=int, default=22031)
    args = parser.parse_args()
    source_build = json.loads(ARCHIVE.read_text())["world"]["environment"]["otis"]["build"]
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
                   "--script","tests/fixtures/rd022a/delivery_driver.gd"]
        pids = set()
        for phase in ("delivery", "unload", "restore", "recovery", "backup"):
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
            if phase == "delivery":
                actor = json.loads(save.read_text())["world"]["environment"]["otis"]
                assert actor["build_revision"] == 2 and actor["build"][3] == 1450
                assert abs(actor["build"][0] - 75 * (1 + (source_build[0] / 40 - 1) * 0.5)) < 0.001
                assert all(actor["build"][i] == source_build[i] for i in (1, 2, 4, 5))
            if phase == "unload":
                manual = hashlib.sha256(save.read_bytes()).hexdigest()
            if phase in ("restore", "recovery", "backup"):
                assert hashlib.sha256(save.read_bytes()).hexdigest() == manual, "Read or recovery overwrote manual save"


if __name__ == "__main__":
    main()
