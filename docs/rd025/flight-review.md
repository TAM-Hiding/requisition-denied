# OP/01 flight and ground-contact review

The 75 mm, 180 g probe reached **5.945 m/s** in ordinary flight and **0.991 m/s** with precision input. Releasing the input at cruising speed took **0.674 m and 0.400 s** to bring the speed below 0.05 m/s. These measurements used the production article factory and Jolt in a running Facility, with seed 25 and 60 physics ticks per second.

| Trial | Observed result |
| --- | --- |
| Takeoff | The idle housing settled with its center 37.5 mm above the slab. One-third second of precision ascent raised it to 309 mm. |
| Free flight | Neutral hover drifted less than 0.1 mm in two seconds. Peak measured launch acceleration was 19.0 m/s². Forward, lateral, reversed, rising and descending demands all produced motion along the commanded axis. An angular impulse produced 6.67 rad/s, and the body returned to within 0.43° of level in 1.67 s. |
| Confined flight | The probe passed through a 120 mm clear opening, hit a 10 mm backstop and flew back through the opening under reverse input. |
| Inside corners | Floor to wall, wall to ceiling and wall to an adjacent wall each produced 0.589 m of travel toward the corner and 0.455–0.456 m along the new face. Maximum displacement in any 1/60 s transition step was 7.5 mm. Detachment allowed immediate flight away from every face. |
| Panel edges | The probe crossed between two separate flush static panels and walked 0.365 m beyond the seam. At a 0.60 m unsupported gap its center stopped 28 mm before the near edge. A 10 mm-wide perch provided insufficient foot support. |
| Nest | The probe approached a tabletop from a center height of 0.25 m, reaching stance in 0.300 s. Maximum step was 15.5 mm. Drift over two seconds of rest was 0.7 mm. Piloting retracted the feet, then a second Nest reacquired the table. |
| Obstructed Nest | A floor visible through a 50 mm slot could not admit the body. Acquisition reported the obstruction and held the starting height of 0.270 m. A shutter inserted after an initially clear approach returned the probe to hover after 0.933 s. |
| Moving support | A horizontal impulse moved a 35 kg sliding table 0.597 m. The nested probe remained within 1.1 mm of its original local position. Deleting the support restored hover and allowed powered ascent. |
| Fabricated support | Two ordinary plates were joined with a production bolt and allowed to settle on the slab. An impulse moved the free assembly 0.122 m, with 3.3 mm final probe drift relative to the top plate. Unbolting preserved the actual upper plate as the nesting support. |

The first implementation stalled 24 mm before a seam between flush static panels. Requiring every valid foot contact to belong to the current panel prevented a step onto the neighboring panel. The corrected contact check permits coplanar static neighbors while retaining the unsupported-gap stop.

An early Nest approach also pulled a 0.30 kg sliding panel 42.5 mm in eight ticks, before its surface was within leg reach. With support reaction restricted to established contact, the same panel moved less than 0.01 mm while the probe approached to within 210 mm of its surface.

The audio mixer emitted spatial hover, latch and footstep voices from the ordinary probe during the trials. The accepted Aurora regression suite passed all 32 checks at `9bd40b4` and in the candidate. The new flight and surface audit passed all 53 checks. Both Aurora runs produced 0.021 m hover drift, 0.267 m impulse displacement and 1.250 N·m peak torque.

## Callback cost

A timed headless copy recorded elapsed microseconds around the production probe's physics callback, including its ray queries, pose update and audio calls. Each sample represents one active probe on the trial course. The table excludes rendering, the subsequent Jolt solver step and other Facility callbacks.

| State | Samples | Median | 95th percentile |
| --- | ---: | ---: | ---: |
| Idle in the world | 92 | 3 µs | 4 µs |
| Flight | 1,655 | 46 µs | 106 µs |
| Approach | 201 | 98 µs | 228 µs |
| Surface walking | 802 | 136 µs | 284 µs |
| Nested | 336 | 94 µs | 224 µs |

Reproduce the physics measurements with `godot --headless --fixed-fps 60 --script tests/fixtures/rd025/flight_audit.gd`. The packaged laptop build and its GPU frame times require a run on that hardware.
