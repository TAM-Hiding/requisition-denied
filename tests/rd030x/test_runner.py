"""CLI tests in tiny disposable git repositories, never against a real save."""
import hashlib
import json
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest

from inventory import MARKER, ROOT, local_env, read_cases, select

FAKE = """#!/usr/bin/env bash
set -eu
if [[ $1 == --version ]]; then echo 4.8.stable.official.6b1d9928d; exit; fi
if [[ -v OPPOSITE || -v PARITY_STRICT || -v RD025A_INPUT_SLOT || -v RD_CRANE_CASE || -v MEASURE_PARENT || -v PYTHONOPTIMIZE ]]; then exit 8; fi
if [[ $* == *--editor* ]]; then echo imported; exit; fi
case "$*" in
  *--restore*) test -s "$XDG_DATA_HOME/written";;
  *writer.gd*) echo complete > "$XDG_DATA_HOME/written";;
  *diagnostic*) echo 'SCRIPT ERROR: deliberate' >&2;;
  *bad.gd*) echo state > "$XDG_DATA_HOME/problem"; exit 7;;
  *hang.gd*) touch "$XDG_DATA_HOME/started"; sleep 90;;
  *) echo 'WARNING: deliberate';;
esac
"""


class Tests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="rd suite ")
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.root = self.base / "repo"
        self.engine = self.base / "fake engine"
        self.engine.write_text(FAKE)
        self.engine.chmod(0o700)
        self.env = dict(local_env(), GODOT_BIN=str(self.engine), PYTHONDONTWRITEBYTECODE="1")
        dest = self.root / "tests/rd030x"
        shutil.copytree(ROOT / "tests/rd030x", dest, ignore=shutil.ignore_patterns("__pycache__"))
        (dest / "categories.txt").write_text("core import good bad diagnostic hang nested\nsave writer\n")
        script = (ROOT / "tests/validate.sh").read_text().partition(MARKER)[0] + MARKER
        script += "run_check --headless --editor --path . --quit\n"
        for name in ("good", "writer", "bad", "diagnostic", "hang"):
            (self.root / "tests" / (name + ".gd")).touch()
            command = f"run_check --headless --script tests/{name}.gd"
            script += command + "\n"
            if name == "writer":
                script += command + " -- --restore\n"
        (self.root / "tests/nested.py").write_text(
            "import os, subprocess\n"
            "for arg in ('good', 'good', 'diagnostic'):\n"
            "    child = subprocess.run([os.environ['GODOT_BIN'],arg], capture_output=True)\n")
        (self.root / "tests/validate.sh").write_text(script + "python3 tests/nested.py\n")
        for argv in (["init", "-q"], ["add", "."],
                     ["-c", "user.name=Tests", "-c", "user.email=rd@example.invalid", "commit", "-qm", "fixture"]):
            subprocess.run(["git", "-c", "core.hooksPath=/dev/null", "-c", "commit.gpgSign=false", *argv],
                           cwd=self.root, env=self.env, check=True)

    def launch(self, *args, target="logs"):
        return subprocess.Popen(["bash", "tests/validate.sh", "--artifacts", str(self.base / target), *args],
                                cwd=self.root, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True)

    def read(self, target="logs"):
        return json.loads((self.base / target / "ledger.json").read_text())

    def check_run(self, code, *args, target="logs"):
        proc = self.launch(*args, target=target)
        out, _ = proc.communicate(timeout=20)
        self.assertEqual(proc.returncode, code, out)
        return out

    def test_baseline_order(self):
        # Every original registration, including environment flags, is retained.
        original = [line for line in (ROOT / "tests/validate.sh").read_text().partition(MARKER)[2].splitlines()
                    if "rd030x/" not in line][:247]
        self.assertEqual(hashlib.sha256(("\n".join(original)+"\n").encode()).hexdigest(),
                         "71b2a1b12fa41fe6eeae7f684a37b220ad7ec6e50cb94c34f276c27ff5834c69")
        cases = read_cases()
        self.assertGreaterEqual(sum(bool(c.producer) for c in cases.values()), 11)
        self.assertEqual(cases["rd030b75/sprint.parity_strict"].flags, {"PARITY_STRICT": "1"})
        self.assertEqual(len(select(cases, [], [])), len(cases))

    def test_combined_inventory(self):
        # Keep A's literal calls in order, including variants sharing a script.
        commands = (ROOT / "tests/validate.sh").read_text().partition(MARKER)[2].splitlines()
        a = [line for line in commands if "fixtures/rd030b76/" in line or "fixtures/rd030b77/" in line]
        self.assertEqual(hashlib.sha256(("\n".join(a[:32])+"\n").encode()).hexdigest(),
                         "f285dc86cd4ecce25c8fc89274e76faa331df090250d7774f25be26d24cf3ae1")
        cases = read_cases()
        for writer in ("rd030b76/bank_save", "rd030x/cell_save"):
            reader = writer + ".restore"
            self.assertEqual([c.name for c in select(cases, [reader], [])], ["import", writer, reader])
            self.assertEqual(cases[reader].category, "save")
        self.assertEqual(cases["rd030b77/technician.opposite"].flags, {"OPPOSITE": "1"})

    def test_failure_and_retained_state(self):
        self.check_run(1)
        ledger = self.read()
        self.assertEqual(ledger["mode"], "full")
        row = ledger["results"]["bad"]
        self.assertEqual((row["status"], row["exit"]), ("failed", 7))
        self.assertTrue((Path(row["profile"]) / "data/problem").is_file())
        self.assertEqual(ledger["results"]["hang"]["status"], "unexecuted")
        self.assertEqual(ledger["results"]["good"]["warnings"], ["WARNING: deliberate"])

    def test_zero_exit_diagnostic(self):
        for name in ("diagnostic", "nested"):
            output = self.check_run(1, "--only", name, target=name)
            row = self.read(name)["results"][name]
            if name == "nested":
                self.assertEqual(output.count("RD-CHILD nested WARNING: deliberate"), 2)
                self.assertEqual(row["warnings"], ["WARNING: deliberate"] * 2)
            self.assertEqual(row["exit"], 0)
            self.assertEqual(row["status"], "failed")
            self.assertIn("deliberate", row["diagnostics"][0])

    def test_writer_before_reader(self):
        self.check_run(0, "--only", "writer.restore")
        report = self.read()
        self.assertEqual(report["mode"], "targeted")
        self.assertEqual(report["plan"], ["import", "writer", "writer.restore"])

    def test_inherited_overrides(self):
        self.env.update(PYTHONOPTIMIZE="1", OPPOSITE="1", PARITY_STRICT="1",
                        RD025A_INPUT_SLOT="unsafe", RD_CRANE_CASE="partial", MEASURE_PARENT="1")
        self.check_run(0, "--only", "good")

    def test_timeout(self):
        self.check_run(124, "--only", "hang", "--timeout", "1")
        self.assertEqual(self.read()["results"]["hang"]["status"], "timeout")

    def test_interrupt(self):
        proc = self.launch("--only", "hang", "--only", "nested")
        try:
            for i in range(300):
                if list(self.base.glob("logs/profile-*/data/started")):
                    break
                time.sleep(0.04)
            else:
                self.fail("engine never entered hang fixture")
            proc.send_signal(signal.SIGTERM)
            proc.communicate(timeout=10)
            self.assertEqual(proc.returncode, 130)
            report = self.read()
            self.assertEqual(report["results"]["hang"]["status"], "interrupted")
            self.assertEqual(report["results"]["nested"]["status"], "unexecuted")
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()

    def test_invalid_selection(self):
        self.assertIn("unknown fixture", self.check_run(1, "--only", "fake"))
        self.assertFalse((self.base / "logs").exists())

    def test_resume(self):
        self.check_run(1)
        old = self.base / "logs/ledger.json"
        self.check_run(1, "--resume", str(old), target="again")
        again = self.read("again")
        self.assertEqual(again["mode"], "resumed")
        self.assertEqual(again["results"]["good"]["status"], "reused")
        self.assertEqual(again["results"]["good"]["warnings"], ["WARNING: deliberate"])
        for case in ("import", "writer", "writer.restore"):
            self.assertEqual(again["results"][case]["status"], "passed")
        report = self.read()
        for key in ("commit", "binary", "manifest", "config", "engine"):
            tampered = self.read()
            tampered["identity"][key] = "stale"
            changed = self.base / "changed.json"
            changed.write_text(json.dumps(tampered))
            self.assertIn("stale ledger", self.check_run(1, "--resume", str(changed), target=key))
        self.assertFalse(report["identity"]["dirty"])
        (self.root / "tests/good.gd").write_text("change")
        self.assertIn("dirty checkout", self.check_run(1, "--resume", str(old), target="dirty"))


if __name__ == "__main__":
    unittest.main(verbosity=2)
