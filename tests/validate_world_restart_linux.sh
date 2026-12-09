#!/usr/bin/env bash
# Run with an active Linux graphical display and Godot 4.7.2.
# Saves, launcher registration and configuration use a private XDG profile.
set -euo pipefail
root_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
evidence="${1:?Pass a new directory for screenshots and reports}"
mkdir -p "$evidence"
evidence="$(realpath "$evidence")"
if [[ -e "$evidence/create.json" ]]; then
  echo "Choose a new evidence directory." >&2
  exit 1
fi
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/project"
cp -R -- "$root_dir"/{scripts,scenes,data,packaging,icon.svg,icon.svg.import,project.godot} "$work/project/"
cp "$root_dir/tests/fixtures/world_restart.gd" "$work/project/"
printf '\n[autoload]\n\nRestartDriver="*res://world_restart.gd"\n' >> "$work/project/project.godot"
export XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state" XDG_CONFIG_HOME="$work/config"
export RD_RESTART_EVIDENCE="$evidence"
# Route the launcher's engine configuration to the real graphical executable.
# Imports must use the ordinary editor flags the production installer supplies.
export RD_RESTART_ENGINE="$(command -v "${GODOT_BIN:-godot}")"
cat >"$work/test-engine" <<'ENGINE'
#!/usr/bin/env bash
set -eu
case " $* " in
  *' --version '*|*' --headless '*) exec "$RD_RESTART_ENGINE" "$@";;
esac
exec "$RD_RESTART_ENGINE" "$@" --rendering-method gl_compatibility --audio-driver Dummy --resolution 1000x620 --fixed-fps 60
ENGINE
chmod +x "$work/test-engine"
export GODOT_BIN="$work/test-engine"
cd "$work/project"
packaging/linux/install > "$evidence/installation.log" 2>&1
RD_RESTART_STAGE=create timeout 180 packaging/linux/launch > "$evidence/create.log" 2>&1
export RD_RESTART_STAGE=desktop
gio launch "$XDG_DATA_HOME/applications/org.tamhiding.RequisitionDenied.desktop"
for ((i=0; i<180; i++)); do
  if [[ -f "$evidence/desktop.json" ]]; then break; fi
  sleep 1
done
cp "$XDG_STATE_HOME/requisition-denied/launch.log" "$evidence/desktop.log"
test -s "$evidence/desktop.json"
# Wait for complete graphical process termination, including Godot teardown.
desktop_pid="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["pid"])' "$evidence/desktop.json")"
for ((i=0; i<120; i++)); do
  if ! kill -0 "$desktop_pid" 2>/dev/null; then break; fi
  sleep 0.25
done
if kill -0 "$desktop_pid" 2>/dev/null; then
  echo "Desktop engine still running" >&2
  exit 1
fi
RD_RESTART_STAGE=terminal timeout 180 packaging/linux/launch > "$evidence/terminal.log" 2>&1
checkpoint="$(find "$XDG_DATA_HOME" -name facility_world.json -print -quit)"
test -s "$checkpoint"
sha256sum "$checkpoint" > "$work/checkpoint.sha256"
RD_RESTART_STAGE=fresh timeout 180 packaging/linux/launch > "$evidence/fresh.log" 2>&1
sha256sum --check "$work/checkpoint.sha256"
# All corruption/recovery and legacy checks are confined to the disposable profile.
printf '{' > "$checkpoint"
RD_RESTART_STAGE=recover timeout 180 packaging/linux/launch > "$evidence/recover.log" 2>&1
mv "$checkpoint" "$work/damaged-world.json"
mv "$checkpoint.bak" "$work/previous-world.json"
legacy="$(dirname "$checkpoint")/equipment_checkpoint.json"
cp "$root_dir/tests/fixtures/rd018a-equipment-v2.json" "$legacy"
RD_RESTART_STAGE=legacy timeout 180 packaging/linux/launch > "$evidence/legacy.log" 2>&1
cmp "$legacy" "$root_dir/tests/fixtures/rd018a-equipment-v2.json"
test -s "$checkpoint"
python3 - "$evidence" <<'PY'
import json, sys
from pathlib import Path
root = Path(sys.argv[1])
runs = [json.loads((root / (stage + ".json")).read_text()) for stage in ("create", "desktop", "terminal", "fresh", "recover", "legacy")]
assert all(r["display"] != "headless" and not r["failures"] for r in runs), runs
assert [r["desktop"] for r in runs] == [False, True, False, False, False, False]
assert len({r["pid"] for r in runs}) == len(runs)
initial = runs[0]["snapshot"]
for report in [runs[1], runs[2], runs[4]]:
    current = report["snapshot"]
    for key in ("ids", "bend", "bolt_grade", "save_directory"):
        assert initial[key] == current[key], key
    assert abs(current["load_y"] - initial["load_y"]) < 0.18
    assert abs(current["toolbox_kg"] - initial["toolbox_kg"]) < 0.01
    assert max(abs(a-b) for a,b in zip(initial["shelf"], current["shelf"])) < 0.065
print("Linux graphical world restart passed in both directions; fresh Hall preserved the save.")
PY
