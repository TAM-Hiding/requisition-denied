"""Independent file-cache and worker protocol checks, including optional real engines."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import voice
import voice_neural


def run():
    checks = 0
    def check(condition, name):
        nonlocal checks
        if not condition:
            raise AssertionError(name)
        checks += 1

    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        cache = base / "cache"
        response = base / "response.json"
        def request(action, profile="slt", text="", env=None):
            response.unlink(missing_ok=True)
            result = subprocess.run([sys.executable, str(Path(voice.__file__)), action, "--voice", profile,
                                     "--text", text, "--cache-dir", str(cache), "--response", str(response)],
                                    env=env, capture_output=True, timeout=15)
            data = json.loads(response.read_text())
            check(bool(data["ok"]) == (result.returncode == 0), "atomic response and exit status agree")
            return data

        check(request("clear")["cache_bytes"] == 0, "new cache empty")
        fake_home = dict(os.environ, RD_AURORA_VOICE_HOME=str(base / "absent"))
        missing = request("synth", "ljspeech", "Waiting here.", fake_home)
        check(not missing["ok"] and "unavailable" in missing["error"], "missing neural profile is explicit")
        for i in range(100):
            (cache / (f"{i:064x}.wav")).write_bytes(bytes(100000))
        keep = cache / "operator.wav"
        keep.write_bytes(b"unrelated")
        stale = cache / ".aurora-flite-abandoned.part"
        stale.write_bytes(b"interrupted")
        outside = base / "outside"
        outside.touch()
        link = cache / ("f"*64 + ".wav")
        link.symlink_to(outside)
        size = voice.prune(cache)
        check(size <= voice.CACHE_BYTES and len(voice.entries(cache)) <= voice.CACHE_FILES, "hard count and byte caps")
        check(not stale.exists(), "interrupted temporary synthesis cleaned up")
        check(keep.exists() and outside.exists() and link.is_symlink(), "foreign and symlink entries preserved")
        check(request("clear")["cache_bytes"] == 0, "clear evicts managed PCM")
        for profile in voice.VOICES:
            available = request("status", profile)
            if not available["ok"]:
                print(f"Skipping optional {profile} synthesis ({available['error']})")
                continue
            bad = request("synth", profile, "X"*221)
            check(not bad["ok"], "oversized line rejected")
            line = "The hoist has stopped."
            first = request("synth", profile, line)
            path = Path(first["path"])
            check(voice.valid_pcm(path) and not first["cached"], "actual uncached mono PCM")
            second = request("synth", profile, line)
            check(second["cached"] and second["path"] == first["path"], "repeat hits identical PCM")
            path.write_bytes(b"interrupted")
            third = request("synth", profile, line)
            check(not third["cached"] and voice.valid_pcm(path), "bad PCM regenerated")
            if profile in voice_neural.PROFILES:
                command = voice_neural.ACKNOWLEDGEMENTS[0]
                prepared = voice_neural.prepared_path(voice_neural.install_path(profile), profile, command)
                ack = request("synth", profile, command)
                check(ack.get("prepared", False) == voice.valid_pcm(prepared), "Older installs synthesize missing prepared commands")
                check(voice.valid_pcm(Path(ack["path"])), "First acknowledgement is valid mono PCM")
                if ack.get("prepared"):
                    check(Path(ack["path"]).read_bytes() == prepared.read_bytes(), "Bundled command keeps exact speaker PCM")
    print(f"Aurora speech worker: {checks} checks passed")


if __name__ == "__main__":
    run()
