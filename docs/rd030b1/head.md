# Pitching the pilot's view

At the Hall robotics kiosk, select **Service biped · articulated head**. Open **Pilot Machine · Development** on its head or controller. Move the mouse up and down while walking. The readout shows the cassette angle relative to its own base. Horizontal mouse input still steers the chassis. Esc returns to Otis, where the physical tilt is visible.

For a mixed installation, assign numbered slots to a head and to an OC-1 stub or OC-3 stalk. Choose the head as primary. Switch with Ctrl+1 through Ctrl+0, then Ctrl+Tab. Fixed cameras retain the direction of their mounting plates. Only the selected manufactured head responds to vertical input. A plain onboard inspection view does not command motion.

## Construction and behavior

The pan ring now carries a low fork on the existing side bearings. Its elevation pivot moves the original cassette, markings, lens, entrance pupil and projection together. Pan remains a separate parent transform. All heads use Otis's vertical mouse sensitivity with ±60° stops and a maximum slew of 270°/s. Selecting another camera or ending the pilot session drops any unfinished command. Each head keeps its actual angle during that live session. A cold load restores neutral pitch. Saved pan, assignments, primary selection and field of view follow their existing rules.

A fixed cylinder reserves the swept housing volume on each compound body. The tilt servo uses the existing optical supply and does not dynamically reshape the rigid island or apply reaction torque. Leave this space clear when packaging the head. Older builds packed tightly around the previous yaw-only envelope may need more room.

| Head | Vertical field | Sweep radius | Pivot above flange base | Minimum crossbar clearance |
| --- | ---: | ---: | ---: | ---: |
| OH-I | 86° | 115 mm | 123 mm | 3.21 mm |
| OH-II | 65° | 174 mm | 171 mm | 2.32 mm |
| OH-III | 38° | 219 mm | 228 mm | 8.31 mm |

The headless test bounds the full mesh using every cassette vertex's radius about the elevation shaft. Subtracting the largest radius from the shaft-to-crossbar distance gives the lower bounds above. The shell's spatial radius also bounds horizontal extent under any combination of pan and tilt. This geometry check does not judge appearance or hand feel on a native display.

## Reproduce

```sh
"${GODOT_BIN:-godot48}" --headless --fixed-fps 60 --script tests/fixtures/rd030b1/head.gd
```

The fixture walks and turns the survey biped while changing tilt. It then bolts each head and both fixed cameras to a powered cart, pans the head, checks both stops against the rendered cassette transform and camera pupil, switches among assigned views, and re-enters pilot mode during a pending move.
