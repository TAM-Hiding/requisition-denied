#!/usr/bin/env bash
# Multiple independent Godot processes contend for one private checkpoint.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT_BIN:-godot}"
directory="$(mktemp -d)"
trap 'rm -rf -- "$directory"' EXIT
export XDG_DATA_HOME="$directory/data" XDG_STATE_HOME="$directory/state"
worker=tests/fixtures/world_save_worker.gd
run() {
  timeout --foreground 40 "$engine" --headless --fixed-fps 60 --path . --script "$worker" -- "$directory" "$1" > "$directory/worker-$1.log" 2>&1
}
touch "$directory/go"
run 0
primary="$directory/facility_world.json"
test -s "$primary"
rm "$directory/go"
pids=()
for id in 1 2 3 4; do run "$id" & pids+=("$!"); done
for ((i=0; i<400; i++)); do
  if [[ -f "$directory/ready-1" && -f "$directory/ready-2" && -f "$directory/ready-3" && -f "$directory/ready-4" ]]; then break; fi
  sleep 0.05
done
for id in 1 2 3 4; do test -f "$directory/ready-$id"; done
touch "$directory/go"
for child in "${pids[@]}"; do wait "$child"; done
test -s "$primary.bak"
sha256sum "$primary" "$primary.bak" > "$directory/before.sha256"
# Held kernel lock must deny publication without touching either generation.
export RD_TEST_LOCK_DIR="$directory" RD_TEST_ENGINE="$engine"
flock -x "$primary.lock" sh -c 'timeout --foreground 40 "$RD_TEST_ENGINE" --headless --fixed-fps 60 --path . --script tests/fixtures/world_save_worker.gd -- "$RD_TEST_LOCK_DIR" 5' > "$directory/worker-5.log" 2>&1
sha256sum --check "$directory/before.sha256"
# Suspend a separate writer precisely after it validates its temporary file and
# before the real publication utility runs. Terminate that engine, inspect both
# existing generations, then use the production utility again in a new engine.
mkdir "$directory/pause-bin"
mkfifo "$directory/resume"
cat > "$directory/pause-bin/flock" <<'PAUSE'
#!/bin/sh
echo "$$" > "$RD_TEST_LOCK_DIR/publisher-pid"
read -r ignored < "$RD_TEST_LOCK_DIR/resume"
PAUSE
chmod +x "$directory/pause-bin/flock"
PATH="$directory/pause-bin:$PATH" "$engine" --headless --fixed-fps 60 --path . --script "$worker" -- "$directory" 6 > "$directory/worker-6.log" 2>&1 &
interrupted=$!
for ((i=0; i<300; i++)); do
  if [[ -s "$directory/publisher-pid" ]]; then break; fi
  sleep 0.05
done
test -s "$directory/publisher-pid"
kill -TERM "$interrupted" "$(cat "$directory/publisher-pid")"
wait "$interrupted" 2>/dev/null || true
sha256sum --check "$directory/before.sha256"
run 7
python3 - "$directory" <<'PY'
import json, sys
from pathlib import Path
directory = Path(sys.argv[1])
outcomes = [json.loads((directory / f"result-{i}.json").read_text()) for i in range(6)]
assert outcomes[0]["ok"] and not outcomes[-1]["ok"], outcomes
assert all(item["ok"] or "another save" in item["error"].lower() for item in outcomes), outcomes
won = sum(item["ok"] for item in outcomes[1:5])
assert won >= 1
assert json.loads((directory / "result-7.json").read_text())["ok"]
print(f"Concurrent publication: {won} successful writers, {4-won} explicitly denied; lock contention and a terminated staged writer preserved both generations. Subsequent save succeeded.")
PY
