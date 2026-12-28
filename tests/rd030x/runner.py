"""Run the ordered Godot gate or diagnostic subsets. No third-party dependencies."""
import argparse
from collections import Counter
from dataclasses import asdict
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

from inventory import ROOT, CATEGORIES, local_env, read_cases, select

HERE = Path(__file__).resolve().parent
FAIL = re.compile(r"ERROR:|Program crashed|CrashHandlerException|Segmentation fault")
WARNING = re.compile(r"WARNING:|Leaked instance:")
PIN = "4.8.stable.official.6b1d9928d"


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, env=local_env(), text=True).strip()


def identity(engine, cases, timeout):
    version = subprocess.check_output([engine, "--version"], text=True, timeout=15).strip()
    if version != PIN:
        raise ValueError(f"expected Godot {PIN}, got {version!r} from {engine}")
    try:
        commit = git("rev-parse", "HEAD")
        dirty = bool(git("status", "--porcelain", "--untracked-files=all"))
    except (OSError, subprocess.CalledProcessError):
        commit, dirty = None, True
    # Do not store environment contents (paths, credentials) in reports.
    config = {k: v for k, v in os.environ.items() if k not in
              ("_", "SHLVL", "OLDPWD", "PS4", "PROMPT_COMMAND")}
    return dict(commit=commit, dirty=dirty, engine=version,
                binary=hashlib.sha256(Path(engine).read_bytes()).hexdigest(),
                manifest=digest([asdict(case) for case in cases.values()]),
                config=digest([config, platform.platform(), sys.version, timeout]))


def reusable(path, key, plan):
    if not path:
        return {}
    old = json.loads(path.read_text())
    if key["dirty"] or not key["commit"] or old.get("identity") != key:
        raise ValueError("stale ledger or dirty checkout; start a fresh run")
    if old.get("mode") == "resumed" or old.get("plan") != [c.name for c in plan]:
        raise ValueError("different selection or chained resume; use original run and selection")
    # A restore always needs a live producer. Never rely on a previous profile.
    pairs = {x for c in plan if c.producer for x in (c.name, c.producer)}
    return {name: row for name, row in old["results"].items()
            if name != "import" and name not in pairs and row["status"] == "passed"}


def write(path, report):
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(report, ensure_ascii=False, indent=1) + "\n")
    temp.replace(path)


def stop(proc):
    # The test owns a separate session, including restart helpers and workers.
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(proc.pid, sig)
        except ProcessLookupError:
            break
        if sig == signal.SIGTERM:
            time.sleep(0.2)
    proc.wait()


def execute(cmd, env, log, timeout):
    started = time.monotonic()
    status = "passed"
    # Stream from disk. Even a silent, hung engine must hit the deadline.
    with log.open("wb") as out, log.open("rb") as stream:
        proc = subprocess.Popen(cmd, cwd=ROOT, env=env, stdout=out, stderr=subprocess.STDOUT,
                                start_new_session=True)
        try:
            while proc.poll() is None:
                chunk = stream.read()
                if chunk:
                    sys.stdout.buffer.write(chunk)
                    sys.stdout.buffer.flush()
                if time.monotonic() - started >= timeout:
                    status = "timeout"
                    stop(proc)
                    break
                time.sleep(0.04)
        except KeyboardInterrupt:
            status = "interrupted"
            stop(proc)
        finally:
            if proc.poll() is None:
                stop(proc)
            sys.stdout.buffer.write(stream.read())
            sys.stdout.buffer.flush()
    return status, proc.returncode


