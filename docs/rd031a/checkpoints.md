# Builder equipment and test checkpoints

## Start and return

F6 begins a fresh test from the current design. In Play, F7 saves and F6 returns to the editor, discarding simulation changes since the last successful save. In Edit, F8 continues the saved test and F9 uses the previous generation. Check the on-screen result of F7 before leaving Play.

One private slot serves the whole Builder profile. Keep the same profile and engine version when relaunching. A different design or any edit can give the current document a different revision. Save the edited draft separately first. Use **Open test design** or **Open previous test design** in the editor menu to open the matching snapshot, then continue the corresponding generation. Exporting a department transfers its starting equipment and dimensions. Test state stays in the local profile.

## Equipment

The catalog reuses all 14 physical LayoutCatalog entries. The two planning markers appear only while editing. Fabrication tables accept bolts. Lockers and storage cabinets have independent, swept hinged leaves. Their shelves support physical objects, so an item remains in a compartment by its actual pose. Other furnishings provide their occupied shapes and appearance. The catalog grants no machining ability.

Loose stock, the Uni-Bolt II, OP/01, flat packs and matching receivers use the gameplay factories. A workpiece recipe fixes the size. The charge control uses Wh and rejects values outside the selected model's capacity. A pack may start loose or mounted on a compatible receiver. A mounted pack takes its position and orientation from the receiver seat. Only one pack can occupy a seat. A fresh start invokes the normal insertion checks. Power requires a sound physical receiver attachment as well as a latched, aligned pack. Try bolting the receiver flange to the steel fabrication table before seating the pack.

While editing, check the keying and charge whenever changing recipes. A BP/01 does not fit the example's BS/02. A BP/02 fits. Loose pieces can settle a few millimetres under gravity when the test starts.

## What is saved

The private files are `user://builder/test.checkpoint` and `test.checkpoint.bak` in the same directory. The design snapshot and its revision accompany the mutable state. A valid staged write goes through the existing world publisher with integrity checking, locking and conflict detection. The Hall retains its own `user://facility_world.json`, room names and accepted fixture catalogs.

- Loose articles receive stable serials from the supply allocator in sorted design-ID order. The checkpoint matches each design ID to its serial and recipe. Taking a tool into the hand or satchel keeps its identity and magazine.
- The graph stores each bolt's serial, grade, endpoints, transforms, group and physical root. A closed or open sliding door and each individual locker hinge are restored independently. Generated fixed surfaces must resolve uniquely in the reconstructed department.
- The actor state includes Otis's room, pose, posture, chassis and view pitch. A blocked restored Otis position causes a staging error. The test does not relocate Otis to another level. Aurora's memories use the actual department room IDs. Administrative history and inspections survive Continue.
- OP/01 keeps its equipment state, heading and any recorded surface attachment. A previously active control session must be started again. Charge and latches are restored through the same entity and graph checks as gameplay.

Finish climbs, grips, precision placement and inventory transfers before saving. Leave the terminal or remote pilot first. Let sliding doors stop. An invalid actor location, unresolved physical endpoint, extra unregistered article, missing fixture or unsupported weld can prevent a save. Read the named reason and retry after clearing the condition. An unsupported or mismatched candidate is rejected before it can replace a working checkpoint.

## Reproduce the cold test

From an imported project checkout, use an empty temporary Linux profile for the two processes. The writer refuses to replace an existing test slot or run alongside an ordinary Hall save.

```bash
profile="$(mktemp -d)"
export HOME="$profile" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
export XDG_CACHE_HOME="$profile/cache" XDG_STATE_HOME="$profile/state"
fixture=tests/fixtures/rd031a/checkpoint.gd
godot --headless --fixed-fps 60 --path . --script "$fixture"
godot --headless --fixed-fps 60 --path . --script "$fixture" -- --restore
```

The fixture scripts initial poses, uses the loaded tool's actual firing ray twice and mounts the receiver to the table. It rejects the wrong key, inserts, withdraws and reseats the correct pack, then draws 1,375 W for 2.75 seconds. The example starts at 542.5 Wh and measures 541.44965278 Wh after the draw. One round joins two plates straddling the open freight threshold. OP/01 rests on the middle locker shelf behind a closed leaf while the other leaf stays open.

The first publication places Otis on the upper landing with the gun in hand. The second places Otis in the other room with the gun stowed. A stale writer and invalid payloads must leave both generations unchanged. The negative charge case intentionally prints a validation diagnostic. A separate process reconstructs both saves, checks each article and both local bolt endpoints, tests the obstruction interlock, moves the assembly clear and closes and reopens the door. The scenarios use scripted setup and real physics. They do not measure the ease of doing each operation by hand.
