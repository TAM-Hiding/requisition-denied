# RD-016 equipment and application guide

[Main menu and Otis icon](equipment/main-menu.png) · [RD-016 inventory before the revision](equipment/belt-inventory.webp) · [RD-016A inventory with Bag View](equipment/rd-016a-inventory.webp) · [Rotated chassis and item grid](equipment/rd-016a-rotated.webp) · [Workshop and equipment HUD](equipment/equipment-hud.webp)

## Linux launcher

Use Godot **4.7.2** and keep the working checkout at a stable location. With `godot` on PATH, run this once from the checkout:

```sh
./packaging/linux/install
```

The installer imports a fresh checkout, installs the scalable Otis icon, and registers **Requisition Denied** in the current user's Applications menu. It requires a writable checkout and uses the usual XDG user directory. The installer checks the version before importing and preserves the selected executable's invocation path. If `godot` resolves to an older Snap, leave that installation in place and select your Godot 4.7.2 binary explicitly:

```sh
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 ./packaging/linux/install
```

Run the installer again after moving the checkout or engine.

```sh
./packaging/linux/install --remove
```

Removal leaves the checkout and equipment checkpoint available. The terminal entry points remain available:

```sh
godot --path /path/to/requisition-denied
godot --path /path/to/requisition-denied res://scenes/facility.tscn
```

The first command opens the main menu. The second starts the Systems Test Chamber directly. **New Game** starts a fresh Chamber session. **Engineering Test Hall** starts the existing Facility beside the equipment bench. **Continue** opens the Hall using the last equipment checkpoint. **Settings** opens the same controls and mechanical settings available at the Facility terminal. Use **Save settings** to keep changes for the next session.

## Hall equipment bench

Use the main menu's direct Hall entry and face the bench on the west side. A service belt comes with a loaded Uni-Bolt holster, a loaded wrench holster, a utility pouch, and a long pouch with a hammer. Spare attachments, an inspection gauge, and a dense training block are loose on the work surface. The bench and floor are available for temporary placement.

1. Look at the belt, tap **E**, and choose **Pick up**. Open inventory with **T**. Bag View and the rotatable chassis open together. Click **Wear service belt**, or drag the belt from the hand slot onto the rail.
2. Drag the body of a pouch or holster across the belt to move it. A two-cell attachment occupies a continuous span. Valid targets highlight in green. An overlap or an incompatible destination highlights in red and leaves the contents and position intact.
3. Drag a loose attachment from the bag to the rail. Drag a mounted attachment onto the bag to remove it. Right-click an attachment for floor placement, orientation, or number-key assignment. Right-click the **Tool Belt** heading to take off the whole belt.
4. Drag items from the physical bag or the expandable **Item grid** into compatible attachments. Drag the tool icon out of an attachment to move that tool without moving its pouch. Right-click a tool for actions such as drawing it into the hand.
5. Right-click an attachment to assign a number. The number follows that attachment when moved. A fitting tool can go into the two-cell **Deep utility pouch** as well as its dedicated holster.

| Key | Bench default |
| --- | --- |
| 1 | Return active equipment and use bare hands |
| 2 | Uni-Bolt holster |
| 3 | Wrench holster |
| 4 | Long pouch with hammer |
| 5–9 | Available to configure |

Number keys use the physical number row. Press an occupied binding to draw or switch tools. Press an empty binding while holding a tool to put it into that exact attachment. If it will not fit, **DENIED** reports the reason and the tool stays in hand. To switch to another tool, the current tool must fit its return location or the accessible satchel. The satchel can still equip a tool explicitly through its context menu. The crane pendant remains accessible through normal world and satchel interactions. Connected crane, orbit and precision interactions retain their input priority. An assigned Uni-Bolt can still be retrieved while holding a workpiece in a supported grab.

### Checkpoint

Choose **Save equipment** beside the satchel heading. This replaces the previous checkpoint at `user://equipment_checkpoint.json`. Continue restores the worn belt or its physical location, the mounting cells and orientations, the contents of each attachment, bindings, carried equipment and the current held item for the supported catalog. That catalog covers bench items and the Chamber's original wrench and Uni-Bolt. Each Uni-Bolt keeps its own ammunition grades and counts, with fresh round serials for the new Facility session. Move other temporarily carried objects out of your storage before saving.

Continue starts a fresh Facility session beside the equipment bench with the approved Hall layout. RD-016 checkpoints remain readable. The new deep pouch appears in its usual bench location when loading one of those checkpoints. A missing or invalid checkpoint leaves the station's default equipment available.

## Acceptance checks

