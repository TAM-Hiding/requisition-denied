# Independent controls and Continue review

The initial mouse-look implementation doubled the rotation for the same physical mouse movement when the game window shrank from 1280 × 720 to 640 × 360. A 7.5° pitch step became 15°, so a planned half-loop finished upright. After switching probe mouse look to unscaled screen motion, the largest step measured 7.500° at both window sizes. Twenty-four steps left the camera inverted at both resolutions. A further twenty-four restored its starting orientation.

| Independent run on Godot 4.7.2 | Live input and save | Fresh-process Continue |
| --- | ---: | ---: |
| Headless | 40 passed | 11 passed |
| X11, 640 × 360 | 43 passed | 11 passed |
| X11, 1280 × 720 | 43 passed | 11 passed |

The tests used the normal input event path with a loaded Uni-Bolt drawn. LMB descended without firing or producing a tool sound. RMB ascended without aiming the tool. While inverted, forward motion followed the optics and RMB still commanded world-up. Ctrl precision took precedence over Shift boost. V selected Inspection, C changed the probe camera, and both the horizontal wheel and keyboard controlled bank. On returning to Otis in the graphical runs, fresh RMB aimed and released the Uni-Bolt and fresh LMB reached the tool again.

Failed Nest kept the pilot in control. E attached to the slab, Space jumped away and kept the connection, and a successful N handed control back after settlement. Esc restored the prior shoulder camera with flight buttons held. A subsequent OS key repeat caused no Otis movement. Losing focus or deleting the linked probe also ended the session.

The writer published its checkpoint during a boosted climb in Inspection. The reader launched as a separate process and entered through the Facility's pending-world restore. It recovered the original flying item and equipped Uni-Bolt with Otis controlling the camera. Relinking started in FPV with neutral roll and fresh input. The independent settings file retained a 1.5× roll sensitivity, producing a 21° single wheel step in the live test. A pre-existing settings document lacking that field received the 1.0× default. An out-of-range value left the prior setting intact.

Separately, the accepted RD-025 revision wrote a world containing airborne, nested and stowed probes, passing its six writer checks. The RD-025A process read that file and passed all nine legacy-reader checks, including support and storage ownership.

Run the [fixture](../../tests/fixtures/rd025a/input_lifecycle.gd) twice from the project directory. Omit `--headless` on an available graphical display to include Otis's ordinary tool input after release.

```sh
godot --headless --fixed-fps 60 --script tests/fixtures/rd025a/input_lifecycle.gd
godot --headless --fixed-fps 60 --script tests/fixtures/rd025a/input_lifecycle.gd -- --restore
```

The X11 trials used scripted input on a software-rendered desktop. Physical horizontal-wheel hardware and operator comfort remain hands-on acceptance items.
