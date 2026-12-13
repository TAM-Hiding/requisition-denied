# Independent cart and cold-restart verification

Five successive Linux Godot 4.7.2 processes opened the real Facility from the launcher. All 169 graphical checks passed at 960 × 600 with the OpenGL Compatibility renderer, Mesa llvmpipe, Jolt and fixed 60 Hz simulation. A separate five-process headless run passed 156 checks. Each run began with the same archived RD-021 save and a new private user profile.

| Process | Action | Observation |
| --- | --- | --- |
| Continue RD-021 | Lower and release the original suspended rod and plate. Open the scrap rack, build the reference cart, remove the battery, save the disconnected state, reinstall its original physical bolt, place loose stock and mount the seat. | Battery disappeared from its electrical island while detached. Four wheels, seat, controller, battery and two eyes survived reassembly. The world contained 13 installed bolts including the original fabrication. |
| Continue occupied cart | Restore the operator, switch cameras, inject D, E, S and Space through the viewport, dismount with F and hoist the cart. Save from the administrative CRT. | The same seated operator, first-person camera and paused follow command returned with an empty key state. The 11.28 kg block was a separate rigid body and slipped 82 mm on the rear deck during the three maneuvers. |
| Continue suspended cart | Verify component IDs, individual sling lengths and cold-start motion for 90 physics steps, then release, settle, start the extractor, assign a destination and run the recovery worker. | Legs retained 2.403 and 2.427 m within 1 mm. Root drifted at most 71 mm from the published pose with a peak speed of 0.025 m/s. |
| Recover development autosave | Restore the newer released cart, extractor and destination. Advance another four simulated seconds. | The cart drove 0.65 m closer and reported “Destination reached”. |
| Recover previous world | Open the older manual generation. | Seated cart, camera, paused assignment and original battery charge returned. The later suspension and extractor command belonged to different save generations. |

The first reference layout placed both eyes at the rear edge of the deck. In the early integrated lift the cart rotated nearly nose-down. Moving the eyes beside the seat and closer to the loaded center of mass kept the loose block on the deck through suspension and restart. The final unequal-leg lift still shows inclination.

The original broken bridge drive, its negative-side incident, the damaged generator panel and broken stud, coolant command, custom belt bindings, marked wrench and original bolted rod/plate remained present throughout. The runner verified the primary save's SHA-256 stayed byte-identical after development recovery and backup reads.

| Operator input | Measured movement | Peak power | Grounded wheels |
| --- | ---: | ---: | ---: |
| D, 65 ticks | 0.494 m right | 240 W | 4 |
| E, 50 ticks | 50.6° yaw | 240 W | 4 |
| S, 45 ticks | 0.292 m reverse | 240 W | 4 |

The final brake reduced speed to 0.0106 m/s. The paired lift raised the root 1.223 m. The legs carried 1,109 and 1,058 N at the observation frame. The operator seat was vacant during the lift. The unequal bridle and offset load visibly inclined the deck.

The automated driver placed Otis at the rack, at the seat approach and at the administrative terminal, positioned the disabled bridge's hook over the job, and accelerated the recovery timer. Real ray, reach, terminal controls, contact, suspension, save workers and menu loaders handled their respective operations. The seated checkpoint used the manual save API. The constructed-cart and suspended-cart pictures use an observer camera. The operator and terminal views come from gameplay cameras. Timing and input were scripted, with rendering enabled for captures.

![Reference cart, independent cargo and lifting eyes](build-constructed.webp)

![Exterior view from the occupied seat](build-seated-exterior.webp)

![Occupied first-person view restored by Continue](build-seat-first.webp)

![Seated operator turning with the loaded deck](drive-turn.webp)

![Paired crane rigging on the suspended cart](drive-lift.webp)

![Administrative CRT confirms the suspended world save](drive-terminal.webp)

![Launcher exposing the manual and recovery generations](recovery-menu.webp)

The [per-process measurements and component IDs](cold-restart.json) are from the graphical run. Reproduce from the project directory with `python3 tests/validate_vehicle_restart.py`, or `python3 tests/validate_vehicle_restart.py --graphics --evidence /tmp/vehicle-restart` in an X11 session.
