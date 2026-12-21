# B.7.5 · Wayfarer Sprint

**The 72-tick comparison passed all six numerical checks.** The frame picks up speed more slowly than Otis and the soles slide visibly in the contact data. The longer release and slab crossing expose additional limits. Native evaluation of footwork and control feel remains open.

## Build and reproduce

The [Sprint bill](../../scripts/scrap/walking_bay.gd) keeps the Hall N RF-II trunk, paired Wayfarer arms, VC and survey head. Bolt the opposed LW-2H drives to the inverted hip lands at X ±115 mm, Z +25 mm. Fit a BP-II S on the rear tray. Each 24 kg cartridge has 180 kg rated support, 3,000 W input, 720 N·m stall torque and 24 rad/s unloaded travel. The pack supplies 7,000 W and stores 720 Wh. This eight-part build weighs 133 kg. The [ordinary LW-2 results and original baseline](drive.md) still apply to the service build.

Run in the imported project with Godot 4.8, Jolt, 60 Hz. Add DRIVE_TRACE=1 for per-tick frame, sole, contact, torque and servo traces.

```bash
XDG_DATA_HOME="$(mktemp -d)" PARITY_STRICT=1 godot --headless --fixed-fps 60 \
  --script tests/fixtures/rd030b75/sprint.gd -- stock paired sustained
```

The [Sprint fixture](../../tests/fixtures/rd030b75/sprint.gd) inherits the [stock and service comparison](../../tests/fixtures/rd030b75/drive.gd). After settling, hold W for 72 ticks, release for 96, sweep right 2° per tick for 45 ticks, settle for 135, then repeat the hold and release with D. Speed uses the last 24 samples. Stop records the peak forward excursion on release. Acceleration uses speed at tick 15 divided by 0.25 s. Stride is distance per two-step cycle. Slip counts first-sole center displacement per second of reported contact, including rocking. Otis uses a capsule with no sole manifold.

| Trial | Speed m/s | Accel m/s² | Peak stop m | Settled m | Stride m | Slip m/s |
|---|---:|---:|---:|---:|---:|---:|
| Otis W | 4.000 | 16.00 | .412 | .412 | 1.836 | — |
| Sprint W | 3.644 | 5.40 | .428 | .380 | 1.156 | 2.626 |
| Otis D | 4.000 | 16.00 | .412 | .412 | 1.377 | — |
| Sprint D | 3.635 | 6.55 | .449 | .423 | 1.107 | 2.744 |
| Sprint W, 181 ticks | 3.616 | 5.40 | .489 | .402 | 1.409 | 3.183 |

With default Locked steering, both registered the mouse command on tick 1 and the camera reached 89° on tick 45. Otis reached that angle on tick 45 and Sprint on tick 48. Sprint settled at 90.44°, with a 42 mm pivot radius versus zero for Otis. The strict run passed 21 checks. Only the 72-tick W and D speeds and stopping distances, camera timing and chassis timing enter the 10% comparison.

## What limits the run

The gait requests 92% of the shared speed curve for matched high-range hardware with at least 85% drive allocation. Shift+Y selects the low-speed gear. The loaded stride starts at 2.3 Hz and can advance with ground travel. The knee folds as the other foot accepts weight. Tangential drive acts at live sole contacts and reacts on movable supports. The summed planted hip ratings cap the restoring couple and limit traction through the leg lever. The tread grip changes on release, with softer braking during the initial weight transfer. The existing stance-work cap and motor command caps operate separately. Their readings cannot establish total measured mechanical or electrical efficiency.

High load often keeps both shoes in contact through the commanded swing. The measured slip is substantial. There is little margin on lateral braking. Keep these constraints visible in native review.

The 181-tick hold faces +Z into the clear aisle, travels 9.719 m and stays upright. Its .489 m peak stop exceeds the short-run tolerance. In a separate diagnostic using the original −Z delivery heading for this longer hold, the frame reached the slab seam near 9.7 m and fell during release, with 1.750 m overrun and final upright component .449. The driver can still lose support. A supplementary mirrored S and A run stayed upright at 3.648 and 3.641 m/s, with .476 and .467 m stops. Both stops also exceed the short-run tolerance.
