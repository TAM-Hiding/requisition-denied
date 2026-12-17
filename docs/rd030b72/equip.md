# Uni-Bolt retention

E checks the distance from the shoulder to the real handle (1.25 m for MA-2 or 1.65 m for MA-3), line of access from the palm, available grip power and space for the complete tool. This short pickup is an equipment transfer. It does not simulate reaching through a trajectory to the loose item. A socket draw skips the proximity and access checks and still requires an unobstructed receiving pose. A blocked transfer leaves the tool with its previous owner.

The jaw seats two rubber-lined fingers on the lower handle. The standard Uni-Bolt collision box extends behind the handle. Its heel stays outside the jaw body so a released gun cannot be ejected by the overlap. The Jolt hinge at the handle has both angular limits set to zero. The rigid gun continues to collide with the scene and load the wrist through that joint. No script updates its transform during carrying. The exposed body accounts for 3 kg in the solver. When secured the container contributes those 3 kg to the machine instead. The machine mass readout excludes loose dynamic bodies, including the one held at the wrist.

The equipped arm marker and the joint belong to the live session. Stow removes the lock and requests neutral from the powered motors for 0.45 seconds. A subsequent job can take over immediately. X releases in place if the original collider clears the world and Otis. Otherwise the gun stays in hand. Power loss, loss of the pilot link and session exit open the grip in place. Continue restores an equipped gun as the same loose world body at its saved pose, with no joint or claim on a socket.

## Headless capture

Godot 4.8, Jolt, 60 physics frames per second. On parent `8fb6db7`, the Hall M service carrier used the ordinary carry grip after 1 drew from UD-1. I waited 60 frames after draw, recorded the gun pose relative to GripCenter and measured deviation over 60 frames of W, 60 of S and 60 released. In a second run I applied a 0.12 N·m·s impulse about the barrel during the released interval.

| Run | Peak translation | Peak rotation |
| --- | ---: | ---: |
| Parent, drive and reverse | 8.18 mm | 0.71° |
| Parent, same with twist | 8.18 mm | 2.17° |
| Spatial carrier with handle lock and twist | 0.91 mm | 0.18° |

The new test measures absolute error from the designed transform on the current carrier, beginning immediately after pickup. The parent had no fixed tool pose, so its deviations use the initial settled pose. The carrier, loading and arm controller also changed. These are regression observations and do not establish how the grip looks to a native operator.

Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b72/equip.gd`. This fixture calls the pickup routine directly to isolate retention. It sends real X, W and S events and covers blocked access, occupied jaw space, power refusal, duplicate claims, blocked drop, reacquisition, grip power loss and scene teardown while equipped. The Hall M carrier fixture exercises the E selection and socket path.
