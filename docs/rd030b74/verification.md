# Replays and limits

## Fabrication with a free gimbal

The operator can turn the head independently for work. In the candidate both routed-input tests start in Follow and use Z twice to choose Independent. The parent has only independent look. The test dispatcher stages Otis near the VC, selects Pilot with the headless menu adapter, sends normal keys and mouse movement, and never jogs a joint. The alternate assembles loose catalog parts via the fastening system before piloting. It does not simulate the operator positioning each part.

The two short jobs installed and recovered standard #134. The delivered right-tool run passed 18 checks and the alternate left-tool run passed 32. They include the two mode checks. The short approach is about 0.94 m. See the [original steps and panel marks](../rd030b73/bay.md).

The matched long replay uses the test-only patch in [PR #52](https://github.com/TAM-Hiding/requisition-denied/pull/52) on the parent and the optional tick argument in `tests/fixtures/rd030b73/bay.gd` on this branch. Walk about 4.82 m across the hall, turn right, approach another 5.9 m, equip and stow, change hand, press Y and use W+A briefly before finishing with W. Godot 4.8, Jolt, 60 Hz and the same 133.65 kg build throughout. Each correction duration is one deterministic trial per revision.

| W+A ticks | Parent | Candidate | Candidate net displacement | J gap | Reverse |
|---:|---|---|---:|---:|---:|
| 5 | Missed grip | Missed grip | — | — | — |
| 8 | Missed grip | No bolt | — | — | — |
| 11 | No bolt | No bolt | — | — | — |
| 16 | No bolt | No bolt | — | — | — |
| 20 | Passed | Passed | 7.701 m | 13.7 mm | 284 mm |
| 23 | Passed | Passed | 7.713 m | 8.4 mm | 272 mm |
| 25 | Passed | Passed | 7.725 m | 14.3 mm | 261 mm |

All three successful routes retained the support grip until the shot. A blocked second trigger left 19 rounds. Both endpoints, the same fastener after release and reverse, then removal and return of the original round were checked. The angle can rest on the shelf even after removal. The long approach remains sensitive to the lateral correction. The 23-tick positive regression is in CI. To repeat another duration in an imported checkout, substitute its tick count below. The four failed timing probes deliberately return a failing exit code.

```bash
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/bay.gd -- 23
```

## Powered sockets

A hotkey first checks the current mount and the loaded motor budget. The dry run solves both the handle and a 65 mm withdrawal along dock +Y without enabling a bearing. A reachable path uses real servo targets and stops if the arm, power, slot, sightline to the grip or tool changes. The jaw approaches the handle center, 34 mm above the calibrated seated heel. The tool seats in the powered lock at transfer. A contact tolerance of 12 mm and 0.11 rad allows a small seating discontinuity. The solver has 2.5 s to finish. Tab cancels and the current owner retains the tool. Already supported remote or misoriented sockets, inventory drag operations and M diagnostics retain the original atomic feed with loaded power and destination clearance checks. This fallback has no arm extraction animation. The physical gun still checks its own muzzle.

The old carrier checkpoint completed its first draw in 40 physics ticks, stow in 10 and redraw in 35. The original checkpoint used immediate socket transfer. All three new reaches observed one ownership change and exclusive custody throughout. Insufficient standby power rejected the first request. The restored magazine, removal mode and grade survived. The one-arm test built a 119 kg machine, jogged the installed arm and walked 449 mm horizontally in 1.5 s. Removing supply cleared the pilot and all outstanding arm claims.

## Three-machine headless profile

The profile and rendered samples predate the [slab depth correction](floor.md). The timing table and floor matrix include the initial 0.80 m correction. Both short jobs and the complete 23-tick route also passed at 0.90 m.

Run `tests/fixtures/rd030b74/profile.gd` by absolute path against both imported checkouts with the same executable, separate temporary XDG_DATA_HOME and `--headless --fixed-fps` set to 30, 60 or 120. Three catalog builds (10, 4, 15) share the hall. One machine drives and brakes twice while the others are parked. The observer is off. After warmup the fixture measures 240 physics intervals at 60 Hz. No other pilot or independent remote actor is simulated.

| Process rate | Revision | Wall ms/frame | Physics callbacks ms/tick | Process callbacks ms/frame | Wall interval p95 ms/tick |
|---:|---|---:|---:|---:|---:|
| 30 | Parent | 17.64 | 2.91 | 0.38 | 9.76 |
| 30 | Candidate | 16.86 | 3.08 | 0.43 | 10.83 |
| 60 | Parent | 9.07 | 2.98 | 0.55 | 11.78 |
| 60 | Candidate | 10.37 | 3.90 | 0.44 | 14.83 |
| 120 | Parent | 4.15 | 2.57 | 0.30 | 11.43 |
| 120 | Candidate | 5.12 | 3.03 | 0.32 | 12.00 |

The callback windows start at SceneTree signals and end at a late-priority node. They exclude work outside the scene callbacks, including solver work. Wall intervals include scheduling delays. Headless fixed rate specifies simulated deltas. It does not establish a GPU frame rate. Physics callback cost increased in this paired run. The shared worker also showed substantial timing variance, including a 33 ms candidate tick p95 during concurrent rendering. Repeat in isolation on target hardware before inferring a stable regression.