def run(case, engine, folder, profile, timeout, row):
    folder.mkdir()
    log = folder / "output.log"
    row["artifact"] = str(log)
    row["profile"] = str(profile)
    profile.mkdir(exist_ok=True)
    # Some direct developer probes accept absolute output or cleanup paths.
    # Never inherit them, optional subset switches or baseline-only bypasses.
    blocked = {"PYTHONOPTIMIZE", "FLOOR_TRACE", "DRIVE_TRACE", "MEASURE_PARENT",
               "MOTION_SOAK", "OEM_CAPTURE", "OTIS_CAPTURE", "TRACE_DETAIL", "TOOL_AUDIO",
               "STRIDE_TRACE", "TRIAL", "OPPOSITE", "PARITY_STRICT"}
    env = {k: v for k, v in local_env().items() if k not in blocked and not re.match(r"^RD(?:_|[0-9])", k)}
    for name in ("DATA", "CACHE", "CONFIG", "STATE"):
        target = profile / name.lower()
        target.mkdir(exist_ok=True)
        env["XDG_" + name + "_HOME"] = str(target)
    env.update(HOME=str(profile), TMPDIR=str(profile), PYTHONDONTWRITEBYTECODE="1", GODOT_BIN=engine)
    env.update(case.flags)
    command = list(case.command)
    if command[0] == "run_check":
        command[0] = engine
    else:
        env.update(GODOT_BIN=str(HERE / "trace-engine"), RD_ENGINE=engine, RD_TRACE=str(folder))
    started = time.monotonic()
    try:
        status, code = execute(command, env, log, timeout)
    except OSError as exc:
        row.update(status="failed", diagnostics=[str(exc)])
        return
    lines = log.read_text(errors="replace").splitlines()
    nested = []
    warnings = Counter(s for s in lines if WARNING.search(s))
    errors = [s for s in lines if FAIL.search(s)]
    # Captured stdout may be replayed by a parent. Preserve multiplicity
    # across child processes without counting the replay a second time.
    captured = Counter()
    deadline = time.monotonic() + 3
    for trace in sorted(folder.glob("engine-*.log")):
        argv = trace.with_suffix(".argv")
        done = trace.with_suffix(".done")
        while status == "passed" and not done.exists() and time.monotonic() < deadline:
            time.sleep(0.01)
        if not done.exists() or not argv.exists():
            errors.append(f"Incomplete child trace {trace.name}")
        text = trace.read_text(errors="replace").splitlines()
        detected = [s for s in text if WARNING.search(s)]
        nested.append(dict(argv=argv.read_text() if argv.exists() else None,
                           artifact=str(trace), warnings=detected))
        captured.update(detected)
        errors.extend(s for s in text if FAIL.search(s) and s not in errors)
    # On CI the artifact directory disappears with the job. Also print
    # diagnostics a helper captured but did not forward to its own stdout.
    for warning in (captured - warnings).elements():
        print(f"RD-CHILD {case.name} {warning}", flush=True)
    warnings = list((warnings | captured).elements())
    if status == "passed" and (code or errors):
        status = "failed"
    visible = sum("Godot Engine v" in line for line in lines)
    row.update(visible_banners=visible, engine_processes=len(nested) or visible,
               status=status, exit=code, seconds=round(time.monotonic()-started, 3),
               warnings=warnings, nested=nested, diagnostics=errors or
               ([f"{status} (exit {code})", *lines[-10:]] if status != "passed" else []))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true", help="print IDs, categories and exact commands")
    parser.add_argument("--only", action="append", default=[], metavar="ID")
    parser.add_argument("--category", action="append", default=[], choices=CATEGORIES)
    parser.add_argument("--artifacts", type=Path, help="new private output directory outside the project")
    parser.add_argument("--timeout", type=float, default=1800, help="wall seconds per registration")
    parser.add_argument("--resume", type=Path, metavar="LEDGER", help="diagnostic continuation only")
    options = parser.parse_args()
    cases = read_cases()
    plan = select(cases, options.only, options.category)
    if options.list:
        for case in plan:
            print(case.name, case.category, *[f"{k}={v}" for k, v in case.flags.items()], *case.command, sep="\t")
        return 0
    if not math.isfinite(options.timeout) or options.timeout <= 0:
        parser.error("timeout must be positive and finite")
    engine = shutil.which(os.environ.get("GODOT_BIN", "godot"))
    if not engine:
        parser.error("Godot unavailable; set GODOT_BIN")
    engine = os.path.abspath(engine)  # preserve the Snap dispatcher basename
    key = identity(engine, cases, options.timeout)
    skip = reusable(options.resume, key, plan)
    mode = "resumed" if options.resume else ("targeted" if options.only or options.category else "full")
    if options.artifacts:
        output = options.artifacts.resolve()
        if output == ROOT or ROOT in output.parents:
            parser.error("choose a fresh artifact path outside the checkout")
        output.mkdir(mode=0o700, parents=True)
    else:
        base = Path(tempfile.gettempdir()).resolve()
        if base == ROOT or ROOT in base.parents:
            parser.error("TMPDIR is inside checkout; choose an external --artifacts directory")
        output = Path(tempfile.mkdtemp(prefix="rd-validation-")).resolve()
    path = output / "ledger.json"
    results = {c.name: dict(status="unexecuted", **asdict(c)) for c in plan}
    report = dict(identity=key, mode=mode, plan=list(results), results=results, status="running",
                  resume_source=str(options.resume) if options.resume else None)
    print(f"RD {mode} · {len(plan)} registrations · {key['commit']} · {path}", flush=True)
    write(path, report)
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    try:
        for i, case in enumerate(plan):
            row = results[case.name]
            if case.name in skip:
                row.update(skip[case.name])
                row["status"] = "reused"
                continue
            row["status"] = "running"
            write(path, report)
            print(f"[{mode} {i+1}/{len(plan)}] {case.name}", flush=True)
            profile = output / f"profile-{i - bool(case.producer):03d}"
            run(case, engine, output / f"{i:03d}-{case.name.replace('/', '-')}", profile, options.timeout, row)
            write(path, report)
            if os.environ.get("GITHUB_ACTIONS") == "true":
                # GitHub's temporary checkout and profile disappear after this job.
                summary = {k: row.get(k) for k in ("name", "status", "seconds", "exit", "visible_banners", "engine_processes")}
                summary["warning_count"] = len(row.get("warnings", []))
                print("RD-RESULT " + json.dumps(summary), flush=True)
            if row["status"] != "passed":
                report["status"] = row["status"]
                print(case.name, row["status"], row.get("artifact"), *row["diagnostics"][:4], sep="\n")
                break
            if i+1 == len(plan) or not plan[i+1].producer:
                shutil.rmtree(profile)
                row.pop("profile", None)
                if case.producer:
                    results[case.producer].pop("profile", None)
        else:
            report["status"] = "passed"
            if not key["dirty"] and (git("rev-parse", "HEAD") != key["commit"] or git("status", "--porcelain")):
                report["status"] = "failed"
                key["dirty"] = True
                print("Checkout changed during validation. Inspect git status and run a fresh gate.")
    except KeyboardInterrupt:
        report["status"] = "interrupted"
        for row in results.values():
            if row["status"] == "running":
                row["status"] = "interrupted"
    finally:
        if report["status"] == "running":
            report["status"] = "failed"
            for row in results.values():
                if row["status"] == "running":
                    row.update(status="failed", diagnostics=["runner exception"])
        write(path, report)
        print(f"RD {mode} {report['status']} · {sum(r['status']=='passed' for r in results.values())} executed successfully · {path}")
        for name, row in results.items():
            if row.get("warnings"):
                print(f"  {name}: {len(row['warnings'])} warnings · {row['artifact']}")
    return {"passed": 0, "interrupted": 130, "timeout": 124}.get(report["status"], 1)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, KeyError, OSError, subprocess.SubprocessError) as error:
        sys.exit("RD validation failed: " + str(error))
