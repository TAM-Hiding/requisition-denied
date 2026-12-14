# RD-030B · Checkpoint and cold Continue

## What could be reproduced

Before changing production code we built a noncanonical two-arm machine on
`cb38a7d`. Two fabricated plate halves shared 32 weld segments. Five bolts
retained the MA-2 cartridges, camera and two socket bodies. The VC-1 and BP-I
were installed in their sockets. A named stalk was primary and occupied slot 10.
The live administrative terminal reported **FACILITY STATE SAVED** for 58
entities including nine generated articles (93 ms). A separate Godot process
selected **Continue saved world**, checked the connections and assignments,
then re-saved through the same terminal (107 ms). All 46 and 18 checks passed.
This used Godot 4.8 stable on headless Linux with programmatic button presses.

The reported loss remains unexplained. This trial reproduced neither serialization
failure nor a false success. We lack the original world, terminal result and profile.
The [previous trial instructions](../rd030a1/README.md) set
`XDG_DATA_HOME=$HOME/.local/share/rd030a1-trial`. Launching once with that
setting and again with the default Linux profile selects different checkpoints.

## Operator check

1. Choose one profile and use the same launcher command for both launches.
   For the previous test profile, use the command in the linked instructions.
2. On the administrative terminal select **Checkpoint**, then **SAVE FACILITY STATE**.
   Wait for **FACILITY STATE SAVED**. Check the timestamp, article and connection
   counts and absolute path. Photograph any denial with its specific reason.
   **PREVIOUS CHECKPOINT PRESERVED** refers to an earlier valid generation.
3. Exit completely and use **Continue saved world**. Verify the named optical
   feed, controller orientation, both latches and the stock mounted on the spar.
   Check that nobody is piloting, then operate the arm and verify the stock follows.
   Stop, save again and check the previous checkpoint timestamp. If the menu
   shows an unexpected generation, check the profile and path before saving.

## What is authoritative

The additive `entities.articulation_version = 1` extension names moving bodies
by cartridge serial and zero-based pivot, e.g. `RD-SCRAP-4-L0`. The OEM recipe
and pivot determine parent, hinge frame, handedness, travel limits and share
of rated mass. Each link has its own physical transform and velocities.
The controller retains quarter-turn orientation. Arm targets and the OEM pose
survive. Pilot ownership, grip, held keys and locomotion commands expire.
Power, contact and capabilities derive from the restored mechanism.

Every expected pivot must occur exactly once. Validation rejects forged links,
mass mismatches, out-of-range goals, gripper attachments, competing link roots,
static anchors on moving islands and rigid loops through bearings. To accommodate
the physics solver, hinge frames allow up to 30 mm separation and 10 degrees
of angular deviation from the permitted axis or travel. Outliers cause a denied
checkpoint with the affected link ID. Attached stock retains the existing bolt
and weld records, material frames and inspection history. Control authority
can span hinges while seat motion checks still use the seat's rigid body.

Legacy worlds contain the full cartridge mass and one scalar pose. Creation
distributes that mass once and initializes the physical chain from the saved
pose. A six-leg radial checkpoint created with the RD-030A regression on
`cb38a7d` passed cold Continue and re-save on RD-030B (24 + 11 checks).
Keep a backup before moving a profile between versions. Earlier executables
cannot reconstruct the new moving-body records.

## Repeat the integrated trial

From an imported checkout with Godot 4.8 stable, run both commands in order.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot48}"
"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b/checkpoint.gd
"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b/checkpoint.gd -- --restore
```

The extended machine includes a flat-bar shield bolted and welded to the
right shoulder spar. The terminal reported 65 entities, ten generated articles,
two fastened islands, six bolts and 33 weld segments. The first pass (55 checks)
deliberately attempted another save with invalid optical slot 11. The terminal
identified the camera, reported denial and left the primary byte-for-byte intact.
The cold pass (43 checks) checked all six link poses within 10 mm and 0.06 rad,
the reconstituted machine, malicious edits and a fresh administrative save.
Every bolt record matched and the first generation's SHA-256 matched the backup.
