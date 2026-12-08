# RD-024 independent physical review

The predecessor was RD-023A at `6733114e98c20caaf46c4dcde23500c7111e2f7f`. Tests ran in the Engineering Test Hall in Godot 4.7.2, using Jolt and 60 Hz physics. The operator trials acquire a real surface through the normal G input and release it with G or Esc. The fixture supplies the initial layout, hold duration, movement input and camera. A human playtest is still needed to judge comfort, discoverability and the feel of unusual constructions.

## Baseline and comparison

The same 2 N·s impulse was applied 1.2 m off center in both builds. Angular predictions use the solver's inverse inertia tensor before contact. The small difference between the predicted and next-tick measured values includes ordinary solver damping.

| Fixture | RD-023A | RD-024 |
| --- | --- | --- |
| Loose 15 kg beam, airborne | 0.1298 m/s translation; 0.2125 rad/s rotation (predicted 0.2129) | Same |
| Loose 400 kg beam, airborne | 0.00487 m/s; 0.00797 rad/s (predicted 0.00798) | Same |
| 160 kg crossmember, single strap | 0.01986 rad/s (predicted 0.01989); 1,611 N at the strap | Same |
| 160 kg crossmember, two straps | 0.01986 rad/s; 998 N per angled strap | Same |
| 120 N forward load for 55 ticks on cart | Parked travel 1.23 mm; Neutral 246.37 mm | Same |
| Walking against a cart | Parked travel 3.49 mm; Neutral 682.53 mm | Same |
| Moving support departure | Support was moving at 1.107 m/s. Otis left at 1.078 m/s horizontally and reached 0.000 m/s five ticks later with no horizontal input. | Otis retained 1.078 m/s after five ticks. |
| 259.18 kg cart touched underneath by precision-held stock | Maximum 0.0191 m/s, 0.0357 rad/s, 7.22 N·s, 0.487 mm rise | Maximum 0.0447 m/s, 0.0891 rad/s, 8.07 N·s, 0.463 mm rise. Both runs passed the existing bounds. |
| Released 91.14 kg suspended assembly | Fell at up to 3.128 m/s | 3.128 m/s |

The moving-platform branch inherited launch velocity correctly. Generic airborne locomotion then drove horizontal velocity toward zero each physics tick. The revised coast after leaving a moving support addresses that measured loss. The calibrated angular tests agreed with finite inertia for both masses and suspensions. There was no evidence from these cases to justify globally raising angular damping.

The baseline occupied-hoist fixture measured a W12 rising 0.900 m with Otis rising 0.900 m. The W12 and plate rose 0.902 m with Otis rising 0.902 m. Maximum centered rider speed was 0.850 m/s. The parked vehicle lifted 1.490 m and lost all grounded traction. The pre-existing parked vehicle, occupied hoist and wedged-workpiece regressions passed on both revisions (102, 33 and 28 checks respectively).

## Physical trials

| Interaction | Measured candidate behavior |
| --- | --- |
| Push and pull | A grounded 28 kg workpiece moved 0.112 m forward and 0.639 m back in separate one-second efforts. Peak grip force was 292 N. The same forward input on a matched 400 kg workpiece moved the load 0.13 mm and Otis 48 mm, with 547 N peak. |
| Steady a suspended load | A 160 kg beam received a 46 N·m·s yaw impulse. At tick 40 it rotated at 0.3573 rad/s unheld and 0.00350 rad/s in an off-center, planted grip. The held run peaked at 385 N. |
| Hang and traverse | After removing the footing, Otis stayed on the fixed rail with feet 0.891 m above the floor. Shift+D moved the anchor 0.483 m. Grab force peaked at 963 N. On an upright, hands rose 0.894 m and feet rose 0.808 m. |
| Release a moving assembly | A 202.86 kg ordinarily bolted reference cart, suspended from two eyes, carried Otis 1.192 m above the floor. Otis was moving at 0.421 m/s at release and the load at 0.208 m/s. Release changed Otis's velocity by 0.000 m/s. The lateral component was still 0.151 m/s eight ticks later. Both strap tensions exceeded 1.06 kN. |
| Cancel when obstructed | A gate allowed 0.213 m of hand travel and stopped further movement. The anchor stayed put for another 0.5 s of input. Esc immediately returned control. |
| Fixed handhold in zero gravity | Otis traveled 0.139 m toward the hold. Turning gravity on loaded the arms. Esc released Otis and ordinary floor contact followed. |
| Floating 35 kg stock | The stock traveled 0.081 m and Otis traveled 0.046 m during a half-second effort. After restoring gravity, the stock fell 0.264 m and Otis fell 0.282 m in 14 ticks. |

