"""Optional Kokoro and Piper voice profiles rendered by the pinned Sherpa-ONNX CPU runtime."""
import hashlib
import json
import os
from pathlib import Path
import sys

VOICE = "af_sarah"
PROFILES = {
    "af_sarah": ("kokoro-int8-multi-lang-v1_0", 132353410,
                 "72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653"),
    "ljspeech": ("en_US-ljspeech-medium", 67169893,
                 "3dfb4b759d8be032a4903a9538d128b0fda2a06ab1de6cbc2d93a97e2dd83dba"),
    "cori": ("en_GB-cori-medium", 67257412,
             "49c9a5361bbdd95d7ca9687c4de11e5908481f65e7c7c368960df79949fdac2b"),
    "kristin": ("en_US-kristin-medium", 67259230,
                "c2206f572df2956c50b1ae3367eebce3853c663e890cba8048cd62b1e4dbe6c7"),
}
# Optional acceleration for the four commands. A later change of wording simply
# takes the ordinary synthesis path, with the same speaker and playback rules.
ACKNOWLEDGEMENTS = ("I'll follow.", "I'll wait here.", "On my way.", "Resuming my inspection.")


def revision(name):
    if name == "af_sarah":
        return "sherpa-onnx-1.12.31/kokoro-int8-v1.0/" + PROFILES[name][2] + "/sid9/en-us/rate1"
    return "sherpa-onnx-1.12.31/piper-" + name + "/" + PROFILES[name][2] + "/sid0/rate1"


def model_dir(name):
    if name == "af_sarah":
        return PROFILES[name][0]
    return "vits-piper-" + PROFILES[name][0]


def install_path(name=VOICE):
    data = Path(os.environ.get("XDG_DATA_HOME", "") or Path.home() / ".local/share")
    base = Path(os.environ.get("RD_AURORA_VOICE_HOME", "") or data / "requisition-denied" / "aurora" / "voice")
    return base / ("%s-py%d%d" % (name, *sys.version_info[:2]))


def status(name):
    path = install_path(name)
    try:
        with (path / "installed.json").open() as f:
            record = json.load(f)
    except (OSError, ValueError) as error:
        raise RuntimeError(f"{name} unavailable. Run voice_install.py --voice {name} with this Python.") from error
    model = path / model_dir(name)
    libs = path / "runtime" / "sherpa_onnx" / "lib"
    files = ["model.int8.onnx", "voices.bin", "lexicon-us-en.txt"] if name == "af_sarah" else [PROFILES[name][0] + ".onnx"]
    required = (*(model / f for f in files), model / "tokens.txt",
                model / "espeak-ng-data" / "phontab", libs / "libonnxruntime.so")
    if (not isinstance(record, dict) or record.get("revision") != revision(name)
            or type(record.get("bytes")) is not int or record["bytes"] <= 0
            or not all(item.is_file() for item in required)
            or not any(libs.glob("_sherpa_onnx.*.so"))):
        raise RuntimeError(f"{name} installation incomplete. Reinstall the voice.")
    return record["bytes"]


def load_engine(name, root):
    os.environ["OPENBLAS_NUM_THREADS"] = "1"
    os.environ["OMP_NUM_THREADS"] = "1"
    sys.path.insert(0, str(root / "runtime"))
    import sherpa_onnx
    model = root / model_dir(name)
    if name == "af_sarah":
        kokoro = sherpa_onnx.OfflineTtsKokoroModelConfig(
            model=str(model / "model.int8.onnx"), voices=str(model / "voices.bin"),
            lexicon=str(model / "lexicon-us-en.txt"), tokens=str(model / "tokens.txt"),
            data_dir=str(model / "espeak-ng-data"), lang="en-us")
        backend = {"kokoro": kokoro}
    else:
        vits = sherpa_onnx.OfflineTtsVitsModelConfig(
            model=str(model / (PROFILES[name][0] + ".onnx")),
            tokens=str(model / "tokens.txt"), data_dir=str(model / "espeak-ng-data"))
        backend = {"vits": vits}
    config = sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(
        **backend, num_threads=1, provider="cpu"))
    if not config.validate():
        raise RuntimeError(f"Voice {name} profile failed validation")
    return sherpa_onnx.OfflineTts(config)


def render(engine, text, dest, name, speed=1.0):
    import sherpa_onnx
    audio = engine.generate(text, sid=9 if name == "af_sarah" else 0, speed=speed)
    if not sherpa_onnx.write_wave(str(dest), audio.samples, audio.sample_rate):
        raise RuntimeError("Could not write generated PCM")


def prepared_path(root, name, text):
    key = hashlib.sha256((revision(name) + "\n" + text).encode()).hexdigest()
    return root / "commands" / (key + ".wav")
