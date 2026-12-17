# Hall K · Two-arm pull-up

At the Engineering Test Hall, clear the delivery pad and order **K · Pull-up frame** from **Hall Jigs**. Give the frame space to rock and slide. The machine carries a VC-1, BP-II, OC-1 and two MA-3 gantry arms on a vertical 750 mm plate with welded skids. The second assembly is a 60.3 kg portal with two 1,250 mm posts, a 1,250 mm crossbar, 650 mm feet and two 320 mm flats bolted under the crossbar. All 15 articles, 12 fillet seams and seven bolts use ordinary fabrication. The portal stands on the floor under its own weight.

1. Choose **Pilot Machine · Development** on the cluster or optic. Let the skids settle. Start in manual joint mode with the arms pointing up. Press **G**, **Tab**, **G**, **Tab**. Check for both independent grips on the portal. Use **C** and orbit to view the skids from the side.
2. Hold **Shift+K** for about 0.6 seconds. Release and hold position for another 0.6 seconds. Watch for daylight under both skids. The elbow curl and linked shoulder and wrist motion pull the machine up. The portal reacts and can move.
3. Hold **Shift+I** about 0.6 seconds to lower. Allow about 0.7 seconds for the skids to land before releasing a hand. Press **G** once, then tap **I** briefly on the free arm. Release the jog key before pressing **G** to replant. Repeat in short pulses, watching the jaw prompt. Leave the other hand gripping throughout.
4. With the skids supported, **Shift+G** releases both. Press **Escape** to return to Otis. The assembly can swing during descent and the portal can slide. Start with clear space beside the machine. This is one lift and replant on a single bar. A missed replant or overlong jog may require realignment.

## Mantis at a low ledge

Deliver **F · Mantis** in a clear bay. The automated trial positions a 750 mm plate flat on the floor beneath two vertical 650 mm flat bars welded side by side. The vertical flats face the jaws, with their midline 1.104 m forward of chassis center and the seam centered between the arms. The ledge is free to move. Approach squarely and stop when both arms have jaw contact available. Try **G**, **Tab**, **G**, then the same **Shift+K** pull for 0.6 seconds. Release with **Shift+G**. This stock setup is built by the test and requires separate fabrication in play.

Two 25 kg MA-2 grips can supply at most 490.5 N together even if perfectly vertical. Mantis weighs about 3,023 N at 308.11 kg. It also has 260 N·m stall torque per arm joint and a 180 W drive allocation per arm, with less torque available at speed. The upright face leaves part of each force horizontal. In the scripted attempt both wrists maintained contact. Combined peak load was 259 N, average battery draw 374 W and peak controller rise just 1.6 mm. A ledge climb requires other support. Keep the wheels loaded with a ramp or add driven support legs. Even twin 110 kg MA-3s alone fall short of current body weight, before accounting for their additional mass. The legless K build instead removes the wheel chassis and uses the larger arms on a 168.57 kg sled.

## Scripted checks

Run from project root with Godot 4.8 and isolated user data, for instance `TRIAL=30 XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 -s tests/fixtures/rd030b7/climb.gd`. Repeat with 60 and 120 for both settings. These are headless frame schedules at 60 physics ticks/s. The seed also varies initial settling time. The test routes key events through the pilot and measures the lowest of all eight skid bottom corners relative to the settled position. Mean wrist forces use only ticks with every corner over 15 mm higher. Replant distances use bar-local coordinates so sliding the bar cannot count as a new hold.

| Seed and FPS | Plate rise | Peak skid clearance | Ticks over 15 mm | Mean vertical reaction per hand | Replant distance |
| --- | ---: | ---: | ---: | ---: | ---: |
| 30 | 68.9 mm | 53.1 mm | 48 | 793 / 779 N | 11.7 mm |
| 60 | 63.9 mm | 50.9 mm | 51 | 781 / 792 N | 47.8 mm |
| 120 | 63.4 mm | 48.2 mm | 49 | 807 / 794 N | 26.4 mm |

All three retained both grips during the stroke, with peak resultant wrist load at the 1,079 N limit. The pack supplied 1,107 W averaged over the 149-tick lift and lowering window. The portal remained upright and settled after release. Freehand timing has not been verified. Earlier trials missed the inside edge during replant, so the bolted flats now sit 12 mm closer to the center on each side. The fixture checks delivery clearance before the first physics step.
