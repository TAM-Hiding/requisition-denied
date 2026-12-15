# Supported manipulation trials

The old floor branch locked rotation, rejected trackball input and returned before alignment ran. A light hinge also drove the whole chain through its own acceleration cap. In an intermediate test, dragging Pivot2 of a loaded LD-3 moved it less than 1 mm in 25 ticks.

The floor grip now uses the same manual turn packets and B/J targets as a lift. It probes the live shapes 6 mm down for an external support with upward normal above 0.6, excluding the whole chain. Each supported island bears at least 35% of its weight under ordinary gravity. The upward force is also capped by available lift at the grip and by the floor actuator. Tipping can raise the center farther as the contact rolls onto an edge. Upward aim alone cannot raise a block clear of the floor.

The remaining force drives horizontal motion after reserving effort for a turning couple. A multi-island grip distributes horizontal effort by mass, with no second drive on the touched link. Torque acts on the touched body through its actual inertia, bounded by grip capacity and local dimensions. Jolt retains gravity, contact and joint limits. Blocked packets expire each tick. This allows a joint to rotate relative to its partners, with no control override of the hinge.

## Measurements

Godot 4.8 stable, 60 fixed frames per second. Run each script with `--headless --fixed-fps 60 -s tests/fixtures/rd030b5/<name>.gd`.

| supported.gd | 40f3339 | Candidate |
|---|---:|---:|
| 125 kg block, lateral in 55 ticks | 226 mm | 461 mm |
| Forward in same drag | 139 mm | 285 mm |
| Return in 65 ticks | 331 mm | 542 mm |
| 100 kg block, yaw in one second | 0° | 60° |
| Tip from front / side, peak center rise | 0 / 0 mm | 105 / 140 mm |

The support-loss check pulls upward on a raised block, removes its platform and checks that the block falls and cancellation preserves its velocity.

Both tipping trials released above 87° and settled on the next face. The supported test passed 21 checks.

## LD-3

In `articulated.gd`, both handed LD-3s came from OEM delivery. With the Uni-Bolt equipped, a 69 kg cartridge grip moved the leg onto a plate, yawed it and released it. The actual tool installed, seated and removed the cartridge fastener, then installed a 45.57 kg plate at the foot. The 114.57 kg mechanism remained dynamic. Over 25 ticks per handle, the four links, foot stock and cartridge each moved 114–158 mm laterally and turned 3.1–13.0°. Removing the foot fastener via the graph while gripping the cartridge cancelled the drag and left three independent live bodies. Both sides passed all 81 checks combined.

The test stages the two plates and camera positions, calls production controls and never writes the dispensed leg pose. It cannot verify player reach from a continuous walk, pointer feel, or the complete manual assembly sequence. For native testing, dispense each leg with a plate nearby. Grip the cartridge, turn it and place the square flange flat on the plate. Install and recover a bolt near a flange corner. Add a plate at the foot, then drag from each link and the plate. Check that the heavy chain pivots and slides without hanging in air, then release with Escape.

## Sideways drag stability

GitHub run 49492858199 exposed friction-induced roll on the 85 kg crate after the rotation lock was removed. At 60 fixed FPS it rose 136 mm in 45 ticks without a turn request in three local reproductions. For single-island translation, the reserved turning couple now damps rotation when there is no turn gesture. The same trial moved 490 mm laterally with a 2.7 mm rise. Both deliberate tipping trials still settled on the next face. The existing 20 mm height bound remains unchanged.
