# Mouse steering and precision travel

## Controls

New powered walkers use **Locked** when the frame is free, at least two healthy legs point downward, their combined rating covers the machine mass and there are no wheels. Stationary, insufficiently supported and wheeled builds start in **Independent**. The default is evaluated on pilot entry. The catalog order, identity of the builder and save age do not determine the mode.

* Press **Z** to cycle Locked → Independent → Follow → Locked. Explicit choices survive pilot exit and Continue on that VC. **Shift+Z** clears the override and evaluates the current hardware. If you remap steering under Settings → Controls, Shift with the new key also resets it. Missing fields in older checkpoints select the hardware default.
* **Y** changes between body and view-relative movement. In Locked, an onboard mouse turn also redirects an already held view-relative walk. A free orbit, inspection or camera change does not redirect held travel. C and Shift+C retain chase and shoulder orbit. Select the optic with Ctrl+number. M retains diagnostics.
* **Shift+Y** toggles precision walk separately, indicated in the pilot readout. This requests the slower gait used for the original fabrication approach. It leaves the heading frame and head mode unchanged and resets on exit. To reproduce the B.7.3 timed trials with a fresh Hall N, press Shift+Y then Z once before moving. No steering preference is required to select precision walk.
* Follow keeps the 30°/8° glance hysteresis. Independent preserves free pan. Manual steering, diagnostic controls, an active grip, climbing, mating, sighting and inventory take precedence over automatic turning. Releasing the constraint discards any queued turn. A blocked heading remains visible in the HUD until cancelled.

## From mouse to floor

Stock and pilot look share OtisController.look_motion and the configured base sensitivity. Both use screen-relative motion, with relative motion for virtual events lacking that field. This corrects an input discrepancy under viewport stretching. Optical field of view and zoom still come from the installed optic. Stock sighting uses the configured ADS multiplier and construct sighting retains the 0.68 optic zoom gain. The comparison below uses unzoomed input.

The stock controller attempts its yaw in the input callback. A walker receives the request in the next physics update. Locked tracks only new horizontal motion. It reprojects the sight direction during chassis rotation, preserving the selected optic's mounting offset. It combines angular error, filtered mouse rate and measured frame spin into a signed drive request, with a small settling band. The gear, motor and contact limits still decide whether that request can be met. Large flicks expose both the gimbal's 270°/s limit and the finite torque available to the chassis.

## Hall N measurements

The headless [sweep fixture](../../tests/fixtures/rd030b75/locked.gd) orders the normal build, takes control, sends a 90° right drag in equal samples through the viewport, then measures the first tick to reach 89° and the heading at tick 180. The target duration is the number of input ticks for an unobstructed Otis. Godot 4.8 stable, Jolt, 60 Hz. Fresh process per row.

| Drag ticks | First yaw request | Camera ticks | Chassis ticks | Peak yaw | Final yaw |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1 | 15 | 46 | 89.70° | 89.70° |
| 30 | 1 | 30 | 33 | 97.11° | 89.95° |
| 45 | 1 | 45 | 47 | 91.64° | 90.37° |
| 60 | 1 | 60 | 62 | 90.26° | 89.68° |

The standard 45-tick sweep took two extra chassis ticks (+4.4%). Fast continuous drags can overshoot and the single-event flick misses the timing target substantially. These tests measure the camera and physical frame, leaving native feel and visible foot sliding for operator review. The separate [drive fixture](../../tests/fixtures/rd030b75/drive.gd) compares stock Otis and the constructed frame after traversal.

Run in an imported checkout with a verified Godot 4.8 binary. Use separate temporary user directories for each replay.

```bash
for ticks in 1 30 45 60
do
  XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/locked.gd -- "$ticks"
done
```
