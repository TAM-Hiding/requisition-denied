# Independent Issue #30 grip trials

The same fixed-seed Facility, Godot 4.7.2 and gameplay inputs ran on RD-024 commit `9bd40b4` and RD-025. Hold G acquired both contacts through the native surface ray. The observer measured Otis's existing joint hierarchy and the real OC-01 crane.

| Measurement | RD-024 | RD-025 |
| --- | ---: | ---: |
| Largest shoulder yaw or forearm roll/yaw, 90 ticks after release in third person | 140.07° | 0.00° |
| Weakest palm-to-surface alignment, standing rail | −0.222 | 1.000 |
| Weakest palm-to-surface alignment, rail caught mid-jump | −0.748 | 1.000 |
| Largest jump-catch hand-anchor gap | 0.00029 mm | 0.00048 mm |
| Visible hand/forearm mesh centers inside the pendant camera frustum | 0 | 17 |

An alignment score of 1 means the palm faces directly into the contacted surface. Both builds caught the elevated rail and kept the grip with Otis's feet 0.448 m above their starting height. A 120-frame graphical trial on moving 28 kg stock measured maximum hand-anchor error of 0.00226 mm before and 0.00222 mm after at pre-draw. Both builds reported a 17.53 mm endpoint offset when sampled earlier in the physics frame. The measurements use the hand socket. Unusual grips and how naturally the visible fingers meet particular geometry still need operator judgment.

![First-person OC-01 pendant before (left) and after (right)](media/grip-pendant.jpg)

## Intentional effort on a suspended beam

The crane lifted a gripped 160 kg beam and Otis clear of the floor. Four alternating W/S inputs each lasted 24 physics ticks. The test released with Esc while the load was moving.

| Measurement | RD-024 | RD-025 |
| --- | ---: | ---: |
| First horizontal force increment | 131.33 N | 423.25 N |
| Peak total grip force, against a 1,450 N limit | 925.57 N | 1,450.00 N |
| Maximum forward/back displacement of Otis | 0.0743 m | 0.2306 m |
| Maximum forward/back displacement of the beam | 0.0346 m | 0.1814 m |
| Hip / knee angular excursion, headless sample | 2.32° / 3.03° | 31.18° / 18.95° |
| Instantaneous release velocity change | 0.00 m/s | 0.00 m/s |

Grounded and zero-gravity control trials also used identical geometry and input. Both builds pushed a 28 kg floor fixture 0.11170 m and pulled it 0.63905 m. The 400 kg fixture moved 0.00013 m on its forward trial. In zero gravity the fixed-handhold trial moved Otis 0.13913 m and the free-stock trial moved the target 0.08086 m.

## Screenshot and focus

Both builds retained the grip after a Print Screen key event and after saving the rendered viewport. Switching native X11 input focus from the running candidate window to a separate capture-overlay window produced a Godot application-focus-out event and released both hands. Refocusing allowed the same rail to be grasped again. The operator's particular desktop screenshot program and compositor were unavailable for testing.

The automated fixture accepts `--baseline` to measure the predecessor and `--grip-evidence=/absolute/directory` to save views using a graphical Godot process. Create the output directory first. [Matched grip fixture](../../tests/fixtures/rd025/grip_cleanup.gd)
