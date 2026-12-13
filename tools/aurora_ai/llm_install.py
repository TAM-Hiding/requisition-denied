#!/usr/bin/env python3
"""Download/verify one optional Linux CPU profile. Invoked explicitly by the operator."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import tempfile
import urllib.request
import zipfile

from llm import MANIFEST, asset_root


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as src:
        for block in iter(lambda: src.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def fetch(url, dest, checksum):
    if dest.is_file() and digest(dest) == checksum:
        return
    fd, name = tempfile.mkstemp(dir=dest.parent, prefix=".download-")
    try:
        with os.fdopen(fd, "wb") as out, urllib.request.urlopen(url, timeout=90) as src:
            shutil.copyfileobj(src, out, length=1024 * 1024)
        if digest(Path(name)) != checksum:
            raise ValueError("SHA-256 verification failed for " + dest.name)
        os.replace(name, dest)
    finally:
        Path(name).unlink(missing_ok=True)


def install(profile, remove=False):
    root = asset_root()
    root.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (root / ".install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        models = root / "models"
        runtime = root / "runtime"
        inventory = runtime / ".rd-023-installed.json"
        if remove:
            model = models / MANIFEST[profile]["filename"]
            model.unlink(missing_ok=True)
            (models / (model.name + ".LICENSE")).unlink(missing_ok=True)
            if inventory.is_file() and not any((models / MANIFEST[k]["filename"]).exists() for k in ("small", "medium")):
                for filename in json.loads(inventory.read_text()):
                    if isinstance(filename, str) and Path(filename).name == filename:
                        (runtime / filename).unlink(missing_ok=True)
                inventory.unlink()
            print(f"Removed {profile} from {root}")
            return
        models.mkdir(exist_ok=True)
        runtime.mkdir(exist_ok=True)
        model = MANIFEST[profile]
        url = "https://huggingface.co/{repository}/resolve/{revision}/{filename}".format(**model)
        fetch(model["license_url"], models / (model["filename"] + ".LICENSE"), model["license_sha256"])
        fetch(url, models / model["filename"], model["sha256"])
        release = MANIFEST["runtime"]
        with tempfile.TemporaryDirectory(dir=root) as scratch:
            archive = Path(scratch) / "llama.zip"
            fetch(release["url"], archive, release["sha256"])
            with zipfile.ZipFile(archive) as bundle:
                installed = []
                for info in bundle.infolist():
                    member = Path(info.filename)
                    if member.parent != Path("build/bin"):
                        continue
                    name = member.name
                    if (name not in {"llama-cli", "libggml.so", "libggml-base.so", "libllama.so"}
                        and not name.startswith(("libggml-cpu-", "LICENSE"))):
                        continue
                    candidate = Path(scratch) / name
                    with bundle.open(info) as source, candidate.open("wb") as out:
                        shutil.copyfileobj(source, out)
                    candidate.chmod(0o755 if name == "llama-cli" else 0o644)
                    candidate.replace(runtime / name)
                    installed.append(name)
                inventory.write_text(json.dumps(installed))
        print(f"Installed and verified {profile} in {root}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", choices=("small", "medium"))
    parser.add_argument("--remove", action="store_true", help="remove only assets owned by this install")
    args = parser.parse_args()
    if platform.system() != "Linux" or platform.machine() not in ("x86_64", "AMD64"):
        parser.error("the pinned CPU binary is for Linux x86-64")
    install(args.profile, args.remove)
