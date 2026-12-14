# Engineering Test Hall trials

Use the Hall robotics kiosk or the **OEM Robotics** tab at the rack. Scroll past the loose components to **JIG**, select an assembly and press **Assemble prototype in Hall**. Keep the delivery strip clear. Give the feet or wheels a moment to settle. At the VC-1 or a mounted camera, choose **Pilot Machine · Development**. Escape returns control to Otis.

| Jig | Installed hardware | Trial |
| --- | --- | --- |
| Service biped · two arms | RF-II, two LS-2, two MA-2, BP-II and OC-1 | Walk, turn, stop and use each forward-facing hand. The low camera frames both grips at 16:9. |
| Powered digitigrade walker | RF-III, two LD-3, 74 kg BP-III and OC-3 | Walk and adjust height under the rear pack's weight. The older **Heavy digitigrade chassis** is still a passive frame without a controller or battery. |
| Scrap plate · stride biped | 750 mm plate, two LS-2, BP-II and OC-3 | Repeat the biped trial without a manufactured torso. |
| Scrap plate · four outriggers | 500 mm plate, paired LR-1 legs on opposite ends, BP-I and OC-3 | Compare stepping and turning against the four-, six- and eight-leg radial jigs. |
| Wheeled service arm | 750 mm plate, four MW-I wheels, one MA-2, BP-I and OC-3 | Drive, stop and reach forward. Driving and manipulation draw from the same 400 W pack. |
| Scrap plate · three arms | 750 mm plate, three MA-2 arms, BP-I and three OC-3 cameras | Use Tab to cycle arms. Ctrl+1, Ctrl+2 and Ctrl+3 switch to the corresponding left, centre and right views. The centre camera is primary. |

All six have one bolted VC-1. For manipulation, place a loose block near an open grip, adjust with J/L, I/K and U/O and use G to grab or release. Switching arm releases a held object. The three-arm plate stays on the floor and has no drive. Its pack can supply two simultaneous 180 W pose commands plus optics and standby. A third full-rate pose exceeds the pack rating.

## What the fixture builds

The kiosk uses the preview's stock recipes, bolt origins and mating transforms. Assembly probes the physical surfaces, installs ordinary bolts and assigns the three camera slots through the optics service. Removing a bolt changes the ordinary machine graph. Kit numbers are ordering choices only. Stepping, manipulation and power allocation read installed hardware.

The radial deck's pad study reads current static surface contacts at LR-1 soles and includes the mass of all connected islands. It estimates available holding reserve. It applies no adhesion force and does not demonstrate wall or ceiling traversal.

## Repeatable checks

From the project root, run with Godot 4.8 and an isolated development profile.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
for fixture in rd030a/catalog rd030a/platform rd030b/rigs
do
  "${GODOT_BIN:-godot48}" --headless --fixed-fps 60 --script "tests/fixtures/$fixture.gd" || exit 1
done
```

The Hall fixture presses the actual kiosk delivery button. It checks bolt count, flange clearance, machine membership, installed mass, independently simulated links, idle settling over 120 physics ticks, optical framing at neutral and physical removal of the last optic. Framing checks the sensor bounds, not occlusion throughout travel. Delivery tests do not establish that an arbitrary load or limb arrangement can walk.
