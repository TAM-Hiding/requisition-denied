#!/usr/bin/env python3
"""Measure unnormalised output from tests/fixtures/spatial_audio_review.gd."""
import argparse
from array import array
import json
from math import log10, sqrt
from pathlib import Path
import sys
import wave


def measure(path, start=0, seconds=None):
    with wave.open(str(path)) as recording:
        assert recording.getsampwidth() == 2 and recording.getnchannels() == 2
        rate = recording.getframerate()
        recording.setpos(round(start * rate))
        frames = round(seconds * rate) if seconds else recording.getnframes()
        values = array('h', recording.readframes(frames))
        if sys.byteorder != "little":
            values.byteswap()
        left, right = values[::2], values[1::2]
        def db(samples):
            rms = sqrt(sum(x * x for x in samples) / len(samples))
            return round(20 * log10(max(rms, 1.e-4) / 32768), 2)
        peak = max(abs(x) for x in values)
        return dict(seconds=round(len(left)/recording.getframerate(), 2),
                    rms_dbfs=db(values), left_dbfs=db(left), right_dbfs=db(right),
                    peak_pcm=peak)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--master-wav", type=Path, help="16-bit stereo output extracted from master_audio_review.gd movie")
    args = parser.parse_args()
    metrics = {p.stem: measure(p) for p in sorted(args.directory.glob("*.wav"))}
    events = json.loads((args.directory / "events.json").read_text())
    if args.master_wav:
        full, quarter, muted, restored = [measure(args.master_wav, t, 1) for t in (1.75, 4.75, 7.75, 10.75)]
        assert abs(full["rms_dbfs"] - quarter["rms_dbfs"] - 12.04) < 0.7
        assert muted["peak_pcm"] == 0
        assert abs(full["rms_dbfs"] - restored["rms_dbfs"]) < 0.7
        metrics["master_settings"] = dict(full=full, quarter=quarter, muted=muted, restored=restored)
    print(json.dumps(metrics, indent=2))
    for label, cues in {
        "walk-concrete": ["step_concrete"], "walk-steel": ["step_steel"],
        "walk-grate": ["step_grate"], "hammer-steel": ["hammer_steel"],
        "hammer-sheet": ["hammer_sheet"], "hammer-concrete": ["hammer_concrete"], "equipment": ["dock_in","dock_out"],
        "extractor-cycle": ["extractor","motor_start","motor_stop"],
        "coolant-cycle": ["coolant","motor_start","motor_stop"],
        "generator-cycle": ["generator","generator_start","motor_stop"],
    }.items():
        observed = [event[0] for event in events[label]]
        for cue in cues:
            assert cue in observed, (label,cue,observed)
        assert metrics[label]["peak_pcm"] > 0
    near = metrics["pump-01m"]["rms_dbfs"]
    assert metrics["pump-08m"]["rms_dbfs"] < near - 8
    assert metrics["pump-24m"]["rms_dbfs"] < metrics["pump-08m"]["rms_dbfs"] - 5
    assert abs(near - metrics["pump-adjacent-room"]["rms_dbfs"] - 9) < 1.5
    assert abs((near - metrics["pump-minus12"]["rms_dbfs"]) - 12) < 1.5
    for name in ("pump-muted", "pump-off"):
        assert metrics[name]["peak_pcm"] <= 1, (name, metrics[name])
    for x in (-2, 2):
        side = metrics[f"pump-side-{x}"]
        assert x * (side["left_dbfs"] - side["right_dbfs"]) > 6
    assert max(m["peak_pcm"] for m in metrics.values() if "peak_pcm" in m) < 32767


if __name__ == "__main__":
    main()
