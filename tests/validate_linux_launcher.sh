#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
test_root="$(mktemp -d)"
trap 'rm -rf -- "$test_root"' EXIT
# Exercise an isolated installation so fake imports cannot stamp the real checkout.
source_root="$root"
root="$test_root/project with spaces"
mkdir -p "$root/packaging"
cp -r -- "$source_root/packaging/linux" "$root/packaging/linux"
cp -- "$source_root/icon.svg" "$source_root/project.godot" "$root/"
export XDG_DATA_HOME="$test_root/data home"
export XDG_STATE_HOME="$test_root/state"
export RD_LAUNCH_LOG="$test_root/engine.log"
mkdir -p -- "$test_root/snap bin" "$test_root/other directory"
cat > "$test_root/snap-dispatch" <<'ENGINE'
#!/usr/bin/env bash
set -euo pipefail
name="${0##*/}"
printf '%s %s\n' "$name" "$*" >> "$RD_LAUNCH_LOG"
if [[ "$1" == --version ]]; then
  case "$name" in
    godot) echo '3.1.stable.snap';;
    godot-compatible) echo '4.7.2.stable.official.ed1daf0bf';;
    *) echo 'snap dispatch name missing' >&2; exit 1;;
  esac
elif [[ "$*" == *" --import" ]]; then
  if [[ -f reject-import ]]; then
    echo 'ERROR: deliberate import failure'
    exit 0
  fi
  mkdir -p .godot/imported
  touch .godot/global_script_class_cache.cfg .godot/imported/icon.svg-test.ctex
  echo imported > .godot/uid_cache.bin
fi
ENGINE
chmod +x -- "$test_root/snap-dispatch"
ln -s ../snap-dispatch "$test_root/snap bin/godot"
ln -s ../snap-dispatch "$test_root/snap bin/godot-compatible"
cd -- "$test_root/other directory"
export PATH="$test_root/snap bin:$PATH"
unset GODOT_BIN
if "$root/packaging/linux/install" > "$test_root/incompatible" 2>&1; then
  exit 1
fi
grep -q 'requires Godot 4.7.2' "$test_root/incompatible"
grep -q '3.1.stable.snap' "$test_root/incompatible"
test "$(cat "$RD_LAUNCH_LOG")" = 'godot --version'
export GODOT_BIN="$test_root/snap bin/godot-compatible"
"$root/packaging/linux/install"
unset GODOT_BIN
"$XDG_DATA_HOME/requisition-denied/launch" --headless --quit-after 1
grep -q '^godot-compatible --headless --editor .* --import$' "$RD_LAUNCH_LOG"
grep -q '^godot-compatible --path .* --headless --quit-after 1$' "$RD_LAUNCH_LOG"
installed="$XDG_DATA_HOME/requisition-denied/launch"
"$installed" --headless --quit-after 1
test "$(grep -c -- ' --import$' "$RD_LAUNCH_LOG")" -eq 1
touch "$root/new-resource.gd" "$root/reject-import"
if "$installed" --headless --quit-after 1 > "$test_root/failure" 2>&1; then exit 1; fi
grep -q 'Project import failed' "$test_root/failure"
rm -- "$root/reject-import"
"$installed" --headless --quit-after 1
test "$(grep -c -- ' --import$' "$RD_LAUNCH_LOG")" -eq 3
rm -- "$root/.godot/uid_cache.bin"
"$installed" --headless --quit-after 1
test "$(grep -c -- ' --import$' "$RD_LAUNCH_LOG")" -eq 4
"$root/packaging/linux/install" --remove
test ! -e "$XDG_DATA_HOME/applications/org.tamhiding.RequisitionDenied.desktop"
printf '%s\n' 'RD-016A launcher: compatible and incompatible dispatch checks passed'
