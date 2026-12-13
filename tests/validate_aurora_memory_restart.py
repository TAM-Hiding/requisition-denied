#!/usr/bin/env python3
"""Four fresh engine processes share a temporary save and settings directory."""
import shutil
import os
from pathlib import Path
import subprocess
import tempfile


def main():
    repo = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix="rd023-memory-") as tmp:
        data = Path(tmp) / "data"
        env = dict(os.environ, XDG_DATA_HOME=str(data),
                   XDG_CONFIG_HOME=str(Path(tmp)/"config"), XDG_STATE_HOME=str(Path(tmp)/"state"))
        save = data / "godot/app_userdata/Requisition Denied/facility_world.json"
        for phase in ("save", "continue", "new", "legacy"):
            if phase == "legacy":
                shutil.copyfile(repo/"tests/fixtures/rd022c/rd022b-seated.json", save)
            command = [os.environ.get("GODOT_BIN", "godot"), "--headless", "--fixed-fps", "60",
                       "--path", str(repo), "--script", "tests/fixtures/rd023/perception_restart.gd", "--", phase]
            run = subprocess.run(command, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
            print(run.stdout, end="", flush=True)
            if run.returncode or "ERROR:" in run.stdout or "0 failures" not in run.stdout:
                raise SystemExit(f"Memory restart phase {phase} failed")


if __name__ == "__main__":
    main()
