# RD-030B.1 · Walking trials

![Measured foot displacement and clearance on the Hall floor](stride.svg)

Both traces follow the first installed leg. The commands act on the existing bounded hinge motors. No mesh animation or joint teleportation drives these measurements.

## Changes

LS-2 and LD-3 spend more of the cycle with the knee folded. Wider hip sweeps and an opposing ankle command move the foot farther past the mount. The requested angles still stop at each bearing's existing travel limit. The LD-3 also flexes its hock ahead of peak lift and counter-rotates its ankle. Two-legged machines retain more tread friction during forward and reverse travel. Turning and sidestepping still need slip because the bearings have a single axis. Radial LR-1 timing and travel remain unchanged.

## Matched headless results

Compare the accepted `70bcb68` build on the left of each arrow with the refined controller on the right. Each machine kept at least one supporting foot for 180 of 180 sampled ticks. The lowest observed upward alignment of the mounting axis was 0.998 across both runs.

| Machine | Fore-aft stroke, mm | Peak clearance, mm | Travel, m/s | Stance slip, m/s | Chassis heave, mm | Mean W, both runs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Service biped | 182 → 283 | 45 → 52 | .637 → .561 | .586 → .403 | 51 → 17 | 487 |
| Heavy biped | 207 → 414 | 133 → 189 | .615 → .623 | .451 → .324 | 89 → 95 | 1,768 |
| Scrap biped | 179 → 273 | 25 → 48 | .635 → .549 | .651 → .432 | 41 → 18 | 488 |
| Four radial legs | 50 → 50 | 64 → 64 | .561 → .561 | .581 → .581 | 51 → 51 | 136 |
| Heavy biped, +320 kg | 241 → 441 | 140 → 194 | .477 → .423 | .340 → .239 | 118 → 106 | 1,768 |
| Scrap biped, centre shifted 35 mm right | 180 → 284 | 28 → 51 | .635 → .554 | .618 → .370 | 38 → 17 | 488 |

Measured service hip, knee and ankle ranges were 24.8°, 46.6° and 23.7°, previously 22.8°, 39.0° and 22.2°. Heavy hip, knee, hock and ankle ranges were 23.8°, 25.9°, 23.7° and 19.3°, previously 14.4°, 19.3°, 15.3° and 11.5°.

### Method and limits

Run from an imported project with Godot 4.8 stable. The optional trace prints each sample for the two graphs. Remove the environment variable for summaries only.

```sh
STRIDE_TRACE=1 "$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b1/stride.gd
```

The fixture settles each piloted machine for 72 ticks, holds W for 60 acceleration ticks and samples the next three seconds. The baseline used the same inputs and instrumentation without the new minimum excursion and slip assertions. For load isolation, the test adds simulated carrier mass or shifts the solver centre of mass. Stroke measures sole displacement relative to the hip along the original travel axis. Clearance uses the lowest sole corner above a ray-sampled floor, with negative contact compliance plotted as zero. Slip is mean absolute fore-aft sole-centre speed during contact ticks. It includes rocking and can vary with the floor. Heave is the range of carrier height. Power uses actual battery depletion under the shared rated-load model.

Larger steps reduce sliding on these bipeds but the service and scrap frames travel more slowly. Heavy frames can bob noticeably. Assisted traction still allows slip. The radial comparison retains its previous slip. Recheck by walking, turning, stopping and exiting mid-step on your own frame before relying on its balance.
