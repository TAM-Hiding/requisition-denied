#!/usr/bin/env python3
"""Run shuffled gameplay batches across three independent menu launches per seed."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FIXTURE = ROOT / "tests/fixtures/rd021/rd020a-world-v1.json"
DIGEST = "403515ef974b4319bdf07989ab82c7f0e38766c8c855c0a3afeee9651d39b0ab"


def run(seed, graphics, evidence, from_fixture):
    with tempfile.TemporaryDirectory(prefix="rd021-sequence-") as tmp:
        tmp = Path(tmp)
        env = dict(os.environ, XDG_DATA_HOME=str(tmp / "data"), XDG_CONFIG_HOME=str(tmp / "config"),
                   XDG_STATE_HOME=str(tmp / "state"), RD_SEQUENCE_SEED=str(seed),
                   RD_INITIAL_WORLD="RD020A" if from_fixture else "")
        logfile = evidence / str(seed)
        logfile.mkdir(parents=True, exist_ok=True)
        env["RD_RESTART_EVIDENCE"] = str(logfile)
        save = tmp / "data/godot/app_userdata/Requisition Denied/facility_world.json"
        if from_fixture:
            assert hashlib.sha256(FIXTURE.read_bytes()).hexdigest() == DIGEST
            save.parent.mkdir(parents=True)
            shutil.copyfile(FIXTURE, save)
        pids = set()
        history = []
        for g in range(3):
            env.update(RD_RESTART_STAGE=f"round-{g}", RD_SEQUENCE_GENERATION=str(g))
            flags = ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--resolution", "900x560"] if graphics else ["--headless"]
            cmd = [os.environ.get("GODOT_BIN", "godot"), "--path", str(ROOT), *flags, "--fixed-fps", "60",
                   "--script", "tests/fixtures/rd021/sequence_driver.gd"]
            result = subprocess.run(cmd, env=env, timeout=230, capture_output=True, text=True)
            log = result.stdout + result.stderr
            (logfile / f"round-{g}.log").write_text(log)
            if result.returncode or "SCRIPT ERROR:" in log or "ERROR:" in log:
                raise RuntimeError(f"seed={seed} round={g}\n{log[-3200:]}")
            report = json.loads((logfile / f"round-{g}.json").read_text())
            assert not report["failures"] and report["pid"] not in pids
            pids.add(report["pid"])
            world = json.loads(save.read_bytes())["world"]
            crc = world["connections"]["crane"]
            assert crc["events"][:len(history)] == history, "Historical events changed"
            if g < 2:
                assert len(crc["events"]) > len(history) and any(p["condition"] == 2 for p in crc["parts"].values())
                assert report["snapshot"]["failure"] and save.with_suffix(".json.bak").exists()
            assert len(world["connections"]["bolts"]) == 1 and crc["strap"]["root"]
            history = crc["events"]
            print(f"seed {seed}, generation {g}, {report['checks']} checks, {len(history)} crane incidents", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seeds", type=int, nargs="+", default=[2107, 2111, 2137])
    parser.add_argument("--graphics", action="store_true")
    parser.add_argument("--evidence", type=Path, help="Keep event reports and screenshots")
    parser.add_argument("--historical", action="store_true", help="Start every seed from the RD020A reference")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="rd021-evidence-") as temporary:
        evidence = args.evidence.resolve() if args.evidence else Path(temporary)
        for i, seed in enumerate(args.seeds):
            run(seed, args.graphics, evidence, args.historical or i > 0)
