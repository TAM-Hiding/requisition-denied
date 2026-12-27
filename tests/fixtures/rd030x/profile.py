#!/usr/bin/env python3
"""Profile a committed Facility using an external, identical probe on each revision."""
import argparse
import csv
import hashlib
import json
import math
import os
import platform
import shutil
import statistics
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path

PROBE = Path(__file__).resolve().with_suffix(".gd")
SCENARIOS = ("empty", "hall", "one", "three", "loaded", "stock32", "stock128", "ui")
ENGINE = "4.8.stable.official.6b1d9928d"


def summary(data, trial):
    row = dict(scenario=data["scenario"], trial=trial, wall_ms=data["wall_us"] / 1000)
    for metric in ("frame", "tick", "physics", "process"):
        samples = sorted(data[metric + "_us"])
        for p in (50, 95, 99):
            row[f"{metric}_p{p}_ms"] = samples[math.ceil(len(samples) * p / 100) - 1] / 1000
    row["draws_mean"] = statistics.mean(data["draws"]) if data["draws"] else ""
    for stage in ("start", "end"):
        row.update({f"{stage}_{name}": value for name, value in data[stage].items()})
    return row


def run(args, tmp):
    sha = subprocess.check_output(
        ["git", "rev-parse", "--verify", "--end-of-options", args.revision + "^{commit}"],
        text=True).strip()
    game = tmp / "game"
    game.mkdir()
    archive = tmp / "game.tar"
    repo = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
    subprocess.run(["git", "archive", "--output", archive, sha], cwd=repo, check=True)
    subprocess.run(["tar", "-xf", archive, "-C", game], check=True)
    binary = shutil.which(os.getenv("GODOT_BIN", "godot"))
    if not binary:
        raise SystemExit("Set GODOT_BIN to the 4.8 executable")
    binary = os.path.abspath(binary)
    env = {k: v for k, v in os.environ.items() if not k.startswith("RD")}
    for key in ("DATA_HOME", "CONFIG_HOME", "CACHE_HOME", "STATE_HOME"):
        env["XDG_" + key] = str(tmp / key)
    version = subprocess.check_output([binary, "--version"], env=env, text=True).strip()
    if version != ENGINE:
        raise SystemExit(f"Expected {ENGINE}, got {version}")
    out = args.output.resolve()
    if Path(repo) in out.parents:
        raise SystemExit("Choose an output directory outside the checkout")
    out.mkdir(parents=True, exist_ok=False)
    cpuinfo = Path("/proc/cpuinfo")
    cpu = next((line.split(":", 1)[1].strip() for line in cpuinfo.read_text().splitlines()
                if line.startswith("model name")), "") if cpuinfo.exists() else platform.processor()
    settings = dict(revision=sha, engine=version, method=args.renderer, cpu=cpu,
                    started_utc=datetime.now(timezone.utc).isoformat(),
                    probe_sha256=hashlib.sha256(PROBE.read_bytes()).hexdigest(),
                    retire_sha256=hashlib.sha256(PROBE.with_name("retire.gd").read_bytes()).hexdigest(),
                    system=platform.platform(), cpus=sorted(os.sched_getaffinity(0)),
                    scenarios=args.scenario or SCENARIOS, repeats=args.repeats)
    (out / "settings.json").write_text(json.dumps(settings, indent=2) + "\n")

    def launch(label, *options):
        log = out / (label + ".log")
        with log.open("wb") as stream:
            result = subprocess.run([binary, "--path", str(game), *options], env=env,
                                    cwd=game, stdout=stream, stderr=subprocess.STDOUT, timeout=240)
        lines = log.read_text(errors="replace").splitlines()
        for line in lines:
            if "WARNING:" in line or "ERROR:" in line:
                print(f"{label}: {line}", flush=True)
        if result.returncode or any("ERROR:" in line for line in lines):
            raise SystemExit(f"Failed {label}, exit {result.returncode}. See {log}")
        return lines

    launch("import", "--headless", "--editor", "--quit")
    options = ["--headless"] if args.renderer == "headless" else [
        "--rendering-method", args.renderer, "--disable-vsync", "--resolution", "1280x720"]
    with (out / "summary.csv").open("w", newline="") as csvfile:
        writer = None
        for trial in range(1, args.repeats + 1):
            for name in settings["scenarios"]:
                label = f"{trial}-{name}"
                lines = launch(label, *options, "--fixed-fps", "60", "--script", str(PROBE), "--", name)
                data, = [json.loads(line[7:]) for line in lines if line.startswith("RD030X ")]
                if data["scenario"] != name or data["physics"] != "JoltPhysicsDirectSpaceState3D" or data["hz"] != 60:
                    raise SystemExit(f"Unexpected scenario or physics space in {label}")
                if args.renderer != "headless" and (data["renderer"] != args.renderer or
                        data["display"] == "headless" or data["viewport"] != "(1280, 720)"):
                    raise SystemExit(f"Renderer or size fallback in {label}. Check logs before comparing")
                row = summary(data, trial)
                if writer is None:
                    writer = csv.DictWriter(csvfile, fieldnames=row.keys())
                    writer.writeheader()
                writer.writerow(row)
                csvfile.flush()
                print(f"{label} frame median {row['frame_p50_ms']} ms, p95 {row['frame_p95_ms']} ms", flush=True)

    if args.renderer != "headless":
        env["RD026_CAPTURE"] = str(out)
        lines = launch("rd026", *options, "--script", "tests/fixtures/rd026/benchmark.gd")
        views = [json.loads(line[11:]) for line in lines if line.startswith("RD026 PERF ")]
        if len(views) != 2 or any(view["backend"] != args.renderer for view in views):
            raise SystemExit("Unverified RD-026 capture, inspect rd026.log")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--output", type=Path, required=True, help="New directory outside checkout")
    parser.add_argument("--renderer", choices=["headless", "gl_compatibility", "forward_plus"], default="headless")
    parser.add_argument("--scenario", action="append", choices=SCENARIOS, help="Default is all, repeat to select several")
    parser.add_argument("--repeats", type=int, default=3)
    args = parser.parse_args()
    if args.scenario and len(set(args.scenario)) != len(args.scenario):
        parser.error("Use --repeats to repeat scenarios")
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    with tempfile.TemporaryDirectory(prefix="rd030x-") as directory:
        run(args, Path(directory))
