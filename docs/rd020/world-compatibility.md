# Continuing a saved RD-019 workshop

[The retained v1 world](../../tests/fixtures/rd019-world-v1.json) is the byte-for-byte output of the RD-019 maintenance terminal at commit `2500a8de40acc83725310f086f6cc23c31858b81`. Its SHA-256 is `f9aa6ea445748f9e9928d2471ec0cf3b39c83ea349874568454c44942e22c92c`. The historical gameplay fixture equipped a marked wrench, loaded a toolbox with a rotated shim, placed a pouch on a locker shelf, opened one locker door, damaged a generator cover and cover stud, bolted and suspended two pieces of construction stock, and commanded Aurora to wait. The world holds 49 authored and seven generated entities.

From the project root, run the following with the project’s Godot version installed. The test uses an isolated temporary player profile.

```sh
godot --headless --editor --import
python3 tests/validate_rd019_world_compatibility.py
```

For real menu clicks and gameplay screenshots, run under a graphical display.

```sh
python3 tests/validate_rd019_world_compatibility.py --graphics --evidence /tmp/rd020-world-review
```

The first process uses Continue, inspects the restored workshop, adds the right-thigh socket on key 9, and saves from the terminal. The second process uses Continue again and checks the added binding and the original workshop state. The checker compares the full set of entity IDs, ownership, tools, ammunition, storage, machinery, layout, doors, Aurora’s command, bolt endpoints, and strap. It permits up to 6.5 cm of settling for loose stock and 18 cm for the suspended assembly. The original save must survive byte-for-byte as the backup.

Godot 4.7.2 passed 28 gameplay checks on the first graphical launch and 23 on the second. Both processes exited cleanly. The headless run passed 23 and 19 checks respectively. Both runs passed the cross-save comparison and verified the backup.

## Recreating a representative source world

The following uses the historical project’s own gameplay fixture and save implementation. The [startup driver](../../tests/fixtures/rd019_restart_driver.gd) opens its main menu and starts that fixture. Physics timing and capture metadata can differ between runs.

```sh
current_project=$(pwd)
trial=$(mktemp -d)
git worktree add --detach "$trial/reference" 2500a8de40acc83725310f086f6cc23c31858b81
godot --headless --path "$trial/reference" --editor --import
mkdir -p "$trial/evidence"
XDG_DATA_HOME="$trial/data" RD_RESTART_EVIDENCE="$trial/evidence" RD_RESTART_STAGE=create \
  godot --headless --fixed-fps 60 --path "$trial/reference" \
  --script "$current_project/tests/fixtures/rd019_restart_driver.gd"
ls "$trial/data/godot/app_userdata/Requisition Denied/facility_world.json"
```
