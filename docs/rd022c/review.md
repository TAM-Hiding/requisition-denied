# Independent operator playtest

Otis walked a held steel plate into the same custom Stage II vehicle on level concrete. The parked chassis moved **8.4 mm**. In Neutral it moved **269 mm**. The same walking trial on RD-022B moved the idle chassis **120 mm**. Otis retained his grip in all three runs.

| Godot 4.7.2, Jolt at 60 Hz | Otis travel | Peak chassis displacement | Held contact ticks out of 65 | Peak grip impulse | Peak parking force |
| --- | ---: | ---: | ---: | ---: | ---: |
| RD-022B idle, `98f11fc` | 1.52 m | 119.8 mm | 11 | 4.62 N·s | 0 N |
| RD-022C Parked | 1.41 m | 8.4 mm | 48 | 4.62 N·s | 916 N |
| RD-022C Neutral | 1.64 m | 269.1 mm | 11 | 4.62 N·s | 0 N |

The test dispenses individual stock and installs 21 Uni-Bolts on a 17-member, 283.18 kg chassis. It has four Stage II wheels, a Stage II battery below the deck, two lifting eyes and a seat. The fixture stages part poses and aims fastening rays. It resets the cart to the same settled pose for each walking trial. Otis starts 1.92 m behind the rear deck center and grabs a 280 × 430 × 18 mm steel plate. Its center starts 0.95 m behind the rear deck center. The script holds the ordinary forward movement action for 65 ticks. Both the player and workpiece can contact the vehicle, so the chassis displacement measures their combined effect. These are individual trial results. A separate run against the same RD-022B checkout measured 110.3 mm of chassis travel.

![Otis holding stock against the parked custom chassis](review/held-plate.webp)

## Fabrication, driving and lifting

- Otis selected the rear deck using **J**. Near the seat, the plate stopped with the readout at 16.2 mm. Moving the aim 115 mm toward the free rear edge produced a 0.54 mm face gap. The chassis center stayed at the same recorded position during this approach. The first Uni-Bolt drew the gap down to 0.20 mm. A second bore added a bolt with no measurable change in relative position.
- With the workshop toolbox resting loose on the deck, seated **W** released Park and accelerated the vehicle to 1.24 m/s. **P** selected Braking in motion, then Parked at rest. Launch through stop covered 0.81 m. The toolbox moved 0.034 mm relative to the deck. **N** selected Neutral and **F** dismounted the operator.
- After selecting Park at the cluster, the crane raised both eyes together. The chassis rose 1.60 m. The sling legs carried 1.62 and 1.64 kN, all four wheels cleared the slab and parking traction fell to 0 N.
- The live suspended world was saved to a separate test slot, read back and restored into a fresh Facility in the same process. After a further 60 physics ticks both original eyes remained attached, all 23 bolts remained installed and the controller reported Parked with no wheel contacts. The loose toolbox retained its original shim stack. Independent process restart coverage is in the [control report](control.md).

![Two-eye lift after the parking and fabrication trial](review/parked-lift.webp)

## Reproduction

Run from the project directory with a graphical display so Godot can capture the mouse and enable Otis’s normal walking input. The test keeps rendering off between optional inspection photos. It stages the empty hook near the assembly before applying ordinary hoist control.

```sh
godot --audio-driver Dummy --rendering-method gl_compatibility --fixed-fps 60 \
  --path . --script res://tests/fixtures/rd022c/operator_review.gd -- --out=/tmp/operator.json
```

Add `--photos` after the argument separator to regenerate the two exterior-camera views. To repeat the walking baseline, copy the [fixture](../../tests/fixtures/rd022c/operator_review.gd) outside the repository, run with `--path` pointing to an imported checkout of `98f11fc`, select that absolute script path, and add `--baseline`. The baseline passed all four checks. The updated session passed 26 checks, and the separate photo run passed all 28 including both captures. The measured runs used software OpenGL on X11. They exercise scripted input and physical responses. Controller feel on the target workstation remains a hands-on check.
