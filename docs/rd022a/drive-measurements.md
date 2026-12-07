# Reference vehicle road test

A seated Stage I cart reached **2.15 m/s**, up from **1.05 m/s** with the accepted RD-022 drive. The same cart without its rider increased from **1.32 to 2.55 m/s**. The revised translation setpoint is 3.8 m/s. The standard four-wheel cart still runs into its pack's discharge limit at full request.

## Matched measurements

Godot 4.7.2, Jolt, 60 Hz. Both revisions assembled the stock reference from ordinary articles and twelve Uni-Bolts. A level 180 m square static slab alongside the facility provided a clear course with standard surface friction. Each run started at rest, with chassis seed 22. The bare cart weighed 202.86 kg and the occupied cart weighed 288.47 kg. Speeds below are measured world-horizontal velocities averaged over the last second of each trial. Acceleration is the gain in horizontal speed over the first second.

| Trial | Accepted speed | Revised speed | Accepted acceleration | Revised acceleration |
|---|---:|---:|---:|---:|
| Bare, forward, 11 s | 1.32 m/s | 2.55 m/s | 0.58 m/s² | 1.07 m/s² |
| Occupied, forward, 15 s | 1.05 m/s | 2.15 m/s | 0.44 m/s² | 0.81 m/s² |
| Occupied, reverse, 11 s | 1.05 m/s | 2.12 m/s | 0.44 m/s² | 0.81 m/s² |
| Occupied, strafe, 11 s | 1.06 m/s | 2.12 m/s | 0.45 m/s² | 0.81 m/s² |
| Occupied, translation plus yaw, 3 s | 0.80 m/s | 1.29 m/s | 0.52 m/s² | 0.68 m/s² |
| Stage II wheels, single Stage I pack, 9 s | 0.99 m/s | 2.10 m/s | 0.42 m/s² | 0.98 m/s² |
| Stage II wheels, Stage I + II packs, 9 s | 1.78 m/s | 3.65 m/s | 1.60 m/s² | 1.90 m/s² |

## Power and contact

The previous seated cart drew its full 240 W for all 900 ticks. A [target-only control](review/drive-target-only.json) changed the accepted controller’s setpoint to 3.8 m/s and repeated the same seeded run. It still reached only 1.053 m/s and remained power-limited for all 900 ticks. Its quarter-to-full transition also failed the candidate’s speed-gain regression. The revised Stage I pack supplies 400 W with the same 180 Wh capacity. Stage II and III retain their 1,200 and 4,500 W ratings and 720 and 2,400 Wh capacities. With Stage II wheels, adding a Stage II pack increased the revised peak input from 400 to 1,600 W. The combined packs delivered 3.44 Wh over nine seconds. The revised Stage I cart consumed 1.667 Wh at sustained demand over 15 seconds, matching its integrated meter.

On a rolling chassis, the manager caps the authored linear damping at 0.08 instead of 0.18. The tires still provide rolling resistance and the ground material limits each patch. Per-wheel force and power ratings retain their stage limits. Actual wheel work, 80% conversion efficiency, winding losses and auxiliary load all draw on connected cells. The controller solves the supply limit using work proportional to torque and winding heat proportional to torque squared. Opposing torque dissipates kinetic energy and generates winding heat without recharging the pack. Removing support restores the chassis's authored damping.

## Braking, cargo and precision

From its own cruise, the accepted occupied cart stopped in 0.93 m from 1.05 m/s. The revised cart stopped in 1.73 m from 2.15 m/s. Both trials used a 0.05 m/s finish threshold. Comparing near-identical approach speeds isolates the brake response from the higher cruise speed.

| Revised occupied cart | Time to 0.80 m/s | Entry speed | Braking distance | Braking time |
|---|---:|---:|---:|---:|
| No cargo | 1.00 s | 0.809 m/s | 0.365 m | 1.33 s |
| Loose 24 kg battery on rear deck | 1.15 s | 0.802 m/s | 0.367 m | 1.35 s |
| Same 24 kg battery bolted and depleted | 1.07 s | 0.808 m/s | 0.393 m | 1.43 s |

Holding Shift requests 25% translation and yaw. The occupied Stage I cart settled at 0.86 m/s with a 0.95 m/s precision translation request. Its normal 3.8 m/s request is power-limited, so the ratio of achieved road speeds differs from the command ratio. Precision rotation measured 0.257 rad/s against 1.026 rad/s at full yaw. Releasing precision during forward motion produced at most 0.009 m/s of speed change in one physics tick. Reapplying it at speed produced at most 0.024 m/s per tick.

The [graphical parking run](review/precision-parking.mp4) used the physical seat interaction and actual W, S, Shift and Space events in the Hall. Otis reached 0.768 m/s under Shift and 1.325 m/s after releasing it. He braked, reversed in precision and stopped 10 mm from his departure position. The recording uses the standard occupied camera and live dashboard.

The [accepted measurements](review/drive-before.json) and [candidate measurements](review/drive-after.json) retain per-run speed, acceleration, power, energy, yaw and braking data. The baseline quarter-command trials used normalized drive requests to characterize the controller before a Shift binding existed.

```sh
godot --headless --fixed-fps 60 --script tests/validate_vehicle_speed.gd -- --metrics=/tmp/drive.json
godot --headless --fixed-fps 60 --script tests/validate_vehicle_drive.gd
```
