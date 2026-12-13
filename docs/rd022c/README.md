# Parking and fabrication playtest

**P** selects Park and **N** selects Neutral while seated. The control cluster and the seated **Esc** menu also expose both choices. A normal dismount requests Park. Selecting Neutral explicitly leaves the cart available to push or tow after dismounting. Driving or resuming a destination releases the brake.

Start with an occupied Stage I reference vehicle on level flooring. Repeat the fabrication steps with a chassis built from individually dispensed wheels, rails and deck plates. The ordinary wheels, rider, cargo, battery and contact surface all affect the result.

1. Drive, release the controls and dismount. Watch the vehicle decelerate before the parking brake engages. Walk a held plate into the front and side of the parked chassis. Compare the same push after choosing **Neutral** at the control cluster.
2. Select **Park**. Use **J** to mate a plate to the deck, slide the held part toward a seam and fit two bolts. Watch the deck edge relative to a floor mark and inspect both connections with **F3**. Lift the parked chassis by its eyes and check that the wheels leave the floor.
3. Accelerate on a clear straight with the Stage I cart. Hold **Shift** to maneuver, then release it and accelerate again. Compare stops with an empty deck and with loose cargo. Give an autonomous cart a destination and place an obstruction in its path while it is moving.
4. Grab an angle, enable **B**, and approach a rail with each flange in turn. Try a crossmember on a frame rotated relative to the floor. Hold **Ctrl** and fit a deliberately skewed part.
5. Leave one vehicle parked and a second in Neutral. Save the Facility, quit and choose **Continue**. Check both clusters, then drive the previously parked cart.

The comparison build was RD-022B at `98f11fc`. Measurements use Godot 4.7.2 with Jolt at 60 physics ticks per second. Operator feel and performance on the Dell remain hands-on acceptance items.

## Matched observations

| Trial | RD-022B | RD-022C |
| --- | ---: | ---: |
| Occupied Stage I, forward on level concrete | 2.15 m/s | 3.20 m/s |
| Occupied Stage I, stop from its own cruise | 1.73 m | 4.02 m |
| Lateral J approach beside a reinforcing bar, reference chassis | 64.4 mm of chassis travel | 0.057 mm parked |
| Same J approach, custom Stage II chassis | 100.0 mm of chassis travel | 0.048 mm parked |
| Walking into the custom chassis with a gripped plate | 119.8 mm | 8.4 mm parked, 269 mm in Neutral |

The 5.7 m/s translation command is three times the original 1.9 m/s command. The Stage I cart uses its original 400 W pack. A better-powered Stage II trial approached the full command. Shift requests one quarter of normal translation and rotation. Measured road speed depends on the available power, load and tire contact.

- [Wheel contact, parking resistance and towing](parking.md)
- [Driving speeds, stopping distances and autonomous obstacle trials](speed.md)
- [Operating controls and cold restart verification](control.md)
- [Angle iron, flange selection and deliberate skew](angle.md)
- [Mating-face contact and repeat bolt installation](mating.md)
- [Independent custom chassis playtest](review.md)

## Persistence and limitations

An explicit Neutral selection survives dismount, menu use and Continue. A pending Park request survives a save during deceleration. On restore it resumes braking, then latches after the vehicle slows. Throttle and steering inputs start clear. Older saves have no selector field. A stationary grounded vehicle enters Park, while a moving or suspended legacy vehicle remains free.

The operator walking trial uses real movement input and a held plate. Construction fixtures stage component poses before firing ordinary Uni-Bolts. The towing trial uses a physical test drawbar. Available grip depends on actual grounded wheel load, roller direction and surface friction. A heavy sideways pull can skid the cart; a suspended cart has no parking traction.
