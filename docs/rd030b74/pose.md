# Otis · Contact and recovery

## Native acceptance

Deploy the [motion stations](hall.md). At the bench mark, face the entrance, tilt down about 45° and wait with empty hands for roughly 0.6 s. Look for the open right hand to settle on the worktop. Follow the [moved pocket walkthrough](draw.md) and watch both ankles, palm departure, handle contact and withdrawal. Return the tool and walk to the wall stripe. Face forward at eye level, pause and step away. Neither contact should pull Otis or affect inventory.

Start at the duct mark. Tap Alt to squat. Hold Alt through the 0.4 s gesture, then crawl forward. Try rising under the beam. Once the loaded body clears it, tap Alt to kneel and crouch, then tap again to stand. Repeat with a held Uni-Bolt. The tool hand stays available for aiming. Try reversing partway through a transition.

## Pose ownership

OtisLocomotion owns movement, clearance and the collision profile. A successful posture request first checks and installs the destination capsule or prone box. The eyes and visual rig follow the same reversible schedule, with 160 ms from standing to squat and 320 ms from squat to prone. Continue restores the destination camera profile directly. The rig places the hips in actor space, shifts weight, staggers the knee folds and solves the ankles from the installed link lengths. Forearm pitch accounts for the current shoulder axis. Opposite hands and knees alternate clearance during forward crawl. Upright stepping still uses the previous Wayfarer heel and toe path.

WayfarerRig restores the base pose before sampling the next frame. The shared limb requests select the final hand owner. Climbing and genuine grip support exclude the decorative reach. Explicit manipulation, tool work and drawing reserve their own joints. A reach uses the two rigid links and a lateral elbow pole, with the wrist goal clamped to the installed span. The waist turn counter-rotates the hip mounts so foot placement and the thigh holster remain on the lower body. Shoulder swing continues on a free arm. During a pocket handoff, both hands are reserved. The physical item stays under the equipment controller.

PassivePalm checks a stationary candidate every 100 ms using at most four rays per sample. A level worktop needs downward gaze beyond 27° to enter and permits easing back to 18°. A vertical face accepts a near-level gaze. Entry speed is below 0.065 m/s and release starts at 0.21 m/s. A 300 ms dwell precedes a 278 ms approach. Unsupported points, unreachable surfaces, moving bodies, loose articles and obstructions are rejected. Loss of the surface or movement blends away over about 133 ms. A drawing hand leaves from the resting wrist while its action takes over. The un-aimed tool pose uses a separate periodic clearance ray to lift the wrist near a worktop. None of these cosmetic contacts can apply a force or prevent movement.

## Matched visual trace

Godot 4.8, Jolt at 60 Hz. From each imported checkout run `"$GODOT_BIN" --headless --fixed-fps 60 --script "$TRACE"`, where TRACE is the absolute path of the candidate's `tests/fixtures/rd030b74/pose_trace.gd`. The script holds an unloaded Otis at a common level origin, samples one second each of squat, prone, forward crawl velocity, squat and stand, and calls the visual update at each listed rate. Minimum height uses transformed foot mesh bounds relative to the actor's sole datum. Negative values indicate overlap. Wrist split measures vertical separation. Hip rise is the maximum transient lift above the squat at crawl entry. Mean cost covers only the animate call in a headless run and is sensitive to host load.

| Build | Samples/s | Minimum sole mm | Minimum knee centre mm | Peak wrist split mm | Hip rise mm | Mean µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Parent 10ed6c6 | 30 | −136.27 | 122.44 | 6.14 | 132.75 | 67.2 |
| Candidate | 30 | −1.73 | 75.19 | 69.00 | 36.08 | 84.9 |
| Parent | 60 | −140.11 | 122.43 | 6.15 | 135.57 | 65.9 |
| Candidate | 60 | −1.84 | 75.19 | 69.00 | 36.97 | 78.9 |
| Parent | 120 | −143.01 | 122.43 | 6.15 | 137.80 | 65.0 |
| Candidate | 120 | −1.80 | 75.19 | 69.00 | 36.97 | 90.4 |

The parent hip descended while its knee was still unfolding into the squat. At 60 samples/s the worst overlap occurred on squat entry. The candidate kept 1.50 mm clearance on entry. During the final return to standing the minimum changed from −96.33 mm to −1.84 mm. The trace measures Otis's visual joints only. Investigate the separately reported pitched machine in the [construct floor audit](floor.md).

## Hall replay

Run `tests/fixtures/rd030b74/pose.gd` headless with isolated data and `--fixed-fps` of 30, 60 or 120. Each passed 39 checks at 60 Hz physics. The adapter supplies pointer capture, places Otis at the marks, calls the posture gesture and equipment request, and drives movement through the mapped action. The trial measures stationary right-thigh draw, release, loose-stock refusal, loss of a wall, mid-transition reversal, blocked recovery, full crawl and exit. The separate draw replay covers belt rearrangement.

At 60 fps the rest used 28 rays in 50 ticks. Ankle displacement through the first 13 draw ticks peaked at 0.26 mm. Ready wrist height reached 1.228 m over the 1.05 m bench. During crawl, the visible hand mesh bounds cleared the floor datum by 7.89 mm at minimum. The headless posture samples agreed within 1 mm at shared tenth-second marks across all three rates.

## Remaining limits

The checked destination collider switches immediately. It does not sweep every visual link or piece of gear through the intervening poses. The crawl assumes locally level support and the contacts can slide. Automatic resting currently covers the empty right hand on static geometry. Other occupied or constrained poses skip it. The elbow and ready tool can still meet clutter outside the sampled rays. These cosmetic poses cannot catch a fall. Native timing, gear clearance, visual contact and operator acceptance remain open.