- From a cold checkout, install and open the game through the desktop menu. Confirm the Otis icon and application title, launch the Hall, and then try the direct terminal command.
- Wear the belt, press **2**, **3**, **4**, and **1** repeatedly. Assign the Uni-Bolt to **7**, clear **2**, and verify the HUD and tool changes.
- Drag the gauge from the physical bag into the utility pouch, then drag its icon back. Drag a loaded holster to the bag, move a pouch on the rail, and drag the holster into a free mount.
- Put the dense block into the satchel. Try to detach a loaded pouch into it, then detach it to a clear floor position. Retrieve and reinstall the same pouch.
- Hold a tool, detach its empty return holster and leave the satchel nearly full. Selecting a different tool should leave the held tool and target holster unchanged.
- Draw the Hall Uni-Bolt with **2**. Press **2** again to holster it. Try the empty wrench holster or shallow utility pouch with the Uni-Bolt in hand for a **DENIED** result, then try the assigned deep pouch.
- Equip the gauge from the satchel while the Hall Uni-Bolt is in hand. The Hall unit returns to its holster. If you also stored the Chamber Uni-Bolt, it remains a separately named item. Rotate the chassis with **Q/E** to inspect the equipped and stored models.
- Save with a reversed pouch, an active tool, and a rearranged binding. Relaunch and use **Continue**. Inspect the restored mount positions, tool origin, contents, and assignment.
- Retrieve and stow the crane pendant through the inventory and verify it disconnects on stow. Use the Uni-Bolt on a supported workpiece grab, then put the tool away with **1**.

## Baseline and deferred work

This branch starts from `main` at `2fe0089cff78fca52284205271a4b25a08299970` (RD-015C). [RD-015D / PR #20](https://github.com/TAM-Hiding/requisition-denied/pull/20) is the separate occupied-platform and character-contact dependency. Its reviewed implementation was `1ac79ff90d10aec20bc3fb01a98389b056dea8bc`. Its report found that a commanded 1.6 m lift raised the occupied 360 kg platform 0.171 m on the older baseline and 1.578 m with RD-015D. Camera-only pumping was not reproduced in its isolated fixture. It found no reason to retune heavy-beam inertia or crane dynamics. Use the #20 branch for occupied-platform acceptance until that dependency lands on `main`.

RD-016 leaves the crane and rigid-body calculations on `main` intact. The worn belt and its contents contribute to the actor's carried mass through the existing load interface. The simplified worn belt follows the chassis rig in exterior view and inventory inspection. It shows the mounting order and a representative tool for loaded attachments. The belt and attached pouches also have physical models for carrying and placement.

The wrench and hammer are physical equipment. Seized and broken fasteners, the balance interaction, general hammer strikes, bent-panel correction, and the auxiliary generator example are deferred. These can build on the active-tool identity and the existing fastening and mechanical-mount interfaces.

## RD-016B playtesting

The belt rail previews a complete arrangement when a drop would displace other attachments. Look for the proposed footprint and the destination labels of moved modules. Existing pouch order is preferred. If that order cannot fit, the solver searches for a deterministic alternative. A placement beyond the end of the rail or over the belt's total capacity is denied before any item moves.

The empty **Long utility pouch** fits either service wrench. Its previous internal length was 300 mm. The Chamber wrench is 350 mm long, and the Hall wrench needs clearance beyond its nominal 300 mm length. The revised pouch has a 366 mm usable length. The fit check continues to include the other dimensions, contents, and mass. Checkpoints are saved as version 2 and version 1 remains readable. A tight legacy satchel that relied on the old long pouch envelope may leave the loaded pouch, or the belt containing it, on a clear spot beside the bench. Continue reports the relocation.

The Hall tool is now **Uni-Bolt II™**, with a beveled cherry-red housing and the same fastening specifications as the Chamber tool. The Hall unit keeps its existing item ID and its own ammunition. Use **2** to draw that unit from the preconfigured belt and **4** to check the hammer grip. Press **C** to check the exterior camera, or open inventory and turn the chassis with **Q/E**. The equipment row compacts as the window narrows. The room label tracks Otis across the Hall threshold.

### Physical searching

Find the parts box, maintenance box, open bin, and loaded spares pouch on the personnel equipment bench's lower shelf.

1. Look at the **Maintenance box** and open the **E** menu. **Inspect** shows its condition, dimensions, gross mass, and rating. **Open Search** opens its physical interior. For a held or satchel-stored container, right-click it in inventory and choose **Open / search**.
2. Use **MMB** to orbit and **LMB** to move a visible item. Hold and move **RMB** to plow items aside. A loose cover plate obscures the gauge pack. Move the plate to see the gauge.
3. Use wheel down to raise a selected item until it clears the mouth. Release it or select **Retrieve lifted item**. A fitting tool goes to empty hands. Retrieval with occupied hands requires room in the satchel.
4. With a compatible item held, select **Put held item inside**. Close search with **Esc**, then carry, place, and reopen the same container. The records and gross mass travel with it.

World search uses the physical view. The satchel retains its item grid. Contents stay with the live container for the session. Saved checkpoints cover the registered equipment catalog. Return registered equipment from the demonstration containers and clear any demonstration-pouch binding before saving.

[Automatic displacement](equipment/rd-016b-displacement.webp) · [Uni-Bolt II™ and room/equipment HUD](equipment/rd-016b-uni-bolt-ii.webp) · [Hammer in first person](equipment/rd-016b-hammer-fps.webp) · [Hammer grip in chassis inspection](equipment/rd-016b-hammer-grip.webp) · [Maintenance box with obscured gauge](equipment/rd-016b-container.webp) · [Loaded pouch inspection](equipment/rd-016b-pouch.webp)
