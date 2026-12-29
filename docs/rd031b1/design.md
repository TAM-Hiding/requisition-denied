# Editing First Awakening

Run `bash Play.bash --builder` in the extracted package or `bash packaging/linux/awakening --builder` from a source checkout. Builder frames the wake chamber on the Recovery floor. Use **File → Save As** to start your own revision. **Open → Examples** also contains the original First Descent v01.

## Reposition the start

1. Select **Otis · Wake** in the level list. Drag in Plan or use the arrow keys. The conduit and rear push-off bar move with him. Hold **Shift** to bypass geometry snaps or to nudge by 10 mm with the arrows. **Alt + click** selects one member. Inspector fields always edit the last selection.
2. Select **Loose grab bar**. **Base Y** measures the lowest point of its rotated envelope above the chosen floor. Enter `11067 mm` to lower the bar 200 mm. Press **Enter** to preview and **Enter** again to accept. Alternatively, press **Y**, drag vertically in Plan, accept, then press **Y** again to clear the axis lock. **Page Up / Down** uses the grid step.
3. Select **01   Inertial recovery**. **Drift time s** sets the active interval after the warning. Change it to 9.25, preview and accept. **Esc** cancels a preview. **Ctrl+Z** and **Ctrl+Shift+Z** step through accepted edits.
4. Use **Export**, choose a fresh filename ending in `.rdplan`, and reopen that copy. **F6** runs the chosen or first start. **F6** again returns to the live edit. **Play here** checks for floor support and skips the airborne sequence.

To author a new chamber, choose **Cylinder**, set **Clear W** and **Clear D** to the same diameter, then enable **Zero gravity at wake**. Place an Otis start, tick **Floating placement**, enter a height and set the three drift components in room axes. Give loose stock its own height, orientation and drift. Add a vertical conduit. Keep the player's feet and camera clear and try the actual reach in Play. Place the service cradle facing local +Z with a 1.5 m clear apron and the protected spare mounts within 3 m. Choose each mount's cartridge in **Spare**. A loose spare uses a 130 mm carrier.

## Survey and limits

The v02 copy retains the v01 floor elevations, links, transfer landing, right stair and all fittings outside recovery. Its 10 m diameter, 12 m high chamber replaces the two rectangular overhead frames. A 72-segment arc meets a flat approach with short returns beside the original shutter. One footprint supplies the floor and roof meshes, Jolt collision, room lookup, clearance and picking. The adjoining flat bay owns the shared wall. The two door skins still enclose the moving leaves.

- Plans remain plain UTF-8 JSON. Existing departments use `rd-department` version 1. New features use version 2, catalog 1. The first field group is `room.shape` (box or cylinder), `room.wake` (boolean) and `room.window` (1–120 seconds). Only one wake room and one personal cradle are supported per test.
- A floating spawn or stock item needs `floating: true` in that room. The room-local `vx`, `vy`, `vz` vector is limited to 1 m/s. The normal clearance and live capsule checks still apply. A floating start bypasses the support rays. Save files and live part ownership stay outside the plan.
- `conduit`, `cradle` and `mount` are fixed fixtures. The round conduit has one continuous box grip. The cradle and mount use fixed housing dimensions and schematic editor previews. `mount.slot` and `stock.spare` select a catalog entry. Stud and ram details are visual fittings on the existing steel rod and tube bodies, which provide their mass and collision.
- A cylinder supports one centred opening to a flat bay. Use equal dimensions of at least 2 m and leave at least 400 mm on either side. Use **Move wall** on the opposite face to change the diameter while keeping the doorway fixed. The room overlap test reserves the rectangular construction envelope. Keep fittings clear of the shallow vertical ribs. Clearance checks use conservative article envelopes. They cannot predict the final drift, fall or slide.

The scripted [design test](../../tests/fixtures/rd031b1/design.gd) exercises a viewport drag and inspector edits, export and Play, the rear grip, slab, jamb and pocket rays. The [route test](../../tests/fixtures/rd031b1/route.gd) starts on the service strip, walks the route and uses E at both doors. A second setup places Otis and two floating articles close to an open iris to test a held load, a push-off throw and a release in the doorway. Headless input exercises the UI and physics. Native display, input feel and frame pacing still require inspection on the Dell.
