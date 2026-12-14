# RD-030B ground locomotion

## Operator trial

1. Dispense a powered LS-2 biped, LD-3 biped or RC-8 kit onto clear level flooring. In the control cluster menu, start machine piloting. Start with no cargo.
2. Walk with W/S, sidestep with A/D and turn with Q/R. Release the keys and watch the machine settle. Hold Alt to fold the legs, release to stand. Shift requests faster steps. Press Space with all feet planted to attempt a jump.
3. Repeat on the two scrap frames. Try an off-centre addition or fitting new stock onto a sole. The active optical view does not set the movement axes. Check the controller's forward setting.
4. Watch the foot count, capacity and power. Reduce the load or reposition the feet if the controller reports overload or balance trouble. Exit piloting before modifying the structure.

## Physical model

The same controller reads leg roles on a live machine. It counts a rigid island once for mass and world centre of mass. Each functional downward mounting needs a distinct, movable terminal island. A welded or bolted shoe can become part of that island. The whole shoe can transfer tread forces. The stock sole dimensions define the conservative footprint even with extensions.

The controller orders the mounts around the stance centre when the leg set changes. Alternating groups fold and sweep the real hinge chains. Translation and turn requests project onto each leg's pitch plane. Hip and ankle sweep oppose each other. Absolute commands are limited to the manufactured travel. A heavy rig has an extra link and different travel, with no special-case frame logic.

Each tick samples Jolt contacts on the terminal islands. Only external contacts with an upward normal component of at least 0.75 qualify. At least half the legs must touch, and only grounded legs supply force capacity. A swinging sole remains in the projected balance polygon for at most 350 ms. A machine with its centre of mass outside this envelope, fewer than two usable legs, negligible stance width or mass beyond its combined rating receives no gait drive. Loss of control restores passive tread materials and clears gait state.

The single-axis legs use assisted traction. During a step the solver reduces sticking on the foot islands and applies bounded horizontal drive to the carrier relative to supporting surface velocity. Turning and levelling use bounded moments. Moving supports receive reaction forces and moments. The chassis stays dynamic. A jump requires all feet, spare support capacity and electrical power. Its impulse is distributed by island mass to avoid stretching the hinges. The maximum speed increment is the smaller of the leg energy allowance (275 ms of allocated motor power) and the excess support limit. The cooldown is 550 ms. There is no continuous upward lift.

Expect some tread slip, especially sideways, in turns and on short radial legs. This does not solve stair placement, wall transitions or load-bearing adhesion. A leg can also run out of hinge torque, or a machine can lose balance under cargo. The support estimate only includes physically connected machine islands. Loose payloads and held objects affect the simulation through actual reactions.

## Reproduction

Run from the repository with the Godot 4.8 development binary. Append `-- 10 11` to select just the manufactured bipeds.

```sh
"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b/gait.gd
```

The fixture uses live pilot commands on the Facility floor. It measures 100 physics ticks of travel in each direction, a 72-tick turn, stopping, articulation, crouch, jumping, battery draw, release and recovery from a lateral impulse. Load and imbalance tests vary the physical carrier's mass or centre of mass in the disposable fixture. They isolate controller response from mounting geometry.

## Hall results

This headless Godot 4.8 run used the delivery floor at 60 Hz. Distances are changes along the starting chassis direction, and turns are rightward rotation magnitudes. Swing counts are forward ticks with fewer than all feet in contact. Every machine kept at least one supporting foot throughout the 100 forward ticks.

| Config | Construction | Mass kg | Forward m | Reverse m | Turn rad | Swing ticks |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 4 | RC-8 × 4 | 41.93 | 0.893 | 0.879 | 1.005 | 45 |
| 6 | RC-8 × 6 | 47.53 | 0.944 | 0.939 | 1.009 | 56 |
| 8 | RC-8 × 8 | 53.13 | 0.954 | 0.948 | 1.039 | 61 |
| 10 | RF-II with two arms | 136.22 | 0.984 | 0.991 | 0.616 | 45 |
| 11 | RF-III | 289.73 | 0.970 | 0.993 | 0.730 | 68 |
| 12 | 750 mm plate with LS-2 legs | 116.30 | 0.988 | 0.984 | 1.027 | 32 |
| 13 | 500 mm plate with four LR-1 legs | 56.31 | 0.624 | 0.666 | 0.741 | 0 |

The scrap quad shuffled with hinge motion but sustained contact on all four soles. Two LR-1s alone are rated for 48 kg. Jump input compressed and rebounded the quad without clearing the floor. All three bipeds broke contact and landed, with peak carrier rises of 73, 127 and 86 mm respectively. Alt lowered their carriers by 57, 228 and 54 mm in the transition out of turning. The heavy biped briefly reported a balance limit in the turn and resumed support on planting.

The RF-III with 320 kg added to the solver carrier moved 0.769 m over the same interval. Adding 1,000 kg instead triggered overload. The scrap biped reached 1.427 m under Shift. Injecting a 1.8 m lateral offset into the six-leg carrier centre of mass disabled assistance. These are controlled physics trials. Recheck with hand-built frames, actual bolted payloads and floor obstacles before relying on a particular design.
