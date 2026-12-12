#!/usr/bin/env python3
"""Windows and Linux publication smoke test, using a private absolute checkpoint."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    with tempfile.TemporaryDirectory(prefix="RD 027B Otis's [Δ] ") as folder:
        work = Path(folder)
        env = dict(os.environ, XDG_DATA_HOME=str(work/"data"), XDG_CONFIG_HOME=str(work/"config"),
                   XDG_STATE_HOME=str(work/"state"))
        engine = [env.get("GODOT_BIN", "godot"), "--headless", "--fixed-fps", "60",
                  "--path", str(ROOT), "--script", "tests/fixtures/world_save_worker.gd",
                  "--", work.as_posix()]
        (work/"go").touch()

        def run(worker):
            call = subprocess.run([*engine, str(worker)], env=env, timeout=90,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if call.returncode or b"ERROR:" in call.stdout:
                raise RuntimeError(call.stdout.decode(errors="replace"))
            if worker == "continue":
                assert b"Continued and re-saved worker 1" in call.stdout
                return
            return json.loads((work/f"result-{worker}.json").read_bytes())

        primary = work/"facility_world.json"
        backup = work/"facility_world.json.bak"
        assert run(0)["ok"]
        first = primary.read_bytes()
        assert run(1)["ok"]
        second = primary.read_bytes()
        assert second != first and backup.read_bytes() == first
        # A Windows open handle conflicts with FileShare.None. Unix requires flock.
        with (work/"facility_world.json.lock").open("a+b") as lock:
            if os.name != "nt":
                import fcntl
                fcntl.flock(lock, fcntl.LOCK_EX)
            denied = run(2)
            assert not denied["ok"] and "Another save" in denied["error"], denied
            assert primary.read_bytes() == second and backup.read_bytes() == first
        run("continue")
        assert primary.read_bytes() != second and backup.read_bytes() == second
        assert not list(work.glob("facility_world.json.*.tmp*"))
        print("Two generations, denied concurrent save, cold Continue and re-save passed.")


if __name__ == "__main__":
    main()
