#!/usr/bin/env python3
"""Continue operator and cognitive worlds published by the two predecessor builds."""
import gzip
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SAVES = {
    "rd022c": "81a4cbe05fc99d5b39888ed0f9ca606f0e652134e471c16c059f5cd7f9240cd7",
    "rd023": "909abd3d7a285af1b1cb3ae89da27fd7d9d0249241ae9a7ca4a0c7e6f3ab9777",
}


def verify(build, digest):
    archive = ROOT / "tests/fixtures/rd023a" / (build + ".json.gz")
    payload = gzip.decompress(archive.read_bytes())
    if hashlib.sha256(payload).hexdigest() != digest:
        raise ValueError(f"{build} historical save differs from the published bytes")
    with tempfile.TemporaryDirectory(prefix="rd023a-continue-") as tmp:
        work = Path(tmp)
        data = work / "data"
        path = data / "godot/app_userdata/Requisition Denied/facility_world.json"
        path.parent.mkdir(parents=True)
        path.write_bytes(payload)
        env = dict(os.environ, XDG_DATA_HOME=str(data), XDG_CONFIG_HOME=str(work/"config"),
                   XDG_STATE_HOME=str(work/"state"), RD_RESTART_EVIDENCE=tmp,
                   RD_RESTART_STAGE="legacy", RD_VEHICLE_SEED="22031")
        fixture = (["tests/fixtures/rd022c/control_driver.gd"] if build == "rd022c" else
                   ["tests/fixtures/rd023/perception_restart.gd", "--", "continue"])
        command = [os.environ.get("GODOT_BIN", "godot"), "--path", str(ROOT), "--headless",
                   "--fixed-fps", "60", "--script", *fixture]
        result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=120)
        log = result.stdout + result.stderr
        if result.returncode or "ERROR:" in log:
            raise RuntimeError(log[-4000:])
        if build == "rd022c":
            report = json.loads((work/"legacy.json").read_text())
            if report["failures"]:
                raise RuntimeError(str(report["failures"]))
            print(f"archived_cart: {report['checks']} checks passed")
        else:
            print(log, end="")


if __name__ == "__main__":
    for version, checksum in SAVES.items():
        verify(version, checksum)
