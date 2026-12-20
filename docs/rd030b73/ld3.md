# LD-3 foot contacts and rocking

Godot 4.8 stable, Jolt, fixed 60 Hz, seed zero. The same external fixture runs on parent `c1342178` and the candidate. Each assembly starts in its own fresh hall. The stock build is the catalog RF-III biped. All three payload cases share the same LD-3 legs, two arms, BP-III pack shifted 40 mm right and a bolted 280 mm plate centered another 68 mm to the right on its rear face. Bare retains the stock soles. Flush adds one centered 280 × 430 × 18 mm plate to each foot. Overlap uses centered 500 mm plates instead. The load is physical. Only the shoe configuration changes between the three payload builds, so gross mass changes too.

[All phase measurements and consecutive one-second rocking peaks](ld3.csv)

## Contacts after settling

Widths use live collision boxes projected on the lateral axis after three seconds. A negative gap measures envelope overlap. Contacts come from Jolt manifolds on both feet and count both sides of a self-contact. Contact counts cover the whole trace. The interference check uses actual opposing foot reports during W.

| Revision | Build | kg | Center spacing mm | Edge gap mm | W self hits | Contact pairs across trace |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| B.7.2 | stock | 289.73 | 359.99 | 81.76 | 0 | floor/sole |
| B.7.2 | bare | 340.74 | 360.00 | 81.70 | 0 | floor/sole |
| B.7.2 | flush | 374.76 | 360.02 | 79.99 | 0 | floor/plate, floor/sole |
| B.7.2 | overlap | 401.50 | 360.02 | -140.02 | 714 | floor/plate, floor/sole, plate/plate, plate/sole |
| B.7.2 | stairs | 289.73 | 359.99 | 81.76 | 0 | Riser1/sole, Riser2/sole, Riser3/sole, floor/sole |
| B.7.3 | stock | 289.73 | 359.99 | 81.75 | 0 | floor/sole |
| B.7.3 | bare | 340.74 | 360.00 | 81.70 | 0 | floor/sole |
| B.7.3 | flush | 374.76 | 360.02 | 80.00 | 0 | floor/plate, floor/sole |
| B.7.3 | overlap | 401.50 | 360.02 | -140.01 | 690 | floor/plate, floor/sole, plate/plate, plate/sole |
| B.7.3 | stairs | 289.73 | 359.99 | 81.75 | 0 | Riser1/sole, Riser2/sole, Riser3/sole, floor/sole |

## Movement

Press W for three seconds from rest, release abruptly and measure the maximum horizontal controller excursion during the next two seconds. Speeds include startup. Bounce is the peak-to-peak vertical range at the VC during W. Electrical draw uses the actual pack energy change. Slip measures horizontal motion of the previous tick’s material contact point relative to the same surface, averaged over consecutive contacts on both feet. The CSV also records instantaneous Jolt contact velocities, which can differ from displacement under impulsive loading.

| Revision | Build | W m/s | Stop mm | Slip mm/s | Bounce mm | Mean power W | Stop settling s |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| B.7.2 | stock | 0.565 | 137.7 | 203.5 | 74.1 | 1768.0 | 0.600 |
| B.7.2 | bare | 0.568 | 152.0 | 219.8 | 83.4 | 1768.0 | 0.733 |
| B.7.2 | flush | 0.582 | 117.4 | 225.2 | 77.6 | 1768.0 | 0.483 |
| B.7.2 | overlap | 0.000 | 0.0 | 0.0 | 0.0 | 1768.0 | 0.000 |
| B.7.2 | stairs | 0.520 | 16.5 | 169.1 | 201.3 | 1768.0 | 0.033 |
| B.7.3 | stock | 0.564 | 142.8 | 210.4 | 74.8 | 1768.0 | 0.667 |
| B.7.3 | bare | 0.565 | 122.4 | 219.4 | 84.1 | 1768.0 | 0.667 |
| B.7.3 | flush | 0.575 | 117.7 | 226.2 | 78.2 | 1768.0 | 0.433 |
| B.7.3 | overlap | 0.000 | 0.0 | 0.0 | 0.0 | 1768.0 | 0.000 |
| B.7.3 | stairs | 0.543 | 135.4 | 193.5 | 201.7 | 1768.0 | 0.433 |

The separate stair trial uses the stock machine, four seconds of W and three 45 mm risers with 640 mm treads, 1.70 m wide. The first edge is 580 mm ahead of the foot-root midpoint. The bounce column there includes the ascent. Contact with a tread establishes reach, not a clean transition.

In stock and flush trials follow the stop and any bump observation with two seconds each of D and right arrow separated by 1.5 s of rest. Then toggle Alt down and up, and tap Space, with 1.5 s per phase. Crouch and jump span are vertical controller excursion. Air counts ticks without either sole reporting upward support.

| Revision | Build | Strafe m/s | Turn ° | Turn self hits | Crouch mm | Jump mm | Air ticks |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| B.7.2 | stock | 0.502 | -91.79 | 0 | 207.9 | 113.8 | 13 |
| B.7.2 | flush | 0.500 | -90.21 | 0 | 209.0 | 91.3 | 11 |
| B.7.3 | stock | 0.369 | -88.21 | 0 | 130.4 | 116.0 | 14 |
| B.7.3 | flush | 0.374 | -52.23 | 0 | 105.8 | 94.0 | 11 |

## Bump comparison

