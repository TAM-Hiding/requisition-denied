#!/usr/bin/env python3
"""One bounded, offline utterance job. No downloads or listeners at runtime."""
import argparse
import ctypes
import json
import os
from pathlib import Path
import re
import resource
import signal
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
MANIFEST = json.loads((HERE / "llm_manifest.json").read_text())
PERSONALITY = (HERE / "llm_personality.txt").read_text().strip()
MOODS = {"neutral", "skeptical", "curious", "pleased", "concerned"}


def asset_root():
    default = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
    return Path(os.environ.get("RD_AURORA_AI_HOME", default / "requisition-denied/aurora-ai"))


def assets(profile):
    root = asset_root()
    return root / "runtime" / "llama-cli", root / "models" / MANIFEST[profile]["filename"]


def available(profile):
    binary, model = assets(profile)
    return binary.is_file() and os.access(binary, os.X_OK) and model.is_file() and model.stat().st_size == MANIFEST[profile]["size"]


def clean(value, limit):
    if not isinstance(value, str):
        raise ValueError("expected text")
    # Strip model control-token delimiters and line breaks, including in labels.
    return " ".join(value.replace("<", "").replace(">", "").replace("|", "").split())[:limit]


def string_list(value, count, width):
    if not isinstance(value, list):
        raise ValueError("expected observation list")
    return [clean(s, width) for s in value[:count]]


def build_prompt(data):
    key = data.get("observation_id")
    if not isinstance(key, str) or not re.fullmatch(r"[A-Za-z0-9_.:/-]{1,100}", key):
        raise ValueError("invalid observation ID")
    context = {"category": clean(data["category"], 56), "facts": string_list(data["facts"], 6, 110),
               "activity": clean(data.get("activity", ""), 100), "recent": string_list(data.get("recent", []), 4, 100)}
    payload = json.dumps(context, ensure_ascii=True, separators=(",", ":"))
    quiet = context["category"] in {"stale", "unobserved", "mechanical_noise", "stock_dispensed", "container_opened"} or any("previously" in f or "repeatedly" in f for f in context["facts"])
    question = ("Does this evidence warrant breaking silence? If not, write SILENCE." if quiet else
                "Write one understated personal remark about the specific mechanical change. Stick to what you can perceive.")
    return key, ("<|im_start|>system\n" + PERSONALITY + "<|im_end|>\n<|im_start|>user\n"
                 + payload + "\n" + question + "<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n")


LEADS = {
    "fastener_broken": ("That fastener", "The fastener", "One less fastener"),
    "fastener_installed": ("That joint", "The bolt", "At least"),
    "assembly_anchored": ("That support", "The frame", "I doubt"),
    "vehicle_overturned": ("The wheels", "That chassis", "I preferred it"),
    "vehicle_seen": ("That chassis", "The wheels", "I wonder"),
    "vehicle_moving": ("The chassis", "Those wheels", "It moves"),
    "crane_failure": ("The crane", "That impact", "I heard"),
    "crane_moving": ("The crane", "The trolley", "There goes"),
    "crane_lifting": ("The load", "That hook", "Up it goes"),
    "maintenance_complete": ("The service panel", "The crane", "That work"),
    "generator_started": ("The generator", "That sound", "It runs"),
    "contact": ("My chassis", "I felt", "I was"),
    "panel_removed": ("That panel", "The cover", "I can"),
}


def grammar(key, category):
    # Defer the silence choice until the model has started its dialogue field.
    # An explicit sentinel avoids small models mistaking an empty JSON template
    # for a completed answer. The wire adapter maps only this sentinel to "".
    def literal(fragment):
        return json.dumps(fragment)
    beginning = literal('{"dialogue":"')
    end = literal(',"observation_id":' + json.dumps(key) + '}')
    quiet = literal('SILENCE","speak":false,"mood":"neutral"')
    spoken = literal('","speak":true,"mood":')
    moods = " | ".join(literal(json.dumps(m)) for m in sorted(MOODS))
    leads = " | ".join(literal(word) for word in LEADS.get(category, ("That", "I", "Well", "The")))
    return (f"root ::= {beginning} (quiet | spoken) {end}\n"
            f"quiet ::= {quiet}\nspoken ::= opening chars [.!] {spoken} mood\n"
            f"opening ::= {leads}\n"
            """chars ::= [A-Za-z0-9 ,':–—’-]*\n"""
            f"mood ::= {moods}\n")


