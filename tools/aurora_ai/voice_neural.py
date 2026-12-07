"""Pinned single-speaker Piper voice, rendered locally with Sherpa-ONNX."""
import json
import os
from pathlib import Path
import sys

VOICE = "ljspeech"
MODEL_DIR = "vits-piper-en_US-ljspeech-medium"
ARCHIVE_SHA = "3dfb4b759d8be032a4903a9538d128b0fda2a06ab1de6cbc2d93a97e2dd83dba"
REVISION = "sherpa-onnx-1.12.31/piper-ljspeech/" + ARCHIVE_SHA + "/sid0/rate1"


def install_path():
    data = Path(os.environ.get("XDG_DATA_HOME", "") or Path.home() / ".local/share")
    base = Path(os.environ.get("RD_AURORA_VOICE_HOME", "") or data / "requisition-denied" / "aurora" / "voice")
    return base / ("ljspeech-py%d%d" % sys.version_info[:2])


def status():
    path = install_path()
    try:
        with (path / "installed.json").open() as f:
            record = json.load(f)
    except (OSError, ValueError) as error:
        raise RuntimeError("LJSpeech unavailable. Run tools/aurora_ai/voice_install.py with this Python.") from error
    model = path / MODEL_DIR
    libs = path / "runtime" / "sherpa_onnx" / "lib"
    required = (model / "en_US-ljspeech-medium.onnx", model / "tokens.txt",
                model / "espeak-ng-data" / "phontab", libs / "libonnxruntime.so")
    if (not isinstance(record, dict) or record.get("revision") != REVISION
            or type(record.get("bytes")) is not int or record["bytes"] <= 0
            or not all(item.is_file() for item in required)
            or not any(libs.glob("_sherpa_onnx.*.so"))):
        raise RuntimeError("LJSpeech installation incomplete. Reinstall the voice.")
    return record["bytes"]


def render(text, dest):
    root = install_path()
    os.environ["OPENBLAS_NUM_THREADS"] = "1"
    os.environ["OMP_NUM_THREADS"] = "1"
    sys.path.insert(0, str(root / "runtime"))
    import sherpa_onnx
    model = root / MODEL_DIR
    vits = sherpa_onnx.OfflineTtsVitsModelConfig(
        model=str(model / "en_US-ljspeech-medium.onnx"),
        tokens=str(model / "tokens.txt"), data_dir=str(model / "espeak-ng-data"))
    config = sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(
        vits=vits, num_threads=1, provider="cpu"))
    if not config.validate():
        raise RuntimeError("Piper profile failed validation")
    engine = sherpa_onnx.OfflineTts(config)
    audio = engine.generate(text, sid=0, speed=1.0)
    if not sherpa_onnx.write_wave(str(dest), audio.samples, audio.sample_rate):
        raise RuntimeError("Could not write generated PCM")
