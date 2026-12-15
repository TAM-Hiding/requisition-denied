# B.4 suspension trials

The old spring pulled Otis back toward his posture at acquisition. On a crane cheek plate this could leave him entirely on one side of the handhold even under alternating effort. The curved hook was ineligible because its collision uses capsule segments. The plate was already grippable.

Airborne motion under gravity now uses a compliant 0.50 m shoulder radius. Radial tension supports weight and turns the velocity vector. W/S effort projects onto the tangent and tapers at speed, with weaker damping than the old lateral spring. Pump near the bottom, reverse near the ends. The chassis still limits total force. The solver applies the opposite force at the actual attachment. A slide against the hook returns the blocked normal momentum once, bounded by the actuator impulse budget. The cable, hoist, swivel, load limits and travel controls retain their existing solvers. The hook bowl acquisition traces two contacts across the same rigid casting and rejects the narrow shank. Traversal along the curve is unavailable.

## Matched Godot 4.8 trials

Run `godot48 --headless --fixed-fps 60 --script tests/fixtures/rd030b34/swing.gd` from the project. For comparison copy the same fixture to 9f0de30. The fixture stages the initial poses and bypasses pointer capture, then uses G targeting and ordinary locomotion actions. After one second settling it alternates five W/S half cycles at 45 ticks for the rail or π√(length/gravity) seconds for the crane. The moving trolley travels 4.39 m across the swing direction. These are separate trials with different payouts, so differences between rows cannot be attributed to trolley travel alone.

| Support | Signed shoulder arc, degrees | Peak Otis fore/aft m/s | Max shoulder distance m | Peak cable angle, degrees | Peak block fore/aft m/s |
|---|---|---|---|---|---|
| Fixed rail | −56.5…26.5 → −66.7…70.1 | 2.67 → 2.18 | 1.021 → 0.555 | — | — |
| Block plate, stationary, 3 m | −54.1…−4.9 → −56.9…54.5 | 1.45 → 1.58 | 0.990 → 0.584 | 8.70 → 11.13 | 0.84 → 1.56 |
| Block plate, moving, 2 m | −53.0…4.1 → −61.1…61.6 | 1.19 → 1.36 | 0.965 → 0.577 | 14.35 → 8.08 | 0.83 → 0.78 |
| Hook bowl, moving, 2 m | unavailable → −59.5…61.0 | 1.71 | 0.512 | 13.49 | 1.22 |

Angles use the vector from the standing shoulder midpoint 1.465 m above the feet to the grip midpoint, projected into the fore/aft vertical plane. Cable angle measures absolute deflection from vertical in any direction. Otis gains a wider usable arc on each matched fixture. Fixed peak speed decreased alongside the removal of excessive reach. Moving plate deflection also decreased. A separate idle stationary plate check measured 1.76° peak without pumping. The hook bowl offers better clearance for a rope swing.

The baseline fails 9 of 30 reached checks, including failure to latch the hook bowl. The candidate passes 40 checks including continuous velocity at G release, three frames of free horizontal coasting, force at or below 1450 N and responses to moving and stationary supports. These are unloaded hook trials. Existing RD-024 coverage separately exercises gripping a suspended load.

## Native check

With hands empty, hold G facing the low curved center of the hook or a lower cheek plate edge. Start with clearance beneath the feet and around the arc. Alternate W and S, then tap G through the low point. Repeat during trolley coast. Try the same sequence on a high rail with open space underneath. Check that dropping at speed carries Otis forward and that a blocked arc stops at solid members. Final timing and comfort require native testing.
