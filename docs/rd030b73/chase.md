# Pilot optics and framing

Start the pilot and tap **C** for a centered chase view. Check both feet and the ledge while walking. **Shift+C** opens a right-shoulder view from either onboard or chase. Use it again to center the chassis. **C** from either external view returns to the selected instrument. Wheel zoom, mouse orbit, Y heading mode and Ctrl+number optic selection still work. Each instrument retains its own pan and tilt. Hold RMB with the gun equipped for a narrower aiming view.

A centered sightline can put the machine itself between the crosshair and the work. Switch to the shoulder view or an unobstructed onboard optic for a nearby pad. A visible pad can still be behind an obstacle relative to the muzzle. Move the gun clear and wait for the firing cue.

## Geometry

The parent applied a sideways offset in normal mode and fitted the boom to a world-space box around all moving parts. That composition put a stationary chassis in the left third of the image and let appendages change the focus.

The new view centers on the extent of the hip mounts, falling back through wheels, frame, deck, shoulders and control. The boom uses mount span, nominal leg chain reach and fixed upper hardware. Moving links, held stock and rear batteries do not set its size. Physical pitch, sway and translation of the frame still move the camera. The default elevation is about 33 degrees and shoulder elevation is about 20 degrees. Both use the same sphere sweep and center ray for immediate retraction and filtered recovery. The default framing targets travel at normal zoom. Deliberate close zoom, aiming, a low ceiling and a wall against the boom can crop parts of the machine.

## Measured checks

In Godot 4.8 headless at 60 physics ticks per second, sample the platform origin as a fraction of visible viewport width after settling and switching to chase. Both runs use chassis seed 317. The comparison uses the same setup and projection sequence on parent c1342178 with the new mode checks omitted.

| Platform index | Parent 1280×720 | Parent 1280×800 | B.7.3 both sizes, rounded |
| --- | ---: | ---: | ---: |
| 4 | 28.42% | 26.02% | 50.0% |
| 1 | 28.05% | 25.61% | 50.0% |
| 11 | 29.37% | 27.08% | 50.0% |
| 14 | 25.09% | 22.32% | 50.0% |
| 12 | 26.85% | 24.28% | 50.0% |
| 15 | 27.10% | 24.56% | 50.0% |

The B.7.3 chase fixture checks center within three percentage points, sole datums inside a 3.5% frame margin, unchanged framing after excluding links and battery from a copy of the machine description, shoulder selection, off-axis obstruction and recovery, recentering and return onboard. The B.7 camera fixture covers obstruction, recovery and held heading. B.7.1 gimbals and B.7.2 aim now explicitly request the shoulder composition for offset-line tests. Their occlusion and accuracy requirements remain in force.

## Rendered review

The handoff sheets use mesh triangles and transforms sampled during Hall N physics runs. Blender Cycles supplies studio lights, a ground plane and simplified materials. Front and side views share samples from the same walk. The two perspective views use the Godot camera transforms and vertical field of view at 16∶10. Studio views omit hall surroundings, HUD, text and native shading. Review in the native game is still needed for label legibility, motion feel and occlusion in a cluttered player-built bay.
