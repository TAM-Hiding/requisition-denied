# Independent operator review

All eight clips show the running Facility with its native controls and HUD. The input script operated the physical rack, selected contextual actions, steered the probe with keyboard and mouse events and returned control to Otis. The geometry, poses, camera feed and stereo sound come from the game.

| Recording | Observed behavior |
| --- | --- |
| [1. Requisition and remote takeoff](media/01-deploy.mp4) | The rack issued one 75 mm probe on the Engineering Test Hall pad. The operator selected **Remote Pilot** and climbed from the slab. |
| [2. Flight through the Hall](media/02-hall-flight.mp4) | Forward input reached 5.95 m/s. The probe moved 7.86 m from its start through a lateral reversal and stop. |
| [3. Inspect elevated infrastructure](media/03-infrastructure.mp4) | The optical camera rose to 8.89 m beside the crane, then turned and moved laterally under precision input. |
| [4. Climb a wall](media/04-wall.mp4) | The feet attached to the right Hall wall. The body climbed 0.83 m, then retracted the legs and returned to flight. |
| [5. Traverse the ceiling](media/05-ceiling.mp4) | The probe attached beneath the roof, walked 0.81 m along the underside and detached. |
| [6. Nest](media/06-nest.mp4) | From a low hover, the operator selected **N**. The feet extended, the probe settled on the floor, and the feed returned to Otis. |
| [7. Return control to Otis](media/07-return.mp4) | **Esc** returned the original camera. The next mouse and forward inputs turned and moved Otis while OP/01 hovered independently. |
| [8. Recover and inspect the probe](media/08-recover.mp4) | Otis selected **Pick Up**, held **E** to stow OP/01, then opened the inventory and inspected the same item. |

The first recording uses the actual requisition button and sightline-checked pilot menu. The fixture places Otis at those two interactions. Other takes begin with an issued probe, reposition Otis while he carries it, then deploy it with the ordinary equipment drop. Every recorded flight and surface movement uses the gameplay input path. Across these eight finished recordings, 85 checks passed. All takes used Godot 4.7.2, Jolt at 60 physics ticks/s, and software OpenGL on a graphical X11 display.

The shell has two domes with a recessed dark equator. A separate close inspection camera shows the printed model designation on the rear access plate. [Physical housing detail](media/housing.webp)

## Equipment and checkpoint checks

A separate 46-check trial published, validated and read disk checkpoints, then loaded each into a fresh Facility within the same process. An airborne probe preserved its identity and world location, a nested probe regained the original floor support and leg stance, and a stowed probe returned to the original satchel. Each load gave Otis ordinary control. Deleting the probe during a later live connection also restored his camera and controls.

The operator drew the restored probe from the satchel and put it into the service toolbox. The toolbox gained the probe's mass, the inspection showed its original item ID, and its internal physical proxy contained the manufactured housing and leg meshes. Retrieval from the bottom of the box was refused. Lifting the probe through the opening permitted retrieval and deployment with the same ID.

The readout initially retained Otis's equipment slots and drop message over the remote feed. The corrected optical HUD shows the probe state, reticle and controls. Picking up an airborne probe initially left its motor loop playing in storage. The recovery trial now verifies that the loop finishes after stowing.

The first rack link picker opened, but clicking a restored probe closed the popup without transferring control. Its replacement lists deployed IDs directly on the CRT. After separate fresh Facility restores, a projected mouse click selected a ceiling-nested probe from the second row, and **Down**, **Enter** selected a flying probe from the second row. Each scenario had an independent idle unit in the first row. Both corrected paths linked the intended body in place, passing 17 pointer checks and 16 keyboard checks.

## Recorded sound

Godot Movie Maker captured the running engine's master mix. The MP4s retain 48 kHz stereo audio. The two surface recordings each started 13 distinct spatial footstep voices during the measured walk. Signal matching against the three source-bank variants also found all 26 taps in the encoded tracks. The comparison allowed the same pitch variation as the live mixer. The files retain their recorded levels.

## Repeat a take

Use a graphical display with mouse capture enabled. From the project directory, use the following command, changing the case to `deploy`, `flight`, `inspect`, `wall`, `ceiling`, `nest`, `return` or `recover`. The lines beginning `OP01 FRAME` identify the main demonstration within each untrimmed take. The `edge` case runs the equipment and checkpoint trial. Use `uplink_mouse` and `uplink` to repeat the restored rack selections.

```sh
godot --rendering-method gl_compatibility --fixed-fps 24 --write-movie /tmp/op01-wall.avi \
  --path . --script res://tests/fixtures/rd025/operator_trial.gd -- --case=wall --record
```

The clips use scripted player input. Subjective piloting feel, loudspeaker balance and frame pacing on the operator's workstation remain hands-on acceptance items.
