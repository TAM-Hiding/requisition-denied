# Vehicle speed, braking and route clearance

The occupied Stage I cart reached **3.20 m/s** on the same 15-second run that produced 2.15 m/s on RD-022B. A cart with Stage II wheels and two batteries reached **5.57 m/s** against the 5.70 m/s command. Hold Shift for a 1.425 m/s translation command and 25% yaw. Use Space for service braking. Allow about **4 m** for the occupied Stage I cart to stop from 3.22 m/s on this level slab.

## Bench measurements

Godot 4.7.2, Jolt, fixed 60 Hz, chassis seed 22, RD-022B commit `98f11fc`. Actual solver velocities are averaged over the final second of the indicated drive interval. The seat adds the operator's 85.61 kg support load to the genuine 202.86 kg bolted reference. The extra Stage II battery weighs 24 kg. All wheel and pack swaps use the production mounting and bolt interfaces.

| Configuration / demand | Drive interval | RD-022B | RD-022C |
| --- | ---: | ---: | ---: |
| Stage I, empty | 11 s | 2.55 m/s | 3.56 m/s |
| Stage I, occupied | 15 s | 2.15 m/s | 3.20 m/s |
| Stage I, occupied, reverse / strafe | 11 s | 2.12 / 2.12 m/s | 2.99 / 2.99 m/s |
| Stage I, occupied + loose pack | 15 s | 1.59 m/s | 2.02 m/s |
| Stage I, occupied, Shift | 5 s | 0.86 m/s | 1.36 m/s |
| Stage II wheels, Stage I battery, occupied | 9 s | 2.10 m/s | 2.84 m/s |
| Same wheels, Stage I + II batteries, occupied | 9 s | 3.65 m/s | 5.57 m/s |
| Independently fabricated Stage II cart, occupied | 15 s | 3.53 m/s | 5.22 m/s |

The command previously doubled from 1.9 to 3.8 m/s. Simply raising it again left the Stage I pack discharge-limited. Grounded wheels now cap effective body damping at 0.07/s, including the world's damping contribution. On an identical occupied run, 0.05/s produced 3.53 m/s and 0.085/s produced 2.99 m/s. The wheel-contact model still computes rolling resistance, grip, motor work and winding losses per patch. Lifting the wheels or attaching crane rigging restores the authored damping amount and mode.

The custom build uses independently assembled wheel pairs, rails, deck plates and an inverted under-deck battery. It weighed 368.79 kg with the operator. Its 1,200 W pack supplied 5.00 Wh during the 15 s run. Its stop grew from 2.04 m at 3.53 m/s on RD-022B to 5.49 m at 5.24 m/s.

Stage I drew 400 W and gained 0.85 m/s in the first second. The two-pack build drew 1,600 W and gained 1.99 m/s. The test checks integrated watt-hours against battery discharge. Full and Shift yaw reached 1.026 and 0.257 rad/s. Crossing the Shift threshold in either direction changed translation speed by at most 0.022 m/s per physics tick. In the graphical seated input pass, holding S for 4.25 s reached 2.135 m/s, then holding Shift for 2.5 s brought it to 1.370 m/s.

## Service braking

Distance is center-of-mass travel from pressing the brake until horizontal speed falls below 0.05 m/s. Cruise figures above describe timed runs, so the instantaneous brake entry speed differs slightly from the final-second mean.

| RD-022C configuration | Entry speed | Stop distance | Stop time |
| --- | ---: | ---: | ---: |
| Stage I, empty | 3.600 m/s | 3.581 m | 2.53 s |
| Stage I, occupied | 3.218 m/s | 4.016 m | 3.25 s |
| Stage I, occupied + loose pack, after 15 s | 2.019 m/s | 1.645 m | 2.33 s |
| Stage I, occupied, matched entry | 1.803 m/s | 1.412 m | 2.20 s |
| Same with loose pack | 1.801 m/s | 1.359 m | 2.18 s |
| Stage I, occupied, slow approach | 0.806 m/s | 0.385 m | 1.40 s |
| Same with loose pack | 0.800 m/s | 0.386 m | 1.42 s |
| Same with bolted, discharged pack | 0.807 m/s | 0.418 m | 1.52 s |
| Stage II dual-pack, occupied | 5.597 m/s | 6.015 m | 2.37 s |

The original occupied run braked from 2.15 m/s in 1.73 m. At 1.8 m/s the loose pack produced a slightly shorter stop in this trial. It took 5.48 s to reach that speed with loose cargo versus 3.03 s with an empty deck. Relative cargo drift after the 15-second run and subsequent stop was 0.4 mm. Loose cargo remains an independent body with its own contact and damping. RD-022B reached only 1.58 m/s in its 10-second loaded approach, so it has no matched 1.8 m/s result. The discharged, bolted pack added inertia without supplying power.

## Autonomous travel

The controller checks current floor and geometry at 20 Hz. It uses grounded motor capacity, available power, estimated traction and assembly mass to calculate braking distance with a 0.20 s reaction allowance. It checks the compound hull along the actual momentum vector, up to 12 m ahead, and limits speed to the available sensing distance. Detours request at most 1.2 m/s. The same stopping calculation reduces speed approaching a destination or the operator's stand-off radius.

On the original short courses, a 12.7 mm flat bar and a bolted 5 t casting appeared while the cart was travelling 1.05 m/s. Each route completed without contact. On the longer course the bolted casting appeared with the cart already travelling **2.09 m/s**, versus 1.85 m/s on the unchanged RD-022B build. The cart moved 2.09 m off the route centerline, recorded zero chassis contact and 0.0000 m obstacle movement, and finished 0.39 m from the marked destination. On the 11 m Follow course, it reached 2.25 m/s and closed to 1.934 m from the stationary operator, measured from the control cluster. A stocked or crowded hall can leave no safe detour. The controller then brakes and rescans.

In the RD-022B cold-restart custom fabrication sequence, the loaded cart strafed 0.953 m and stopped over a loose 3.39 kg flat bar. On initial RD-022C commit `706303d`, the center floor probe saw the top of the bar at 0.075 m. Although all four wheels were grounded, the controller reported an obstructed route for all 200 ticks and remained 1.300 m from its target. The controller now checks the slab beneath a grounded wheel when the center sample is obstructed. The hull, low-bar and forward floor sweeps still inspect the route ahead. A cart moving below 0.05 m/s can finish within 5 mm of its arrival radius. In the same saved world the cart reached its destination, parked 0.523 m from the mark and drew 4 W standby at 0.000013 m/s. `python3 tests/validate_custom_restart.py` checks the original approach threshold as well as parking and power draw.

![Cart passing the bolted casting after it was placed in the route.](fast-assembly-pass.webp)

Reproduce with `godot --headless --fixed-fps 60 --script tests/validate_vehicle_speed.gd` and `godot --headless --fixed-fps 60 --script tests/validate_vehicle_obstacles.gd`. Pass `-- --metrics=/absolute/path/metrics.json` to the speed test for the per-run energy, launch, braking and displacement measurements.
