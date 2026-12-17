# Otis upright steps

Upright gait and footfall audio share a cycle advanced by measured horizontal travel relative to the floor. Pace and local heading set the length. Each sole moves back along the travel direction in stance, then lifts and returns with toe and heel motion. Side travel opens the lanes and shortens stance. The rig samples the ground under each ankle, lowers the pelvis within a bounded range when extension requires it, then solves two rigid segments per leg. The pelvis shifts toward support, with torso counterrotation and opposing free arms. Motion blends in and out. At rest the B.6 hip spacing and relaxed knees remain.

The solve affects presentation only. Otis keeps his collider, speed, jump, grip, lift and equipment logic. Tool and occupied arm overrides retain priority. Airborne, hanging, climbing, crouched and crawling poses use the existing animation paths. A short ray can miss a ledge or a change under the toe, and a bounded leg cannot reach every drop. Rapid turns and speed changes can still slide during blending.

## Level floor measurements

Godot 4.8 headless at 60 Hz, one run per revision. The fixture drives the ordinary input actions in the locomotion validation scene with obstacles removed. Clearance uses the lower of the heel and toe, reporting the smaller peak of the two feet. Width is the minimum signed right minus left sole-center separation. A negative width means the lanes crossed. After 24 ticks, a stance pair requires the same sole center within 8 mm of the floor on consecutive ticks. Slip is mean horizontal displacement per such pair. The baseline never met that criterion, so a percentage slip improvement cannot be computed.

| Action | Speed m/s, both | B.6 clearance mm | B.7 clearance mm | B.6 width mm | B.7 width mm | B.7 pairs | B.7 slip mm |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Forward | 4 | 49.8 | 126.6 | 249 | 264 | 43 | 1.07 |
| Reverse | 4 | 33.3 | 125.9 | 250 | 264 | 42 | 0.79 |
| Right | 4 | 25.6 | 126.8 | −72 | 199 | 33 | 0.71 |
| Sprint forward | 6.4 | 41.5 | 179.5 | 254 | 264 | 26 | 0.42 |

Lowest sampled B.7 heel or toe was 2 mm above the floor across all four trials. B.6 reached 4.6 mm below the floor during sprint. The fixture also checks free arm opposition in longitudinal travel and return to standing after release.

From an imported checkout, set GODOT48 to the absolute path of the 4.8 executable. For comparison on 3ed6a2e, pass the absolute path of the same candidate fixture to -s while running in the baseline checkout. The new quality assertions are expected to fail on that checkout.

```bash
XDG_DATA_HOME="$(mktemp -d)" "$GODOT48" --headless --fixed-fps 60 -s tests/fixtures/rd030b7/otis.gd
```

Native review remains open. In third person start slowly, sprint, reverse, sidestep both ways, turn while moving, then stop. Check sole contact from the side, weight transfer from behind and relaxed knees at rest. Repeat on slopes and near a low edge. Compare the timing of steps with the sound. Try carrying a tool, then crouch, crawl, jump, hang and climb to check transitions.