def validate(output, key):
    if not isinstance(output, dict) or set(output) != {"speak", "dialogue", "mood", "observation_id"}:
        raise ValueError("unexpected response fields")
    if output["dialogue"] == "SILENCE" and output["speak"] is False:
        output = dict(output, dialogue="")
    line = output["dialogue"]
    if (type(output["speak"]) is not bool or output["observation_id"] != key or output["mood"] not in MOODS
        or not isinstance(line, str) or len(line) > 155 or len(line.split()) > 25
        or line != clean(line, 155) or bool(line) != output["speak"]):
        raise ValueError("invalid response fields")
    if output["speak"]:
        lower = line.lower()
        if re.search(r"([a-z])\1{3,}", lower):
            raise ValueError("degenerate repeated letters")
        if any(phrase in lower for phrase in ("silence", "not a problem", "no harm", "end of a potential", "end of the construction")):
            raise ValueError("metacommentary or unsupported outcome")
    return output


def child_guard(parent):
    # Godot can terminate this wrapper mid-generation. Reap the compute process
    # even on SIGKILL and close the race between fork and setting PDEATHSIG.
    if ctypes.CDLL(None).prctl(1, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != parent:
        os._exit(70)
    os.nice(5)


def run(profile, data, seed=23, threads=2):
    if not available(profile):
        raise ValueError("local profile unavailable")
    key, prompt = build_prompt(data)
    binary, model = assets(profile)
    args = [str(binary), "-m", str(model), "--no-conversation", "--no-display-prompt", "--simple-io",
            "--no-warmup", "--no-escape", "-ngl", "0", "-t", str(threads), "-tb", str(threads),
            "-c", "1024", "-n", "96", "--seed", str(seed), "--temp", "0.65", "--top-p", "0.85",
            "--grammar", grammar(key, data["category"]), "-p", prompt]
    parent = os.getpid()
    env = {"PATH": os.defpath, "LD_LIBRARY_PATH": str(binary.parent), "LC_ALL": "C"}
    started = time.monotonic()
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    try:
        proc = subprocess.run(args, cwd=binary.parent, env=env, stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, encoding="utf-8", errors="replace",
                              timeout=25, preexec_fn=lambda: child_guard(parent))
    except subprocess.TimeoutExpired:
        raise ValueError("local inference exceeded the 25-second deadline") from None
    if proc.returncode:
        raise ValueError("local inference exited " + str(proc.returncode))
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    metrics = {"wall_s": round(time.monotonic()-started, 3),
               "cpu_s": round(after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime, 3),
               "peak_rss_kib": after.ru_maxrss}
    for label, regex in {"prompt": r"prompt eval time\s*=\s*([.\d]+) ms /\s*(\d+) tokens",
                         "generation": r"(?<!prompt )eval time\s*=\s*([.\d]+) ms /\s*(\d+) runs"}.items():
        match = re.search(regex, proc.stderr)
        if match:
            metrics[label + "_ms"] = float(match[1])
            metrics[label + "_tokens"] = int(match[2])
    # b6780 appends this CLI status marker after EOS, outside the grammar.
    return proc.stdout.strip().removesuffix(" [end of text]").rstrip(), metrics


def atomic_json(path, data):
    fd, name = tempfile.mkstemp(dir=path.parent, prefix=".aurora-")
    try:
        with os.fdopen(fd, "w") as stream:
            json.dump(data, stream, ensure_ascii=True)
        os.replace(name, path)
    finally:
        Path(name).unlink(missing_ok=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--profile", choices=("small", "medium"), default="small")
    ap.add_argument("--probe", action="store_true")
    ap.add_argument("--request", type=Path)
    ap.add_argument("--response", type=Path)
    ap.add_argument("--threads", type=int, choices=(1, 2, 3, 4), default=2)
    ap.add_argument("--consume-request", action="store_true", help="unlink the game-owned input after opening it")
    ap.add_argument("--parent-pid", type=int, help="terminate when the launching game exits")
    args = ap.parse_args()
    if args.parent_pid is not None:
        child_guard(args.parent_pid)
    if args.probe:
        ready = available(args.profile)
        if ready:
            binary, _ = assets(args.profile)
            try:
                version = subprocess.run([str(binary), "--version"], cwd=binary.parent,
                                         env={"LD_LIBRARY_PATH": str(binary.parent), "PATH": os.defpath},
                                         capture_output=True, timeout=3, text=True)
                ready = version.returncode == 0 and "version: 6780 " in version.stderr + version.stdout
            except (OSError, subprocess.SubprocessError):
                ready = False
        print(json.dumps({"profile": args.profile, "available": ready}))
        return 0 if ready else 1
    if not args.request or not args.response:
        ap.error("--request and --response are required")
    try:
        with args.request.open("rb") as stream:
            if args.consume_request:
                args.request.unlink()
            source = stream.read(8193)
        if len(source) > 8192:
            raise ValueError("request too large")
        data = json.loads(source)
        raw, _ = run(args.profile, data, threads=args.threads)
        atomic_json(args.response, validate(json.loads(raw), data["observation_id"]))
        return 0
    except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as error:
        print("Aurora inference unavailable: " + str(error), file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
