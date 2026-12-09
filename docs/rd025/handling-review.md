# OP/01 physical handling review

OP/01 reached **8.918 m/s** in ordinary flight and **16.845 m/s** under boost. From boosted cruise, releasing Shift with forward demand still held reduced speed to 16.211 m/s on the first physics tick. Releasing the movement controls instead took **3.735 m and 0.650 s** to slow below 0.05 m/s. The probe used its production 75 mm sphere, 180 g mass and continuous collision detection throughout.

## Flight measurements

The comparison used the accepted RD-025 build `efc54df` and the same article factory in a running Facility. All distances and velocities came from Godot 4.7.2 / Jolt at 60 physics ticks per second with seed 25.

| Measurement | Accepted RD-025 | RD-025A |
| --- | ---: | ---: |
| Ordinary cruise | 5.945 m/s | 8.918 m/s |
| Ordinary peak acceleration | 19.00 m/s² | 26.00 m/s² |
| Boost acceleration, first 0.10 s | — | 49.75 m/s² |
| Boost cruise | — | 16.845 m/s |
| Ordinary cruise to hover | 0.674 m / 0.400 s | 1.088 m / 0.450 s |
| Precision cruise | 0.991 m/s | 0.991 m/s |
| Full boost to zero axial velocity under reverse boost | — | 0.333 s |
| Surface travel, ordinary | 0.360 m/s | 0.901 m/s |
| Surface travel, precision | — | 0.201 m/s |

## Clearance at speed

Two requisitioned steel bars formed a 120 mm opening. An oriented third 12.7 mm bar stood beyond it. Boost carried the probe through the opening and into the backstop at 16.84 m/s. Reverse input recovered it. A horizontal 12.7 mm bar stopped vertical boost, and the 9.40 mm web of a compound W12×50 beam stopped a head-on pass between its flanges. All nine strikes remained on the approach side of the steel. The tests varied the beginning of the run-up by 0, 90 and 180 mm to vary impact timing within a physics tick.

At 16.82 m/s, initial Jolt CCD occasionally let the probe through a pair of thin lips with less than 75 mm between them. Changing the run-up by 120 mm changed the outcome. A supplementary sweep now resolves opposing contacts on the actual sphere and transfers the reaction to a movable participant. In the corrected fixed-stock runs, 65 and 72 mm gaps stopped the probe at both tested phases and an 80 mm gap passed it at both. A centered boundary check blocked 74.5 mm and passed 75.5 mm. Eight additional attempts with lateral offsets from −30 to +30 mm all stopped at the 65 mm gate. Near the diameter, alignment and approach angle matter.

Repeating with **loose 20 ft bars resting on a slab** stopped the probe 23.5 mm before the plane of a 65 mm gate, and 14.8 mm before a 72 mm gate. The measured maximum separations remained 65.003 mm and 72.006 mm. Normal Jolt contact still produced rolling under sustained oblique flight on a single surface.

## Jumps and moving supports

Floor, wall, ceiling and 36.9° inclined-plane jumps each added 3.105 m/s along the measured outward normal in the first solver tick. The probe was walking at 0.900 m/s along the plane before release and still had 0.703 m/s tangential speed one tick later. Each jump cleared its anchor, retracted the feet and allowed immediate flight redirection. A second jump request in flight provided no additional impulse.

A 1.8 kg wall moved at 0.495 m/s along its slide before the jump. The first solver tick retained 0.387 m/s of that tangential movement. The wall received a measured **−0.5600 N·s** reaction along its normal. In a separate encounter with a panel travelling 5.000 m/s, the panel moved too fast to grip from a stationary hover. Matching the panel to within 0.010 m/s allowed attachment.

## Contact rolling and failed purchase

Driving obliquely into a floor or wall produced genuine Jolt rolling. Before an attachment attempt, the baseline traveled tangentially at 2.131 m/s and spun at 47.12 rad/s. Under the revised handling the probe reached 2.431 m/s with the same angular speed. Floor Attach and wall Nest both failed while the probe was rolling. Neither changed its pose, linear velocity or angular velocity at the instant the operator pressed the control.

The legs extended, scrambled and retracted while the body continued 35.34 radians of physical rotation over 0.75 s of sustained oblique input. Once it slowed, the same surface accepted a fresh attachment. The existing traversal trials also cover all three inside corners, the 0.60 m unsupported gap, the 10 mm perch, a blocked Nest approach, support removal and an unbolted moving deck.

Run the physical fixtures with `godot --headless --fixed-fps 60 --script tests/fixtures/rd025/handling_audit.gd` and `godot --headless --fixed-fps 60 --script tests/fixtures/rd025/flight_audit.gd`. The handling audit passed 70 checks and the protected flight and surface audit passed 53. These fixtures measure the rigid body and support reactions. The graphical operator trials cover camera, pilot inputs and on-screen recovery.