Apply a forward impulse of 0.055 N·s/kg and pitch impulse of 0.008 N·m·s/kg at rest and two seconds after release. Each observation lasts 15 seconds. Repeat with all battery charge removed and no active balance. Rocking is the horizontal angular speed of the chassis, excluding yaw. Settling time is the last tick above 0.03 rad/s, zero if already below. RMS compares the first and last five seconds. Peaks are maxima of successive one-second windows. Interlocked legs take the same commands but never complete a walking approach.

| Revision | Shoe | Event | Peak 1 / 2 / 3 / 15 mrad/s | RMS early → late mrad/s | Settle s |
| --- | --- | --- | --- | ---: | ---: |
| B.7.2 | stock | off | 40.86 / 22.51 / 14.68 / 0.12 | 14.715 → 0.250 | 0.450 |
| B.7.2 | bare | rest | 26.11 / 0.49 / 0.05 / 0.04 | 2.726 → 0.035 | 0.000 |
| B.7.2 | bare | brake | 23.96 / 0.42 / 0.04 / 0.05 | 2.083 → 0.051 | 0.000 |
| B.7.2 | bare | off | 43.26 / 11.08 / 7.17 / 0.07 | 10.733 → 0.156 | 0.417 |
| B.7.2 | flush | rest | 30.76 / 0.47 / 0.03 / 0.01 | 3.069 → 0.014 | 0.017 |
| B.7.2 | flush | brake | 28.44 / 0.45 / 0.24 / 0.03 | 2.733 → 0.033 | 0.000 |
| B.7.2 | flush | off | 38.97 / 11.29 / 4.25 / 0.00 | 8.566 → 0.001 | 0.050 |
| B.7.2 | overlap | rest | 32.93 / 0.49 / 0.04 / 0.00 | 3.131 → 0.004 | 0.017 |
| B.7.2 | overlap | brake | 32.96 / 0.48 / 0.04 / 0.01 | 3.149 → 0.007 | 0.017 |
| B.7.2 | overlap | off | 38.11 / 10.25 / 2.53 / 0.00 | 7.734 → 0.000 | 0.050 |
| B.7.3 | stock | off | 35.06 / 14.18 / 5.05 / 3.20 | 10.496 → 2.994 | 0.500 |
| B.7.3 | bare | rest | 26.11 / 0.51 / 0.05 / 0.04 | 2.561 → 0.039 | 0.000 |
| B.7.3 | bare | brake | 25.75 / 0.35 / 0.04 / 0.05 | 2.031 → 0.052 | 0.000 |
| B.7.3 | bare | off | 31.73 / 19.75 / 3.06 / 0.02 | 9.236 → 0.031 | 0.333 |
| B.7.3 | flush | rest | 30.77 / 0.55 / 0.03 / 0.01 | 2.850 → 0.012 | 0.017 |
| B.7.3 | flush | brake | 33.03 / 0.41 / 0.13 / 0.06 | 3.470 → 0.058 | 0.033 |
| B.7.3 | flush | off | 78.97 / 22.03 / 7.49 / 0.00 | 16.619 → 0.000 | 0.683 |
| B.7.3 | overlap | rest | 32.93 / 0.54 / 0.04 / 0.02 | 2.912 → 0.019 | 0.017 |
| B.7.3 | overlap | brake | 32.94 / 0.53 / 0.05 / 0.01 | 2.926 → 0.009 | 0.017 |
| B.7.3 | overlap | off | 38.13 / 10.20 / 2.52 / 0.00 | 7.715 → 0.000 | 0.050 |

## Findings and open checks

Both revisions passed all 50 checks across five headless launches each. No crashes or script errors appeared. The final comparison logged no shutdown warnings. An earlier B.7.3 stock trial reported one ObjectDB shutdown warning covering eight instances.

- The wide centered shoes reported 690 opposing-foot contacts during three seconds of W and no forward travel. The pilot reported “Feet touching”. The flush pair retained an 80 mm static gap. Earlier spatial trials scuffed the opposite shoe during pivot. With 8° of stance opening and 2° of swivel on the LD-3 pair, neither the stock nor the flush trace recorded opposing-foot contact, including after takeoff.
- None of these fixed loads reproduced growing or visibly sustained powered rocking. Small residual fluctuations remain. The largest loaded final five-second RMS after a powered bump was 0.058 mrad/s. With power cut, the stock biped continued drifting slightly. Its last one-second angular peak was 3.20 mrad/s and still decreasing. A different shoe placement, center of mass or operator approach could behave differently.
- Forward motion on flush plates was within 0.007 m/s of parent. Lateral motion slowed from 0.500 to 0.374 m/s, and the plated pivot lost about 38° over two seconds. The flush crouch span also fell roughly 103 mm. Contact motion is substantial, especially during strafe at 364 mm/s. These traces do not show full no-slip walking.
- Both machines reached the third shallow tread. Maximum stair tilt rose from 1.85° to 6.90°. The parent encountered its landing refusal at the edge just before W release. The candidate went farther and then stopped over a larger distance, so the 16.5 versus 135.4 mm excursions start in different gait phases. Full workshop stairs and arbitrary obstacles remain separate tests.

## Reproduction

Import both checkouts once with the Godot 4.8 executable. From each checkout run the identical candidate script, with the absolute path in `AUDIT` and the executable in `GODOT_BIN`.

```bash
for build in stock bare flush overlap stairs
do
  XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --script "$AUDIT" -- "$build"
done
```
