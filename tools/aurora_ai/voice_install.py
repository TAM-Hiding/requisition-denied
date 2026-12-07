#!/usr/bin/env python3
"""User-invoked installation of Aurora's optional single-speaker neural profile."""
import argparse
import hashlib
import json
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request

from voice_neural import ARCHIVE_SHA, MODEL_DIR, REVISION, install_path

URL = "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/" + MODEL_DIR + ".tar.bz2"


def install(archive_path):
    dest = install_path()
    dest.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    if dest.exists():
        raise SystemExit("Voice directory already exists. To replace this profile, use --remove first.")
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        scratch = Path(tmp)
        staged = scratch / "stage"
        staged.mkdir()
        archive = scratch / "piper.tar.bz2"
        digest = hashlib.sha256()
        src = archive_path.open("rb") if archive_path else urllib.request.urlopen(URL, timeout=45)
        with src, archive.open("wb") as out:
            while chunk := src.read(1024 * 1024):
                if out.tell() + len(chunk) > 67169893:
                    raise ValueError("Archive exceeds pinned size")
                out.write(chunk)
                digest.update(chunk)
        if digest.hexdigest() != ARCHIVE_SHA:
            raise ValueError("Archive failed published profile SHA-256 verification")
        # Python 3.10 installations may lack the newer extractall filters.
        # This signed-off profile contains directories and regular files only.
        with tarfile.open(archive) as tar:
            for entry in tar:
                parts = Path(entry.name).parts
                if not parts or parts[0] != MODEL_DIR or ".." in parts or not (entry.isdir() or entry.isfile()):
                    raise ValueError("Unexpected archive member")
                local = staged.joinpath(*parts)
                if entry.isdir():
                    local.mkdir(parents=True, exist_ok=True)
                else:
                    local.parent.mkdir(parents=True, exist_ok=True)
                    with tar.extractfile(entry) as source, local.open("xb") as target:
                        shutil.copyfileobj(source, target)
        subprocess.run([sys.executable, "-m", "pip", "install", "--disable-pip-version-check",
                        "--no-deps", "--only-binary=:all:", "--no-compile", "--require-hashes",
                        "--target", str(staged / "runtime"),
                        "-r", str(Path(__file__).with_name("voice_requirements.txt"))], check=True)
        count = sum(p.stat().st_size for p in staged.rglob("*") if p.is_file())
        (staged / "installed.json").write_text(json.dumps({"revision": REVISION, "bytes": count}))
        staged.rename(dest)
        print(f"Installed {count:,} bytes at {dest}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="use an already downloaded, hash-checked model archive")
    parser.add_argument("--remove", action="store_true", help="remove only this interpreter's optional voice profile")
    opts = parser.parse_args()
    if opts.remove:
        target = install_path()
        if target.is_dir() and (target / "installed.json").is_file() and not target.is_symlink():
            shutil.rmtree(target)
        return
    if platform.machine() != "x86_64" or sys.platform != "linux" or not (3,10) <= sys.version_info[:2] <= (3,12):
        raise SystemExit("Pinned speech wheels target Linux x86-64 with Python 3.10, 3.11 or 3.12.")
    install(opts.archive)


if __name__ == "__main__":
    main()
