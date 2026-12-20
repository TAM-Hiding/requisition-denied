# Walking, support and clearance

## What moves

Otis keeps his existing hips, standing pose and crawl. In `scripts/locomotion/otis_locomotion.gd` the character controller resolves posture clearance, acceleration, balance on the floor and `move_and_slide` before advancing the step phase by measured distance. `scripts/character/wayfarer_rig.gd` uses that phase to pose the thigh, shin and foot. Those visual joint angles cannot support an attached load or determine reach for a physical mechanism.

Optics sends pilot movement in the selected heading frame to the robotics service. `scripts/robotics/oem_gait.gd` shares `MotionIntent.approach` and `advance_step` with the character path. It mixes forward travel relative to the support with a motor clock so the machine can initiate a step and pivot from rest. Input release shortens stroke, then restores passive tread friction. Engineering mode allows manual joint targets. Constructs have no crawl.

Each leg projects the step and turn tangent onto its own installed axes. Alternating groups follow mount order around the frame. The hip sweeps and rolls, the knee folds, a digitigrade hock adds clearance and the ankle counters pitch and roll. Inward travel accounts for sole width on a pair. Mild heading corrections on aligned legs stay in the pitch plane. The physical links provide the visible pose, collisions, hard stops and feedback. The slowest eligible gearbox limits cadence. Heavy assemblies and limited battery output reduce drive. Dual contact lets the departing leg trade holding torque for speed ahead of swing. This is a phase and contact estimate of weight transfer. It does not measure how much load the opposite leg has actually accepted.

The support test projects the assembly mass centre into a hull built from live contacts, ground-checked corners and recent landing opportunities. A future landing can extend that hull. Only present contacts supply traction, turning and capacity. The controller still **assists** balance and movement. It meters tangential force and steering torque at the grounded soles and applies bounded attitude correction to the frame, accounting for the traction lever. Movable supports receive reactions. There is no commanded horizontal root force, pose reset or airborne balance correction. Tread friction drops while stepping, particularly on lateral travel. Feet can slide considerably, especially on short radial legs. The controller does not solve an exact no-slip contact constraint. Extra plates can still interfere and trigger the foot contact warning.

Crouch folds joint targets at a limited rate. Recovery and jump preparation sweep the trunk and its fastened shapes overhead. Held tools and independently moving extremities still rely on contact. A supported jump reserves 85% of available leg watts over 250 ms and needs all eligible feet down at release. Takeoff uses an explicit impulse split by physical body mass with recoil on free supports. A short landing fold follows more than 75 ms airborne. A held input cannot repeatedly launch. This is an assisted launch model. A ceiling farther away than the clearance probe can still be struck.

## Free-floor results

Godot 4.8 stable, Jolt, 60 Hz headless. Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b73/stride.gd` from the project. The same RF-II test build carries each new pair. This is separate from Hall N. After 72 settling ticks each command lasts 1.8 s followed by 1.5 s released. W, D, right arrow and S run in order. Speeds use signed travel along the starting axis, shown as positive in the commanded direction. Side range measures one sole in its mount frame during D. Power is whole-machine charge depletion during W.

| Pair | Mass kg | W m/s | D m/s | S m/s | Right turn ° | Side range mm | W draw W |
|---|---:|---:|---:|---:|---:|---:|---:|
| LW-1 | 124.22 | 0.188 | 0.269 | 0.186 | 41.0 | 66 | 427 |
| LW-2 | 140.22 | 0.305 | 0.326 | 0.313 | 68.5 | 101 | 727 |
| LW-3 | 160.22 | 0.205 | 0.253 | 0.233 | 65.1 | 49 | 1087 |

| Pair during W | Vertical span mm | Stop displacement mm | Sole travel on contact mm/s |
|---|---:|---:|---:|
| LW-1 | 20 | 35 | 148 |
| LW-2 | 22 | 112 | 239 |
| LW-3 | 38 | 76 | 119 |

Sole travel samples horizontal displacement of the foot datum on frames with any contact. This includes rocking and touchdown. See the LD-3 audit for the more selective material-point slip test. LW-2 folded 58 mm and stayed down under a temporary beam. Extension resumed when the beam cleared. The first run passed 34 checks across the three pairs. The LW-2 rerun passed 17 checks including three additional checks for release and retaking control under the beam.

## Existing machines

`tests/fixtures/rd030b71/motion.gd` uses a shorter forward start of 1.5 s. Same fixture and physics settings on parent c134217 and candidate. Stop displacement is measured after release.

| Build | Travel m | First 100 mm s | Vertical span mm | Stop mm | Crouch mm | Jump rise mm |
|---|---:|---:|---:|---:|---:|---:|
| LS-2 parent | 0.684 | 0.467 | 49 | 123 | 59 | 48 |
| LS-2 candidate | 0.534 | 0.533 | 42 | 84 | 56 | 50 |
| LD-3 parent | 0.736 | 0.433 | 70 | 118 | 209 | 69 |
| LD-3 candidate | 0.744 | 0.433 | 72 | 114 | 131 | 94 |

LS-2 loses 150 mm of forward travel in this start and stops 39 mm sooner. LD-3 loses roughly 78 mm of crouch depth. Otis moves 5.588 m in both traces. These measurements cover simulated motion. Native input feel, rendered foot placement and operator acceptance require separate review.

## LR-1 follow-up

The initial four-leg trial exposed heavy skidding. During full radial steps, the loaded hip now budgets most torque for pitch. Yaw and roll receive 6.5% and 25% of that torque limit respectively and the joint shares a single watt ceiling across all axes. The wider sweep is available when the short legs have at least twice the machine mass in combined load rating. A heavier carrier uses the original short shuffle. Reducing the speed request during full sweep gives the motor time to finish a step.

Measured in the same 1.8 s directional fixture, 41.93 kg, 136 W.

| Input | Mean speed along command m/s | Yaw change ° | Stop travel mm | Root vertical range mm | Contact slip m/s |
|---|---:|---:|---:|---:|---:|
| W | 0.265 | +0.5 | 59 | 45 | 0.261 |
| D | 0.286 | +0.8 | 40 | 25 | 0.284 |
| Right | — | −85.4 | 4 | 24 | 0.517 |
| S | 0.287 | −0.7 | 49 | 25 | 0.261 |

The first foot stays down throughout this short forward start. At least one leg is off the floor in 55 of the first 100 forward ticks in the ground gait fixture. The longer `rd030b1/stride.gd -- 4` trial, sampled for 3 s following 1 s of acceleration, records 147 mm fore-aft excursion, 44 mm maximum clearance, 27 mm vertical span, 0.307 m/s forward and 0.247 m/s fore-aft slip on contact. The equivalent earlier stride was 20 mm with 29 mm clearance, 16 mm vertical span, 0.557 m/s forward and 0.546 m/s slip. The slower sweep reduces absolute skid at the expense of speed and bounce. **Planted stepping remains incomplete** in particular at startup and in turns.
