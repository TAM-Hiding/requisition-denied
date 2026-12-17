# T inventory on a piloted machine

On parent `8fb6db72`, the K player test passed all 13 checks, including its explicit expectation that T would leave the stock inventory inactive. That path only rendered a text sheet. The updated test opens the existing `InteractionUI.inventory` instance, checks its empty machine layout, and closes it with Esc while retaining pilot control.

## Operator checks

1. Enter pilot and press **T**. The controller serial identifies the assembly. Verify the active hand, other arms, mounted slots, rail attachments and remaining rounds per grade. An empty rail supplies no slots. With no storage, T still shows the hands.
2. Click an item to inspect its identity, condition, size and mass. A Uni-Bolt also shows grade, magazine, recovered reserve and mode. Drag the **item** onto another compatible module to move it. Drag a **heading** onto another heading to exchange hotkeys while leaving both contents in place.
3. **1** stows the selected equipped gun. **2–6** select the first five installed slots. Use two **Shift+number** presses to exchange assignments. Additional modules appear under **T** and can exchange places with a numbered slot. The hotbar highlights a drawn tool's assigned key while that socket remains empty and available.
4. Drag from a dock to the active hand to draw, or drag back to a specific empty dock. An occupied arm retains its load. Close T and use **Tab** to change arms. A Uni-Bolt stored as cargo in a sufficiently large pouch can move to a UD-1 via T. Equipping uses the dedicated socket or a direct world pickup. Ordinary cargo still uses physical arm reach.
5. Close with **T**, **Esc** or the close button. Control stays on the machine. Exit pilot separately to return to Otis. Equipment order is per pilot session. Installed containers and their actual contents follow the physical articles across a save. Ending control releases the hand lock in place, including when no socket is available.

## Ownership and input

`InventoryScreen` shares the full-screen panel, grid, item tiles, glyphs, previews, inspection and feedback. Its mounted provider replaces the bag, silhouette and belt controls. The HUD uses the same `EquipmentDiagnostics` hotbar cells as Otis. The inventory consumes key events ahead of optics and passes pointer events through to the stock controls. Opening suspends drive and tool input. Closing the machine screen leaves Otis disabled until optics releases him.

`mounted_provider.gd` reads the current machine and `MountedLoadout` order, including installed wearable clips. It stores no new item records. Each drag carries the actual body, original module and view revision. The provider checks controller, power, optic, topology, arm, slots and ownership again at release. Changes invalidate the drag. A fastening topology change elsewhere in the world can also cancel a drag conservatively. A direct transfer uses the destination's normal `InventoryContainer.admission` checks, commits the remove and insert without yielding, then emits both change signals. Draw and stow go through the same loadout functions as the hotkeys.

## Evidence

Godot 4.8 headless, fixed frame rate, using real viewport mouse events and Godot GUI drag callbacks. The rail stress case populates an ER-6 with six test articles made by the equipment bench and stages a gauge in the last pouch. The carrier test separately exercises fitting the detached loaded dock to a second machine.

| Fixture | Checks |
| --- | ---: |
| `rd030b72/inventory.gd` at 30, 60 and 120 FPS | 49 per run |
| `rd030b71/player.gd` at 60 FPS | 15 |
| `validate_inventory.gd` | 62 |
| `validate_equipment_interaction.gd` | 36 |
| `validate_workshop_equipment.gd` | 57 |
| `validate_bag_opening.gd` | 75 |

The inventory trial covers an empty and loaded socket, two identical modules, a full destination, an occupied hand, explicit hand drag in both directions, shortcut ordering, access beyond key 6, camera failure and power loss at release, detachment during drag, stale callback rejection, and reopening the same screen as Otis. These checks exercise the UI tree and event routing. Native visual layout and operator feel still require playtesting.
