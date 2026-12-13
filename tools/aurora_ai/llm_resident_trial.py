#!/usr/bin/env python3
"""Time four cases in the same native harness, fresh vs resident, on Linux."""
import argparse
import json
import os
from pathlib import Path
import select
import subprocess
import tempfile
import time

import llm


def status(pid):
    return {s.split(":")[0]: int(s.split()[1])
            for s in Path(f"/proc/{pid}/status").read_text().splitlines()
            if s.startswith(("VmRSS:", "VmHWM:"))}


def cpu(pid):
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
    return (int(fields[11]) + int(fields[12])) / os.sysconf("SC_CLK_TCK")


def read_line(stream, timeout=25):
    end = time.monotonic() + timeout
    data = bytearray()
    while len(data) <= 1024 and select.select([stream], [], [], max(0, end-time.monotonic()))[0]:
        byte = os.read(stream.fileno(), 1)
        if byte == b"\n":
            return data.decode()
        if not byte:
            raise ValueError("worker exited without a complete response")
        data += byte
    raise TimeoutError("worker exceeded deadline or output limit")


def trial(executable, cases):
    runtime, model = llm.assets("small")
    parent = os.getpid()
    start = time.monotonic()
    worker = subprocess.Popen([str(executable), str(model), str(runtime.parent)],
                              cwd=runtime.parent, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, env={"LD_LIBRARY_PATH": str(runtime.parent)},
                              preexec_fn=lambda: llm.child_guard(parent))
    result = {"jobs": []}
    try:
        if read_line(worker.stdout) != "ready":
            raise ValueError("failed to initialize resident model")
        result["load_s"] = round(time.monotonic() - start, 3)
        result["load_cpu_s"] = cpu(worker.pid)
        for index, case in enumerate(cases):
            data = case["request"]
            key, text = llm.build_prompt(data)
            prompt, grammar = text.encode(), llm.grammar(key, data).encode()
            started, before = time.monotonic(), cpu(worker.pid)
            worker.stdin.write(f"{len(prompt)} {len(grammar)}\n".encode() + prompt + grammar)
            worker.stdin.flush()
            raw = read_line(worker.stdout)
            result["jobs"].append({"case": case["case"], "wall_s": round(time.monotonic() - started, 3),
                                   "cpu_s": round(cpu(worker.pid) - before, 3), "raw": raw,
                                   "schema_valid": bool(llm.validate(json.loads(raw), key))})
            if index == 0:
                result["after_first_kib"] = status(worker.pid)
                if len(cases) > 1:
                    before = cpu(worker.pid)
                    time.sleep(1)
                    result["idle_cpu_s_per_second"] = round(cpu(worker.pid) - before, 3)
        worker.stdin.close()
        result["exit"] = worker.wait(3)
    finally:
        if worker.poll() is None:
            worker.kill()
            worker.wait()
        worker.stdout.close()
        if not worker.stdin.closed:
            worker.stdin.close()
    return result


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("llama_headers", type=Path, help="llama.cpp source tree tagged b6780")
    ap.add_argument("cases", type=Path)
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    runtime, _ = llm.assets("small")
    cases = json.loads(args.cases.read_text())[:4]
    with tempfile.TemporaryDirectory() as temp:
        executable = Path(temp) / "trial"
        subprocess.run(["c++", "-std=c++17", "-O2", "-I", str(args.llama_headers/"include"),
                        "-I", str(args.llama_headers/"ggml/include"), str(Path(__file__).with_suffix(".cpp")),
                        "-L", str(runtime.parent), "-Wl,-rpath-link," + str(runtime.parent),
                        "-lllama", "-lggml", "-o", str(executable)], check=True)
        report = {"profile": "Qwen3-0.6B Q4_K_M", "threads": 2, "context": 1024,
                  "fresh": [trial(executable, [case]) for case in cases], "resident": trial(executable, cases)}
    args.output.write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
