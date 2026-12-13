#!/usr/bin/env python3
"""One local Aurora speech job. PCM stays on this machine; no daemon or child processes."""
import argparse
import ctypes
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import sys
import tempfile
import time
import wave

import voice_neural

VOICES = (*voice_neural.PROFILES, "slt")
CACHE_BYTES = 8 * 1024 * 1024
CACHE_FILES = 96
MAX_AUDIO_BYTES = 2 * 1024 * 1024
CACHE_FORMAT = "aurora-flite-plain-pcm-v1"
OWNED = re.compile(r"[0-9a-f]{64}\.wav\Z")


def publish_json(result, path):
    if path:
        tmp = None
        try:
            with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False) as output:
                tmp = Path(output.name)
                json.dump(result, output)
            tmp.replace(path)
        finally:
            if tmp:
                tmp.unlink(missing_ok=True)
    else:
        print(json.dumps(result))


def load_voice(name):
    engine = ctypes.CDLL("libflite.so.1")
    if engine.flite_init() != 0:
        raise RuntimeError("Flite initialization failed")
    library = ctypes.CDLL("libflite_cmu_us_" + name + ".so.1")
    register = getattr(library, "register_cmu_us_" + name)
    register.argtypes = [ctypes.c_char_p]
    register.restype = ctypes.c_void_p
    voice = register(None)
    if not voice:
        raise RuntimeError("Flite speaker registration failed")
    engine.flite_text_to_speech.argtypes = [ctypes.c_char_p, ctypes.c_void_p, ctypes.c_char_p]
    engine.flite_text_to_speech.restype = ctypes.c_float
    # Fingerprint the actual engine, voice, phonemizer and lexicon selected by
    # the system linker. Replacing any dependency creates new cache keys.
    files = set()
    for line in Path("/proc/self/maps").read_text().splitlines():
        fields = line.split(maxsplit=5)
        if len(fields) == 6 and Path(fields[-1]).name.startswith("libflite"):
            files.add(Path(fields[-1]))
    if not files:
        raise RuntimeError("Cannot identify installed speech libraries")
    digest = hashlib.sha256()
    for file in sorted(files):
        digest.update(file.name.encode())
        with file.open("rb") as stream:
            for chunk in iter(lambda: stream.read(131072), b""):
                digest.update(chunk)
    return engine, library, voice, digest.hexdigest(), sum(f.stat().st_size for f in files)


def entries(cache):
    return [p for p in cache.iterdir() if OWNED.fullmatch(p.name) and p.is_file() and not p.is_symlink()]


def prune(cache, clear=False):
    # Only this worker's digest-named regular files and abandoned temp files.
    # A process holding this cache's lock is the sole publisher.
    for p in cache.glob(".aurora-flite-*.part"):
        if not p.is_dir():
            p.unlink(missing_ok=True)
    files = sorted(entries(cache), key=lambda p: p.stat().st_mtime_ns, reverse=True)
    size = 0
    for index, file in enumerate(files):
        n = file.stat().st_size
        if clear or index >= CACHE_FILES or size + n > CACHE_BYTES:
            file.unlink()
        else:
            size += n
    return size


def valid_pcm(path):
    if path.is_symlink() or not path.is_file() or not 44 < path.stat().st_size <= MAX_AUDIO_BYTES:
        return False
    try:
        with wave.open(os.fspath(path), "rb") as stream:
            frames = stream.getnframes()
            return (stream.getnchannels() == 1 and stream.getsampwidth() == 2
                    and 8000 <= stream.getframerate() <= 48000
                    and 0 < frames <= 30 * stream.getframerate()
                    and len(stream.readframes(frames)) == 2 * frames)
    except (OSError, EOFError, wave.Error):
        return False


def run(args):
    cache = args.cache_dir.absolute()
    cache.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (cache / ".aurora-flite.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        used = prune(cache, clear=args.action == "clear")
        result = {"ok": True, "voice": args.voice, "cache_bytes": used}
        if args.action == "clear":
            return result
        start = time.monotonic()
        if args.voice in voice_neural.PROFILES:
            engine_name = "Kokoro / Sherpa-ONNX" if args.voice == "af_sarah" else "Piper / Sherpa-ONNX"
            version = voice_neural.revision(args.voice)
            size = voice_neural.status(args.voice)
        else:
            engine_name = "CMU Flite"
            engine, library, voice, version, size = load_voice(args.voice)
        result.update(engine=engine_name, revision=version, installed_voice_bytes=size)
        if args.action == "status":
            return result
        text = " ".join(args.text.split())
        if not 0 < len(text) <= 220 or not any(c.isalpha() for c in text):
            raise ValueError("Expected a short spoken line (1 to 220 characters)")
        key = hashlib.sha256(json.dumps([CACHE_FORMAT, version, args.voice, text]).encode()).hexdigest()
        path = cache / (key + ".wav")
        hit = valid_pcm(path)
        if hit:
            path.touch()
        else:
            with tempfile.NamedTemporaryFile(prefix=".aurora-flite-", suffix=".part", dir=cache, delete=False) as output:
                temp_path = Path(output.name)
            try:
                if args.voice in voice_neural.PROFILES:
                    root = voice_neural.install_path(args.voice)
                    prepared = voice_neural.prepared_path(root, args.voice, text)
                    if text in voice_neural.ACKNOWLEDGEMENTS and valid_pcm(prepared):
                        shutil.copyfile(prepared, temp_path)
                        result["prepared"] = True
                    else:
                        voice_neural.render(voice_neural.load_engine(args.voice, root), text, temp_path, args.voice)
                else:
                    engine.flite_text_to_speech(text.encode(), voice, os.fsencode(temp_path))
                if not valid_pcm(temp_path):
                    raise RuntimeError("Engine failed to produce bounded mono PCM")
                temp_path.replace(path)
            finally:
                temp_path.unlink(missing_ok=True)
        result.update(path=str(path), cached=hit, cache_bytes=prune(cache),
                      synthesis_ms=round(1000 * (time.monotonic() - start), 2))
        return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("synth", "status", "clear"))
    parser.add_argument("--cache-dir", required=True, type=Path)
    parser.add_argument("--voice", choices=VOICES, default=voice_neural.VOICE)
    parser.add_argument("--text", default="")
    parser.add_argument("--response", type=Path)
    parser.add_argument("--parent-pid", type=int, help="terminate if the launching game exits")
    args = parser.parse_args()
    if args.parent_pid is not None:
        # Linux PR_SET_PDEATHSIG. Verify after registering to close the startup race.
        if ctypes.CDLL(None).prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != args.parent_pid:
            return 70
    os.nice(5)
    signal.alarm(12 if args.voice in voice_neural.PROFILES else 5)
    try:
        result = run(args)
    except (OSError, RuntimeError, ValueError, AttributeError, ImportError) as error:
        result = {"ok": False, "error": str(error)[:200]}
    publish_json(result, args.response)
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
