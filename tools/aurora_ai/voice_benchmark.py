#!/usr/bin/env python3
"""Measure fresh vs resident Piper on the same six utterances. Developer tool only."""
import argparse
import ctypes
import json
import os
from pathlib import Path
import resource
import select
import signal
import subprocess
import sys
import tempfile
import time

import voice_neural

LINES = (
    "I will wait here.",
    "The load appears to be shifting.",
    "An unusually thorough evaluation of the end stops.",
    "That appears to have resolved the fault.",
    "I am curious what you intend to do with that assembly.",
    "Was that necessary?",
)


def rss_kib():
    for line in Path("/proc/self/status").read_text().splitlines():
        if line.startswith("VmRSS:"):
            return int(line.split()[1])
    return 0


def resident(directory, profile, parent, speed):
    # This experiment accepts a bounded sequence of audition line indices on
    # an inherited pipe. EOF closes the worker even when the parent exits cleanly.
    if ctypes.CDLL(None).prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != parent:
        return 70
    os.nice(5)
    signal.alarm(60)
    start = time.perf_counter()
    engine = voice_neural.load_engine(profile, voice_neural.install_path(profile))
    print(json.dumps({"init_s": time.perf_counter() - start, "idle_rss_kib": rss_kib()}), flush=True)
    for _ in range(len(LINES)):
        if not select.select([sys.stdin], [], [], 5)[0]:
            return 0
        command = sys.stdin.readline(8).strip()
        if not command:
            return 0
        if not command.isdecimal() or int(command) >= len(LINES):
            return 2
        index = int(command)
        start = time.perf_counter()
        cpu_start = time.process_time()
        voice_neural.render(engine, LINES[index], directory / f"{index}.wav", profile, speed)
        print(json.dumps({"synthesis_s": time.perf_counter() - start,
                          "cpu_s": time.process_time() - cpu_start,
                          "rss_kib": rss_kib(),
                          "peak_rss_kib": resource.getrusage(resource.RUSAGE_SELF).ru_maxrss}), flush=True)
    return 0


def read_reply(proc, timeout=30):
    if not select.select([proc.stdout], [], [], timeout)[0]:
        raise TimeoutError("Voice benchmark worker missed its deadline")
    return json.loads(proc.stdout.readline())


def resident_run(directory, profile, speed):
    args = [sys.executable, __file__, str(directory), "--voice", profile, "--resident-parent",
            str(os.getpid()), "--speed", str(speed)]
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as proc:
        try:
            data = read_reply(proc)
            ticks = int(Path(f"/proc/{proc.pid}/stat").read_text().split()[13])
            time.sleep(.5)
            data["idle_user_ticks_over_half_second"] = int(Path(f"/proc/{proc.pid}/stat").read_text().split()[13]) - ticks
            data["warm"] = []
            for index in range(len(LINES)):
                start = time.perf_counter()
                proc.stdin.write(str(index) + "\n")
                proc.stdin.flush()
                reply = read_reply(proc)
                reply["round_trip_s"] = time.perf_counter() - start
                data["warm"].append(reply)
            proc.stdin.close()
            if proc.wait(timeout=5):
                raise RuntimeError("Voice benchmark failed")
            return data
        finally:
            if proc.poll() is None:
                proc.kill()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--voice", choices=voice_neural.PROFILES, default="ljspeech")
    parser.add_argument("--speed", type=float, choices=(.94, 1., 1.04), default=1.)
    parser.add_argument("--resident-parent", type=int, help=argparse.SUPPRESS)
    parser.add_argument("--fresh", action="store_true", help="also measure production fresh workers at their normal rate")
    args = parser.parse_args()
    args.directory.mkdir(parents=True, exist_ok=True)
    if args.resident_parent is not None:
        return resident(args.directory, args.voice, args.resident_parent, args.speed)
    voice_neural.status(args.voice)
    data = resident_run(args.directory, args.voice, args.speed)
    if args.fresh:
        if args.speed != 1:
            parser.error("fresh runtime always uses the configured native rate")
        data["fresh_s"] = []
        with tempfile.TemporaryDirectory() as temp_dir:
            for index, line in enumerate(LINES):
                start = time.perf_counter()
                job = subprocess.run([sys.executable, str(Path(__file__).with_name("voice.py")),
                                      "synth", "--voice", args.voice, "--cache-dir", temp_dir, "--text", line],
                                     capture_output=True, text=True, timeout=18, check=True)
                elapsed = time.perf_counter() - start
                if json.loads(job.stdout)["cached"]:
                    raise RuntimeError("Unexpected cache hit")
                data["fresh_s"].append(elapsed)
    print(json.dumps(data, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
