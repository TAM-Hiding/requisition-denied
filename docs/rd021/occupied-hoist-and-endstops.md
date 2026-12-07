# Riding OC-01 loads

A 0.90 m raise on the original RD-020A build raised an occupied W12×50 beam just 0.26 m in 2.08 seconds. The drum and hook completed the command. Otis remained grounded while the strap stretched by as much as 0.72 m. RD-021 delivered 0.90 m of occupied beam travel in the same interval, with a maximum strap extension of 1.72 mm.

[Watch the occupied lift and jump comparison](visuals/occupied-hoist.mp4) · [View the response plot](visuals/hoist-response.png) · [Download both 60 Hz traces](hoist-traces.zip)

## Fixtures and measurements

The fixture dispenses a real 9.144 m W12×50, rigs its upper flange with a 3.19 m strap, and lifts it clear of the slab. The second run uses a Uni-Bolt to join a separate flat plate to that beam 1.2 m off center. The long strap leaves room for Otis to jump under the hook. Both runs use chassis seed 42, ordinary hoist commands and the production character controller. The headless input adapter allows walking without a captured mouse. The comparison footage uses the live external camera and the same fixtures.

| Measurement | Stock, RD-020A | Stock, RD-021 | Assembly, RD-020A | Assembly, RD-021 |
|---|---:|---:|---:|---:|
| Empty load rise for 0.90 m command | 0.900 m | 0.900 m | 0.900 m | 0.900 m |
| Occupied load rise for 0.90 m command | 0.256 m | 0.900 m | 0.255 m | 0.902 m |
| Occupied lowering for 0.90 m command | 0.259 m | 0.900 m | 0.254 m | 0.899 m |
| Peak upward solver velocity during occupied raise | 3.728 m/s | 0.850 m/s | 3.727 m/s | 0.849 m/s |
| Peak strap extension during occupied raise | 723.2 mm | 1.72 mm | 723.9 mm | 1.68 mm |
| Peak upward beam acceleration during active jump and landing | 32.0 m/s² | 2.49 m/s² | 31.5 m/s² | 11.8 m/s² |
| Peak rider upward speed during active jump | 6.57 m/s | 4.37 m/s | 6.54 m/s | 4.34 m/s |

At rest, the individual beam placed 6.81 kN on the strap empty and 7.67 kN occupied. The weight path applied 0.838 kN under the rider, rising to 0.975 kN with an additional 14 kg in hand. The stationary jump unloaded the beam for 46 ticks and produced 0.021 m/s of upward beam speed. The active jump began with 0.589 m/s of inherited upward platform velocity and 44 ticks of flight before Otis landed. The assembly retained angular motion, including a brief 1.045 m/s upward speed on the active-jump run. A one-tick 30.9 m/s² deceleration also occurred during the off-center, equipment-laden assembly's descent. Its downward velocity changed from 0.644 to 0.128 m/s and the strap briefly went slack. The fixture does not establish the contact responsible for this separate transient.

Walking moved the rider from center to 0.79 m left, then 1.06 m right on the individual beam. The beam rose on the right by 1.1° with Otis on the left, continued through 4.3° under inertia, and subsequently tipped 10.9° in the opposite direction. Stepping across the moving flange removed the carried weight from the beam, and Otis reached the Hall floor.

## Cause and correction

Jolt's continuous collision detection (CCD) limited the actual upward displacement of the load against its kinematic rider, even though the asymmetric collision masks already routed the rider's weight explicitly. The solver reported a velocity inconsistent with the distance traveled. The strap accumulated error as the drum reeled in. At takeoff the blocked body could use that correction and Otis inherited an exaggerated upward velocity.

Three isolation runs distinguished the causes. Removing Otis's collision layer alone reproduced the 0.256 m rise. Excluding the body pair allowed the beam to rise but lost the rider's floor contact. Disabling load CCD in isolation retained floor contact and yielded a 0.900 m rise. The empty-versus-occupied tension difference was within 3% of the applied rider weight.

RD-021 uses discrete contact only while Otis's support force actually reaches a slow rigged stock or assembly root. The limits are 32 mm of linear travel and 0.012 radians of rotation per physics tick. The original CCD setting resumes as the support signal expires, a motion limit is exceeded or the rig releases the body. Otis's swept movement, weight application, ordinary collisions, free rotation, strap solve and crane force limits still run.

The archive contains 2,248 rows per build, covering 18 labeled phases per fixture. Each row includes the target, paid suspension, drum height, hook and load heights, all six velocity components, tilt, strap force, constraint errors, grounded state, applied-weight estimate, inherited vertical platform velocity, rider motion, acceleration, local foot position and carried mass. Positive constraint error means extension. Support force is reconstructed using the production floor-ray/slide contact gate and measured supporting weight. Acceleration is a one-tick finite difference of solver velocity. Phase time is the row count divided by 60. Reproduce with `godot --headless --fixed-fps 60 --script tests/validate_occupied_hoist.gd -- --trace=/tmp/ride.csv`.

## End-stop feedback

[Watch and hear a full-speed trolley arrival](visuals/endstop.mp4). This clip uses 100% camera vibration and includes 9 dB of export gain on the original stereo mix.

A travel-limit contact supplies signed preimpact speed and axis. The camera and audio stay quiet below 45% of rated axis speed. Above that threshold, impact strength rises smoothly toward full speed. The bridge uses a stronger response than the trolley. Bridge sound originates at the struck end truck nearest Otis. Trolley sound originates at its travel bumper. Each arrival plays one of three short synthesized steel impacts through the Machinery bus. Holding the control against the stop produces one contact.

The Visuals setting **Crane impact vibration (%)** ranges from 0 to 100 and defaults to 75. Save the settings to retain it across launches. Vibration fades over 0.32 s and falls off with distance to 23 m. An on-demand render pass rolls the scene around the reticle underneath the HUD. The physical camera transform, center target and controls remain independent of that render pass. At 0% the impact sound and maintenance events still occur.

The feedback regression approaches the bridge and trolley end stops with real motion, checks gentle and high-speed arrivals, first-person and centered exterior views, an unchanged board target under the reticle, held input, counter increments, source positions, fade-out, and old/new settings. Run `godot --headless --fixed-fps 60 --script tests/validate_endstop_feedback.gd`.
