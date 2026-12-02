# RD-016 equipment and application guide

[Main menu and Otis icon](equipment/main-menu.png) · [Modular belt inventory](equipment/belt-inventory.webp) · [Workshop and equipment HUD](equipment/equipment-hud.webp)

## Linux launcher

Use Godot **4.7.2** and keep the working checkout at a stable location. With `godot` on PATH, run this once from the checkout:

```sh
./packaging/linux/install
```

The installer imports a fresh checkout, installs the scalable Otis icon, and registers **Requisition Denied** in the current user's Applications menu. It requires a writable checkout and uses the usual XDG user directory. If your engine has a different name or lives outside PATH, set `GODOT_BIN` when running the installer. Run the installer again after moving the checkout or engine.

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

1. Look at the belt, tap **E**, and choose **Pick up**. Open the inventory with **T**, select **Tool Belt**, and select **Wear selected belt**. The belt can also be fitted from the satchel.
2. Select a mounting cell to inspect the occupant or pick the start of a new attachment. With a loose attachment in hand or in the satchel, choose its first cell and orientation and select **Install**. Holsters have one valid orientation. Utility pouches can be reversed.
3. To move a mounted pouch, choose **Detach → satchel** or **Detach → floor**. Reinstall it from the satchel or after picking it up. It keeps its contents. Taking off the whole belt preserves its attachments. A fully configured belt exceeds the satchel's volume rating, so put it down or remove attachments first.
4. To stock a mounted pouch, choose an item from **Hands** or **Satchel**, select the pouch, and choose **Store selected item in attachment**. Use the contents selector to equip a specific item. Holsters accept only the corresponding tool type.
5. Choose a number and **Assign** it to the selected attachment, or choose **Clear**. The number follows that attachment when reinstalled. Hotkeys retrieve the first compatible stored item in that attachment. An empty or detached attachment gives feedback and leaves the active tool in hand.

| Key | Bench default |
| --- | --- |
| 1 | Return active equipment and use bare hands |
| 2 | Uni-Bolt holster |
| 3 | Wrench holster |
| 4 | Long pouch with hammer |
| 5–9 | Available to configure |

Number keys use the physical number row. To switch, the current tool must fit its return location or the accessible satchel. The satchel can still equip a tool explicitly through its context menu. The crane pendant remains accessible through normal world and satchel interactions. Connected crane, orbit and precision interactions retain their input priority. An assigned Uni-Bolt can still be retrieved while holding a workpiece in a supported grab.

### Checkpoint

Choose **Save Hall equipment checkpoint** in the Tool Belt panel. This replaces the previous checkpoint at `user://equipment_checkpoint.json`. Continue restores the worn belt or its physical location, the mounting cells and orientations, the contents of each attachment, bindings, carried equipment and the current held item for the supported catalog. That catalog covers bench items and the Chamber's original wrench and Uni-Bolt. The Uni-Bolt keeps its ammunition grades and counts, with fresh round serials for the new Facility session. Move other temporarily carried objects out of your storage before saving.

The checkpoint does not include the world, player position, installed fasteners, loose stock, gantry state, or generated items. Continue starts beside the equipment bench with the approved Hall layout. A missing or invalid checkpoint leaves the station's default equipment available.

## Acceptance checks

- From a cold checkout, install and open the game through the desktop menu. Confirm the Otis icon and application title, launch the Hall, and then try the direct terminal command.
- Wear the belt, press **2**, **3**, **4**, and **1** repeatedly. Assign the Uni-Bolt to **7**, clear **2**, and verify the HUD and tool changes.
- Reinstall a loaded holster in a different free cell. Try overlapping a second attachment or reversing a keyed holster. Verify the correct rejection and unchanged contents.
- Put the dense block into the satchel. Try to detach a loaded pouch into it, then detach it to a clear floor position. Retrieve and reinstall the same pouch.
- Hold a tool, detach its empty return holster and leave the satchel nearly full. Selecting a different tool should leave the held tool and target holster unchanged.
- Save with a reversed pouch, an active tool, and a rearranged binding. Relaunch and use **Continue**. Inspect the restored mount positions, tool origin, contents, and assignment.
- Retrieve and stow the crane pendant through the inventory and verify it disconnects on stow. Use the Uni-Bolt on a supported workpiece grab, then put the tool away with **1**.

## Baseline and deferred work

This branch starts from `main` at `2fe0089cff78fca52284205271a4b25a08299970` (RD-015C). [RD-015D / PR #20](https://github.com/TAM-Hiding/requisition-denied/pull/20) is the separate occupied-platform and character-contact dependency. Its reviewed implementation was `1ac79ff90d10aec20bc3fb01a98389b056dea8bc`. Its report found that a commanded 1.6 m lift raised the occupied 360 kg platform 0.171 m on the older baseline and 1.578 m with RD-015D. Camera-only pumping was not reproduced in its isolated fixture. It found no reason to retune heavy-beam inertia or crane dynamics. Use the #20 branch for occupied-platform acceptance until that dependency lands on `main`.

RD-016 leaves the crane and rigid-body calculations on `main` intact. The worn belt and its contents contribute to the actor's carried mass through the existing load interface. The worn belt is represented in the inventory and HUD. Belt and attached-pouch geometry is visible when held or placed in the world.

The wrench and hammer are physical equipment. Seized and broken fasteners, the balance interaction, general hammer strikes, bent-panel correction, and the auxiliary generator example are deferred. These can build on the active-tool identity and the existing fastening and mechanical-mount interfaces.
