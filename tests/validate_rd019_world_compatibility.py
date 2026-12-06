#!/usr/bin/env python3
"""Continue an actual RD-019 world, save, exit, and Continue in a new process."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ORIGINAL = ROOT / "tests/fixtures/rd019-world-v1.json"
DRIVER = ROOT / "tests/fixtures/rd019_restart_driver.gd"
DIGEST = "f9aa6ea445748f9e9928d2471ec0cf3b39c83ea349874568454c44942e22c92c"


def assert_match(key, original, restored, tolerance=1e-5):
    if isinstance(original, float) and isinstance(restored, (float, int)):
        assert math.isclose(original, restored, abs_tol=tolerance), (key, original, restored)
    elif isinstance(original, dict):
        assert original.keys() == restored.keys(), key
        for name, value in original.items():
            assert_match(f"{key}.{name}", value, restored[name], tolerance)
    elif isinstance(original, list):
        assert len(original) == len(restored), key
        for i, value in enumerate(original):
            assert_match(f"{key}[{i}]", value, restored[i], tolerance)
    else:
        assert original == restored, (key, original, restored)


def compare_world(before, after, exercise_plant=False):
    assert before["version"] == after["version"] == 1
    entities, latest = before["entities"], after["entities"]
    for key in ("authored", "removed", "hand_origin", "next_scrap_id"):
        assert_match(key, entities[key], latest[key])
    assert latest["bindings"] == {**entities["bindings"], "9": "RD016-UHOL"}
    first, second = entities["records"], latest["records"]
    assert len(first) == 56 and first.keys() == second.keys()
    for item, record in first.items():
        for key in ("source", "definition", "kind", "condition", "where", "owner", "order", "cell", "direction",
                    "cells", "packed", "opened", "internal_pose", "ammo", "mass", "tare"):
            assert_match(f"{item}.{key}", record.get(key), second[item].get(key))
        if record["where"] == "world" and item != "RD018-AURORA":
            # The running crane and loose stock may settle slightly on restart.
            tolerance = 0.18 if item in ("RD-SCRAP-1", "RD-SCRAP-2") else 0.065
            shift = math.dist(record["pose"][3], second[item]["pose"][3])
            assert shift <= tolerance, (item, "displacement in metres", shift)
    world_env, new_env = before["environment"], after["environment"]
    # Rebuilding furniture may change iteration order while retaining every authored layout ID.
    for key in world_env["layout"]:
        if key != "records":
            assert_match(f"layout.{key}", world_env["layout"][key], new_env["layout"][key])
    old_layout = {item["id"]: item for item in world_env["layout"]["records"]}
    new_layout = {item["id"]: item for item in new_env["layout"]["records"]}
    assert len(new_layout) == len(new_env["layout"]["records"])
    assert_match("layout.records", old_layout, new_layout)
    assert_match("doors", world_env["doors"], new_env["doors"])
    for key in ("id", "assigned", "waiting", "following", "goal"):
        assert_match(f"aurora.{key}", world_env["aurora"][key], new_env["aurora"][key])
    machinery = dict(after["machinery"])
    if "plant" in machinery:
        assert machinery.pop("plant") == {"extractor": exercise_plant, "coolant": exercise_plant}
    expected = dict(before["machinery"])
    if exercise_plant:
        expected["generator_disabled"] = True
    assert_match("machinery", expected, machinery)
    before_links, after_links = before["connections"], after["connections"]
    for key in ("next_bolt", "next_group"):
        assert_match(key, before_links[key], after_links[key])
    assert len(before_links["bolts"]) == len(after_links["bolts"]) == 1
    for key in ("id", "group", "a", "b", "root", "grade", "back", "head", "length", "broken"):
        assert_match(f"bolt.{key}", before_links["bolts"][0][key], after_links["bolts"][0][key])
    assert_match("strap", before_links["crane"]["strap"], after_links["crane"]["strap"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--graphics", action="store_true", help="Drive real clicks and capture in-game views on DISPLAY")
    parser.add_argument("--evidence", type=Path, help="Keep screenshots, per-launch reports and logs here")
    parser.add_argument("--plant", action="store_true", help="Operate extractor, coolant and generator before the second Continue")
    args = parser.parse_args()
    assert hashlib.sha256(ORIGINAL.read_bytes()).hexdigest() == DIGEST, "RD-019 source save changed"
    with tempfile.TemporaryDirectory(prefix="rd019-compat-") as temp:
        work = Path(temp)
        data = work / "data"
        save = data / "godot/app_userdata/Requisition Denied/facility_world.json"
        save.parent.mkdir(parents=True)
        shutil.copyfile(ORIGINAL, save)
        evidence = args.evidence.resolve() if args.evidence else work / "evidence"
        evidence.mkdir(parents=True, exist_ok=True)
        env = dict(os.environ, XDG_DATA_HOME=str(data), XDG_CONFIG_HOME=str(work / "config"),
                   XDG_STATE_HOME=str(work / "state"), RD_RESTART_EVIDENCE=str(evidence), RD_PLANT_RESTART=str(int(args.plant)))
        engine = os.environ.get("GODOT_BIN") or "godot"
        mode = ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--resolution", "1280x720"] if args.graphics else ["--headless"]
        command = [engine, "--path", str(ROOT), *mode, "--fixed-fps", "60", "--script", str(DRIVER)]
        reports = []
        for stage in ("desktop", "terminal"):
            result = subprocess.run(command, env=dict(env, RD_RESTART_STAGE=stage), text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=240)
            (evidence / (stage + ".log")).write_text(result.stdout)
            if result.returncode or "ERROR:" in result.stdout:
                raise RuntimeError(f"{stage} failed; see {evidence / (stage + '.log')}\n" + result.stdout[:3000])
            report = json.loads((evidence / (stage + ".json")).read_text())
            assert not report["failures"] and report["checks"] >= 19, report
            reports.append(report)
            print(f"{stage}: {report['checks']} live gameplay checks passed")
        assert reports[0]["pid"] != reports[1]["pid"]
        compare_world(json.loads(ORIGINAL.read_bytes())["world"], json.loads(save.read_bytes())["world"], args.plant)
        assert (save.parent / "facility_world.json.bak").read_bytes() == ORIGINAL.read_bytes()
        print("Pre-overhaul world, re-saved world, backup, and independent second Continue verified.")


if __name__ == "__main__":
    main()
