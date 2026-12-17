# Independent Hall measurements

**The reported persistent rocking did not reproduce on the B.6 test machines.** All three were already quiet five seconds after the bump series. The operator's own geometry, surface, attachment order and native feel remain acceptance items. The clearest measurable difference appeared after walking and reversing the plated machine. Both builds settled, with less residual motion in B.7.

## Measured results

[Window records](balance.csv) compare B.6 at `3ed6a2eac60275fbc63a40fcde2abf50a6a494fe` with the B.7 candidate, each launched in a fresh process. Arrows run from B.6 to B.7.

| Fixture | Mass kg | RMS rad/s, 5–10 s after bumps | Peak pitch / roll in that window, B.7 degrees | Last threshold crossing after release, s |
|---|---:|---:|---:|---:|
| 10 LS-2 | 136.22 | .000015 → .000034 | .153 / .303 | .567 → .733 |
| 11 LD-3 | 289.73 | .000034 → .000006 | .060 / .103 | .650 → .717 |
| 16 plated LD-3 | 357.75 | .000004 → .000044 | .063 / .080 | .700 → .383 |

All six 5–10 s windows stayed below 1° and .03 rad/s RMS. Differences near the noise floor do not establish an improvement. For the plated rig after releasing reverse, RMS fell from .014359 → .001347 at 2–5 s, .007801 → .000194 at 5–10 s and .005717 → .000052 at 10–15 s. In the last window B.7 had a larger steady pitch offset (.210° vs .079°). Net horizontal displacement in the last window was under .1 mm.

| Fixture | Forward m/s | Reverse m/s | Stroke mm | Clearance mm | Left stance, % | Contact slip m/s |
|---|---:|---:|---:|---:|---:|---:|
| 10 | .760 → .775 | −.587 → −.400 | 527 → 514 | 102 → 104 | 72 → 66 | .271 → .276 |
| 11 | .611 → .657 | −.566 → −.439 | 444 → 426 | 191 → 194 | 69 → 63 | .266 → .251 |
| 16 | .616 → .665 | −.566 → −.435 | 446 → 428 | 196 → 197 | 69 → 63 | .279 → .253 |

Reverse includes deceleration from forward drive. All three had slower average reversal, shorter forward stroke and less left-foot stance time. LS-2 had slightly more contact slip and its walking pitch peak increased from 1.56° to 2.19°. LD-3 contact slip and peak pitch both decreased. See [gait notes](gait.md) for the separate marker-based metric.

## Setup and timing

In the Engineering Test Hall clear the delivery pad, order **J · Loaded LD-3**, and pilot the crown VC-1 with its OC-3 stalk. This representative build uses ten stocked articles, nine physical fasteners and 15 rigid islands. On the RF-III the LD-3 hips are 360 mm apart and 170 mm aft, matching the stock LD-3, wider than the 230 mm LS-2 stance. The MA-2 shoulders are 720 mm apart and 653.6 mm above the hip plane. The 74 kg BP-III rear mount sits 40 mm right of center, 473 mm up and 248 mm aft. Each sole carries a 280 × 430 × 18 mm plate. The hands start empty.

1. Let the build settle for 2 s. Pilot and stand 1 s. Hold L for .5 s then release. The wrist moved about 144 mm relative to the VC on both armed rigs. Stock 11 waits instead.
2. Nudge the machine sideways and fore/aft, then leave it alone for 15 s. For exact input the fixture applies central impulses in world X/Z per kg of assembled mass of (.04, 0), (0, −.08), (−.10, .04), (0, .11) N·s/kg, .4 s apart. The last push .4 s later is (0, −.18) plus a +X torque impulse of .035 N·m·s/kg. Early, middle and late cover consecutive 5 s windows. These are ordinary disturbances.
3. Hold W 4 s (1 s acceleration, 3 s measured walk), switch directly to S for 2.5 s, release and observe 2 s braking and 3 s rest. On J wait another 10 s. Check the soles, pitch, arm motion and view while stopped.
4. Leave pilot mode. The automated test empties the pack, pushes +X by .07 N·s/kg and observes 1.5 s with balance disabled. A native operator can use a depleted pack.

## Reading the traces

- Attitude uses the mounted VC up vector. Pitch and roll are peak absolute angles in world YZ and YX planes. RMS uses the frame's horizontal angular velocity magnitude. `last_above_s` is the last sample within each window above .03 rad/s or 1° on either axis, zero if none. Release times in the table refer to the brake window.
- COM uses all solver island centers weighted by mass. COM and contact positions are world-axis meters from the initial frame origin. Displacement is VC movement within each window. Signed speed projects this displacement onto the initial heading per second.
- External foot contacts require normal Y ≥ .75. The final 30-tick sampling interval contributes the first qualifying point per contacting foot at its start. Unsupported ticks count loss of both feet. Stance and slip use the left foot, with mean horizontal speed relative to the contacting surface at its first qualifying point over supported ticks. Stroke is left sole fore-aft range relative to the VC. Clearance estimates maximum height of the lowest oriented sole corner over the Hall floor.
- Servo error is the peak left-leg rig error. Demand and applied values are separate peak norms of the chassis assistance moment including yaw before and after limits. These measure controller output, not joint reaction forces. Draw derives from the change in pack Wh. The off window reports zero active assistance and checks the balance state.
- Loaded B.6 walking demanded 3509 N·m peak and applied 1842 N·m. B.7 demanded and applied 1026 N·m. During plated post-reversal rest, an intermediate unfiltered controller produced .066181 rad/s RMS despite a quiet bump test. Standing derivative filtering reduced this. Hinge reactions and changes of contact can alternate faster than the chassis moves, especially with the extra 17 kg at each distal link. The experiment does not isolate reflected inertia from contact switching. Both final builds maintained at least one qualifying contact throughout the measured forward walks. See [gait notes](gait.md) for support geometry and phase behavior.

## Replay

Set GODOT_BIN to the absolute Godot 4.8 stable executable. From the candidate root run the following in a fresh shell. The separate baseline worktree receives only the stocked build recipe and [telemetry patch](baseline-observers.patch). The same test script runs against both projects.

```sh
candidate="$PWD"
scratch="$(mktemp -d)"
git worktree add --detach "$scratch/base" 3ed6a2eac60275fbc63a40fcde2abf50a6a494fe
git -C "$scratch/base" apply --unidiff-zero "$candidate/docs/rd030b7/baseline-observers.patch"
cp scripts/robotics/loaded_biped.gd "$scratch/base/scripts/robotics/"
cp tests/fixtures/rd030b7/trace.gd "$scratch/trace.gd"
for project in "$scratch/base" "$candidate"; do
  export XDG_DATA_HOME="$(mktemp -d)"
  "$GODOT_BIN" --headless --path "$project" --import
  for id in 10 11 16; do
    TRIAL=0 "$GODOT_BIN" --headless --path "$project" --fixed-fps 60 -s "$scratch/trace.gd" -- "$id"
  done
done
```

Omit the trailing variant to run all three together (24 checks passed). Small contact differences can occur with sequential builds. Set TRACE_DETAIL=1 for per-tick post-brake attitude, angular velocity, torque and support count. Candidate 16 passed 9/9 at TRIAL and fixed FPS pairs 0/60, 77/30 and 211/120, each ending at .000052 rad/s RMS. TRIAL changes the chassis seed. Render cadence varies while physics remains at 60 Hz. Some isolated runs on both revisions printed ObjectDB instance warnings at shutdown.
