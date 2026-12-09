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

import voice_neural

BASE_URL = "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/"


def prepare_commands(name, root):
    engine = voice_neural.load_engine(name, root)
    commands = root / "commands"
    commands.mkdir(exist_ok=True)
    for text in voice_neural.ACKNOWLEDGEMENTS:
        target = voice_neural.prepared_path(root, name, text)
        with tempfile.NamedTemporaryFile(dir=commands, suffix=".wav", delete=False) as f:
            scratch = Path(f.name)
        try:
            voice_neural.render(engine, text, scratch, name)
            scratch.replace(target)
        finally:
            scratch.unlink(missing_ok=True)


def record_install(name, root):
    marker = root / "installed.json"
    count = sum(p.stat().st_size for p in root.rglob("*") if p.is_file() and p != marker)
    with tempfile.NamedTemporaryFile(dir=root, mode="w", delete=False) as f:
        scratch = Path(f.name)
        json.dump({"revision": voice_neural.revision(name), "bytes": count}, f)
    try:
        scratch.replace(marker)
    finally:
        scratch.unlink(missing_ok=True)
    return count


def install(name, archive_path):
    dest = voice_neural.install_path(name)
    model_dir = voice_neural.model_dir(name)
    _, size, checksum = voice_neural.PROFILES[name]
    url = BASE_URL + model_dir + ".tar.bz2"
    dest.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    if dest.exists():
        raise SystemExit("Voice directory already exists. To replace this profile, use --remove first.")
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        scratch = Path(tmp)
        staged = scratch / "stage"
        staged.mkdir()
        archive = scratch / "model.tar.bz2"
        digest = hashlib.sha256()
        src = archive_path.open("rb") if archive_path else urllib.request.urlopen(url, timeout=45)
        with src, archive.open("wb") as out:
            while chunk := src.read(1024 * 1024):
                if out.tell() + len(chunk) > size:
                    raise ValueError("Archive exceeds pinned size")
                out.write(chunk)
                digest.update(chunk)
        if digest.hexdigest() != checksum:
            raise ValueError("Archive failed published profile SHA-256 verification")
        # Python 3.10 installations may lack the newer extractall filters.
        # This signed-off profile contains directories and regular files only.
        with tarfile.open(archive) as tar:
            for entry in tar:
                parts = Path(entry.name).parts
                if not parts or parts[0] != model_dir or ".." in parts or not (entry.isdir() or entry.isfile()):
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
        prepare_commands(name, staged)
        count = record_install(name, staged)
        staged.rename(dest)
        print(f"Installed {count:,} bytes at {dest}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="use an already downloaded, hash-checked model archive")
    parser.add_argument("--voice", choices=voice_neural.PROFILES, default=voice_neural.VOICE)
    actions = parser.add_mutually_exclusive_group()
    actions.add_argument("--prepare-commands", action="store_true", help="prepare acknowledgements for an already installed voice")
    actions.add_argument("--remove", action="store_true", help="remove only this interpreter's optional voice profile")
    opts = parser.parse_args()
    if opts.remove:
        target = voice_neural.install_path(opts.voice)
        if target.is_dir() and (target / "installed.json").is_file() and not target.is_symlink():
            shutil.rmtree(target)
        return
    if platform.machine() != "x86_64" or sys.platform != "linux" or not (3,10) <= sys.version_info[:2] <= (3,12):
        raise SystemExit("Pinned speech wheels target Linux x86-64 with Python 3.10, 3.11 or 3.12.")
    if opts.prepare_commands:
        voice_neural.status(opts.voice)
        target = voice_neural.install_path(opts.voice)
        prepare_commands(opts.voice, target)
        record_install(opts.voice, target)
    else:
        install(opts.voice, opts.archive)


if __name__ == "__main__":
    main()
