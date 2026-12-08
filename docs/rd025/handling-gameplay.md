# RD-025A graphical handling trials

Six recordings show the production probe, optical and chase cameras, input routing, spatial audio and Jolt physics in the Engineering Test Hall. Each take starts after the fixture issues OP/01, carries and drops it using the normal equipment system, and selects **Remote Pilot** from Otis's contextual menu. The fixture positions the starting article before each take. Once the take begins, native keyboard and mouse events drive the probe.

| Recording | Measured behavior |
| --- | --- |
| [Boost through two structural beams](media/handling-passage.mp4) | Two loose, 9.144 m W12×50 catalog beams form a passage with 201 mm between webs. OP/01 traversed the entire section, spent 32 physics ticks inside and reached 16.844 m/s there. Releasing both movement inputs braked it after the exit. |
| [Full flight loop and wheel-tilt roll](media/handling-loop.mp4) | Holding W through one mouse-pitch revolution raised the body 5.763 m. It flew forward at 8.241 m/s through the inverted portion. The optical up vector reached −1.000 relative to its starting up direction and returned to +1.000. Six wheel-right events banked the camera 65°. RMB raised the banked probe 0.247 m under precision input. |
| [Rolling against the Hall wall](media/handling-wallroll.mp4) | Angled W+D input accelerated the ordinarily dropped probe into a real wall. It reached 47.12 rad/s of chassis rotation and traveled 1.428 m. The chase camera shows the shell rotating relative to the optical frame. |
| [Rapid wall walk](media/handling-walk.mp4) | Four feet acquired the wall. The probe climbed across the wall finish boundary, gaining 1.214 m in 80 physics ticks and reaching 0.900 m/s. The live mixer started 21 spatial step voices during the measured climb. |
| [Jump from a moving wall climb](media/handling-jump.mp4) | Space released the feet. With forward climb input still held through the first tick, the probe traveled outward at 2.920 m/s and upward at 0.838 m/s. It cleared the old stance by 0.208 m along the wall normal after another nine ticks. RMB then redirected flight. |
| [Failed fast Nest and successful recovery](media/handling-scramble.mp4) | N was pressed during 2.297 m/s travel and 47.12 rad/s rotation. The feet extended and scrambled while the probe stayed in flight under remote control. After releasing movement and aiming at the broad wall, E established a surface stance on the same body. |

The beam-port geometry exists only in the test process. The operator can reproduce it with ordinary W12 stock. The six recorded cases passed 55 checks. Godot 4.7.2 ran at 60 physics ticks/s and captured 24 frames/s on an X11 software OpenGL display. The MP4s retain the game mix.

## Independent findings

- A normally carried and dropped probe inherited the generic equipment rotation lock. Under oblique input it stopped against the wall at exactly 0 rad/s. Launch now releases all three rotational axes on the probe. Repeating the same carry/drop and flight sequence produced the 47.12 rad/s wall roll in the recording.
- A failed fast Nest preserved remote ownership. Attempting the next E while looking along the wall selected a nearby narrow Hall obstruction and correctly failed its footing test. Turning to face the broad wall permitted attachment. Aim and support geometry matter even after speed has fallen.
- Eleven existing operator scenarios were replayed with the revised mouse altitude and Ctrl precision bindings. They covered requisition, forward flight, infrastructure inspection, wall and ceiling walking, successful Nest, Esc return, pickup and storage, three fresh-Facility checkpoint restorations, and keyboard/pointer terminal relinking. These 146 assertions ran on X11 with the render loop disabled. Only the six linked cases constitute newly recorded graphical evidence.

The physics review includes the baseline comparison, boost braking distance, high-speed strikes against narrow industrial stock, floor/ceiling/incline jumps and reactions on a moving support. [Physical handling measurements](handling-review.md)

## Operator acceptance

1. Carry a probe, drop it normally, select **Remote Pilot** and test **Shift+W** through an opening you have built. Release Shift before braking and try **Ctrl** for close inspection.
2. In the default FPV view, hold **W**, move the mouse through a full pitch revolution, then bank with wheel tilt or **Q/R**. Try **RMB/LMB** while inverted. Tap **V** to compare Inspection and **C** to see the chassis.
3. Press diagonally into a wall in chase view and tap **N** while rolling. Watch the feet, let the shell slow, aim at a broad surface and press **E**. Run along it, press **Space**, redirect and reattach. Tap **Esc** to return to Otis.

The clips exercise repeatable trajectories. Mouse comfort, perceived braking distance and the handling of an operator-built course still require a hands-on pass with the operator's hardware.

## Repeat the recordings

Run on a graphical display with a disposable user-data directory. The case names are `passage`, `loop`, `wallroll`, `walk`, `jump` and `scramble`. The log reports each take's frame boundaries and measured behavior.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --path . --rendering-method gl_compatibility \
  --fixed-fps 24 --write-movie /tmp/op01-handling.avi \
  --script tests/fixtures/rd025/handling_trial.gd -- --case=passage --record
```
