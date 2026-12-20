# Wayfarer shoulders and Uni-Bolt calibration

AW-2-L and AW-2-R use `oem_arm_wayfarer_left` and `oem_arm_wayfarer_right`. Fit the 160 mm plate with local +Y outboard and +Z pointing ahead. Each arm weighs 10 kg, draws 165 W at rated power and accepts 18 kg. The six powered axes use MA-2 bearings. The neutral shoulder, elbow and wrist angles are −75°, 28° and 20° before mirroring. The hand hangs beside the chassis.

The upper arm, forearm and hand scenes come from Otis. The two spar spans change from 275 and 310 mm to 300 and 264 mm to fit the service bearings. The fingers are visual. Pad and jaw geometry carry the tool.

| Frame | Local datum in mm |
| --- | --- |
| GripCenter | 2.55 jaw radii along final link +Y |
| Handle center in gun | (0, −54, 100) |
| Heel in gun | (0, −88, 180) |
| Heel in palm | (0, 24, 0) for AW-2 and MA-2, (0, 36, 0) for MA-3 |
| Muzzle in gun | (0, 42, −190), shooting along −Z |
| UD-1 docked gun | (0, 121, 0), axes parallel to dock |

The former fixed grip rotated the gun with the cartridge when the shoulder moved from a horizontal deck to a vertical side plate. At transfer the gun now points along neutral palm +Y with its top aligned to gravity-up projected perpendicular to that axis. A nearly vertical axis retains the original indexing. The lock, pads and wrist solver share that same fixed transform until release. E and socket draw remain equipment transfers. The motors handle subsequent aiming.

The side-mounted shoulder folds outward for close work and extends smoothly from 0.82 to 1.50 m of shoulder distance. The wrist aims from the resulting bend while accounting for the handle offset. At very short distances the gun can hit the work ledge or reach a wrist stop. Back away until the muzzle clears and reacquire the target. Install and remove invalidate the sight hit immediately because the compound body can change shape indices during either operation.

## Headless bench

Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b73/hands.gd`. This Jolt test clamps the bases, rotates them ±0.42 rad in yaw, draws six real tools using the socket transfer path and directly drives the controllers for 165 ticks per target. The lateral, high, low and cross-body positions mirror with handedness and scale by 1.5 for MA-3. Error is the perpendicular distance from the target to the actual forward muzzle line. Roll compares gun +Y with projected gravity-up.

| Pair | Largest miss | Largest roll |
| --- | ---: | ---: |
| AW-2 | 1.369 mm | 0.038° |
| MA-2 | 2.446 mm | 0.083° |
| MA-3 | 0.048 mm | 0.001° |

All 61 checks passed in Godot 4.8. These 24 settled poses isolate the physical gun and wrist. The bench supplies targets directly and does not test sight acquisition, moving chassis, player input or firing.