During earlier trials the fixed grip shed body weight after 36 ticks and failed to survive the gravity transition after 30 ticks. Relaxing lateral compliance in the airborne grip and changing how overload accumulates fixed both reproductions. Final steady-state palm-marker error was below 0.3 mm on the rail, upright and suspended beam, and 17.5 mm after pulling moving ground stock. These are sampled marker distances, not a maximum anatomical reach guarantee over every frame.

The runtime review covered world-space force application, inertia and point velocity, the character's supported and airborne paths, collision-shape ownership, assembly invalidation, surface/reach checks, independent cancel input, equipment/seat transitions, first-person arm visibility and load-time transient cleanup. A separate review finding identified unbounded directional acceleration while coasting in zero gravity. The revised locomotion branch suppresses unsupported zero-gravity steering both before and after a release.

## Graphical evidence

These short H.264 clips were captured from the actual OpenGL compatibility renderer. The workpiece clip switches to first-person and shows both visible palms in contact. The fixtures create stock, a temporary obstruction and starting poses, then use the gameplay interaction and physics. They are repeatable demonstrations, not recordings of a human operating the controls.

- [Grounded push, pull and first-person grip](media/work.mp4)
- [Stabilizing and releasing a single-strap beam](media/beam.mp4)
- [Losing footing, hanging, traversing and releasing](media/rail.mp4)
- [Two-eye bolted cart lifting Otis and moving release](media/carrier.mp4)
- [Fixed and floating grips during gravity restoration](media/zero.mp4)
- [Blocked hand travel and immediate Esc cancellation](media/obstruction.mp4)

## Frame and physics cost

Three sequential 120-frame samples used the same visible Test Hall scene, 40 warm-up frames per process, compatibility renderer, Mesa llvmpipe CPU renderer (LLVM 19), 1280 × 720 viewport and disabled VSync. Frame time is wall time between rendered frames. Physics time is Godot's reported physics-process monitor and is not a profiler attribution to grip code. Held samples include rendering Otis's first-person arms.

| Build / state | Frame median | Frame p95 | Physics median | Physics p95 |
| --- | ---: | ---: | ---: | ---: |
| RD-023A, free hands | 37.68 ms | 75.56 ms | 6.32 ms | 10.97 ms |
| RD-024, free hands | 36.58 ms | 45.02 ms | 2.44 ms | 7.99 ms |
| RD-024, grounded active grip | 41.18 ms | 49.12 ms | 2.73 ms | 5.19 ms |

In this sample, holding versus free hands on the candidate added 4.60 ms to median frame time and 0.29 ms to median physics time. Scheduling noise on the shared software renderer limits comparisons across runs. A hardware GPU and a long session with a player's own save would be needed to establish a frame-rate budget.

## Reproduction

From the imported project, run the first two commands headless. Run the third in a graphical session, then repeat with `-- --hold` for the active comparison. Each trial uses a disposable user-data directory.

```sh
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/momentum_audit.gd
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/operator_grip.gd
godot --rendering-method gl_compatibility --disable-vsync --fixed-fps 60 --path . --script tests/fixtures/rd024/frame_cost.gd
```

The momentum audit produced eight passing checks on each revision. The candidate operator trial produced 24 passing checks. To record a case, run the operator fixture on a graphical display with `--fixed-fps 20 --write-movie /tmp/grip.avi` and add `-- --film=work` (or `beam`, `rail`, `carrier`, `zero`, `obstruction`). The baseline project can use the candidate's momentum and frame-cost scripts by absolute path.
