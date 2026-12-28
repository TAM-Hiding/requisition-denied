"""Read-only post-import checks. Run with python3 after Godot's editor import."""
import json
from pathlib import Path
import re
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[3]
LOCKER = "99067a5f1e59612450e2360676c29aec"  # Facility.install_approved_layout


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def inspect_import(root, source, uids):
    """The shipped PCM and texture imports each have one platform-neutral target."""
    sidecar = source.with_name(source.name + ".import")
    if not source.is_file() or not source.stat().st_size:
        raise ValueError(f"{source} missing or empty source")
    fields = dict(re.findall(r'^(source_file|uid|path)="([^"]*)"$',
                             sidecar.read_text(encoding="utf-8"), re.MULTILINE))
    if fields.get("source_file") != "res://" + source.relative_to(root).as_posix():
        raise ValueError(f"{sidecar} has a mismatched source_file")
    uid = fields.get("uid", "")
    if not re.fullmatch("uid://[a-z0-9]+", uid):
        raise ValueError(f"{sidecar} has no valid UID")
    if uid in uids:
        raise ValueError(f"{sidecar} shares {uid} with {uids[uid]}")
    uids[uid] = sidecar
    target = fields.get("path", "")
    if not re.fullmatch(r"res://\.godot/imported/[^/]+\.(sample|ctex)", target):
        raise ValueError(f"{sidecar} has no supported imported PCM/texture path")
    cached = root / target.removeprefix("res://")
    if not cached.is_file() or not cached.stat().st_size:
        raise ValueError(f"{source} needs reimport, missing or empty {target}")


def inspect_inputs(root):
    data = root / "data"
    layout = data / "layouts/engineering_hall_approved.json"
    catalog = data / "audio/catalog.json"
    doc = json.loads(layout.read_text(encoding="utf-8"), object_pairs_hook=unique)
    if not isinstance(doc, dict) or not isinstance(doc.get("records"), list):
        raise ValueError(f"{layout} needs a records array")
    if not any(isinstance(row, dict) and row.get("id") == LOCKER and row.get("type") == "lockers"
               for row in doc["records"]):
        raise ValueError(f"{layout} missing the authored RD017 locker {LOCKER}")
    cues = json.loads(catalog.read_text(encoding="utf-8"), object_pairs_hook=unique)
    banks = {src.stem for src in catalog.parent.glob("*.wav")}
    if not isinstance(cues, dict) or not cues:
        raise ValueError(f"{catalog} needs a nonempty cue dictionary")
    if banks != cues.keys():
        raise ValueError(f"{catalog} WAV/catalog mismatch, check {sorted(banks ^ cues.keys())}")
    return len(cues)


class Assets(unittest.TestCase):
    def test_runtime(self):
        banks = inspect_inputs(ROOT)
        uids = {}
        data = ROOT / "data"
        sources = {ROOT / "icon.svg"}
        for ext in ("wav", "png", "svg"):
            sources.update(data.rglob("*." + ext))
            sources.update(side.with_suffix("") for side in data.rglob(f"*.{ext}.import"))
        for source in sorted(sources):
            with self.subTest(asset=source.relative_to(ROOT)):
                inspect_import(ROOT, source, uids)
        print(f"RD-030X assets · {len(sources)} source/import pairs · {banks} audio banks")

    def test_duplicate_cue(self):
        with self.assertRaisesRegex(ValueError, "duplicate JSON key"):
            json.loads('{"test": {}, "test": {}}', object_pairs_hook=unique)

    def test_missing_inputs(self):
        with tempfile.TemporaryDirectory() as tmp:
            layout = Path(tmp) / "data/layouts/engineering_hall_approved.json"
            catalog = Path(tmp) / "data/audio/catalog.json"
            for path in (layout, catalog):
                path.parent.mkdir(parents=True)
            layout.write_text('{"records": []}', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "RD017 locker"):
                inspect_inputs(Path(tmp))
            record = {"id": LOCKER, "type": "lockers"}
            layout.write_text(json.dumps({"records": [record]}), encoding="utf-8")
            catalog.write_text('[{}]', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "cue dictionary"):
                inspect_inputs(Path(tmp))
            catalog.write_text('{"vent_bed": {}}', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "vent_bed"):
                inspect_inputs(Path(tmp))

    def test_cache_damage(self):
        # Mutate only a temporary mock, never the active project cache.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "vent.wav"
            source.write_bytes(b"source")
            sidecar = root / "vent.wav.import"
            sidecar.write_text('source_file="res://vent.wav"\nuid="uid://a1"\n'
                               'path="res://.godot/imported/vent.sample"\n', encoding="utf-8")
            cached = root / ".godot/imported/vent.sample"
            cached.parent.mkdir(parents=True)
            for state in ("missing", "empty"):
                if state == "empty":
                    cached.touch()
                with self.assertRaisesRegex(ValueError, "needs reimport"):
                    inspect_import(root, source, {})
            cached.write_bytes(b"cache")
            uids = {}
            inspect_import(root, source, uids)
            with self.assertRaisesRegex(ValueError, "shares uid"):
                inspect_import(root, source, uids)
            source.unlink()
            with self.assertRaisesRegex(ValueError, "empty source"):
                inspect_import(root, source, {})


if __name__ == "__main__":
    unittest.main()
