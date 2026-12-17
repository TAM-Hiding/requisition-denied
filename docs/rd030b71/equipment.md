# Building a machine loadout

Use **Equipment** at the scrap terminal. Each order delivers one physical article to the Engineering Test Hall. The structural, vehicle, robotics and Hall jig lists keep their original indices. **Hall Jigs → M** demonstrates a working installation with a real, loaded tool.

| Article | Width × height × length | Mass | Function |
|---|---|---:|---|
| ER-6 rail | 180 × 18 × 750 mm | 4.80 kg | Six 125 mm cells for existing detachable belt pouches and holsters |
| UD-1 dock | 180 × 20 × 445 mm | 2.25 kg | One 3 kg Uni-Bolt or Uni-Bolt II |
| SB-4 bin | 180 × 100 × 240 mm | 1.90 kg | Secured 164 × 84 × 224 mm interior, 4 kg maximum |
| MR-3 rack | 180 × 50 × 230 mm | 2.40 kg | 20 Standard, 20 Grade 8 and 20 MegaBolt rounds |
| Uni-Bolt II | 155 × 236 × 390 mm | 3.00 kg | Existing tool with 20 standard rounds |

## Fabrication

1. Place the flat, dark underside against stock. Leave the striped face clear. Bolt through the shell into the backing or weld along a supported edge. Check the orientation before fastening. Attached equipment is available only to the current machine. Proximity, loose cargo or a crane hook gives no storage access.
2. The UD-1 holds a tool with the handle behind the stripe and barrel pointing along the yellow chevron (local −Z). Its origin is 121 mm above the center of the pad. Allow space for the entire tool and a real approach from the handle side. The SB-4 accepts small articles that pass the existing dimensions, weight and packing rules. Otis can use **E → Open Search** from the accessible side of either container to store or retrieve items.
3. With Otis, pick up a free pouch or holster from the equipment bench. Use **E → Fit Attachment** on the ER-6. It picks the first clear run of cells. Larger pouches occupy two. **E → Remove Attachment** takes the last clip into an empty hand. The integrated thigh socket stays with Otis. An empty rail alone gives no tool slots.
4. Pilot from the controller or optic. Press **T** for the machine's loadout and a number to draw or stow with the selected arm. Shift plus two successive numbers swaps the session order. The arm must reach the opening and have adequate power. Keep the MR-3 within reach and on the same machine for **B** to draw matching rounds. Each round keeps its own serial. A UD-1 with a gun weighs 5.25 kg.
5. Exit, detach the dock and inspect it. Contents stay with the hardware, even after Save and Continue. Bin contents secured through the inventory interface move with the bin. Loose objects dropped into the open Hall H basket still move under ordinary physics.

## Implementation and limits

The rail uses WorkshopWearable cells and mount rules. The bin, rack and dock extend PhysicalContainer. Secured articles use InventoryContainer records and the original bodies, with collisions disabled during storage. The parked gun displays its real mesh parts. The stored tool and clipped fabric do not add independent collision bodies. The mounting shells retain their physical dimensions and carry the extra load. Inventory access checks openings and clearance. Positioning a clip or tool next to moving machinery still needs care.

Changes update the uncombined member mass, solver mass and center of mass. The dock tracks its tool offset and the rail tracks each loaded clip. Packed contents use the bin or clip center. The inertia tensor remains the engine's compound approximation. Rounds retain the existing game's zero incremental mass convention. MR-3 has a fixed casing mass and finite serial-numbered stock.

World records use the existing ownership, attachment, ammunition and fastening formats. Loading validates gross weights, slot occupancy and round uniqueness. No player equipment is copied to a machine. The rack is an ammunition supply only. When one runs out, fit a fresh rack or switch to another compatible supply.

## Regression

Run `tests/fixtures/rd030b71/modules.gd` with Godot 4.8 at fixed 60 FPS after project import. The fixture orders the five articles through the terminal, stages their poses, installs physical fasteners, welds a loaded bin to a plate, checks Otis access from both sides, attaches a bench pouch and verifies the split masses. It checks crane and solver center agreement, finite round transfer, a rejected duplicate serial, and restoration of both connected and detached hardware into fresh facilities. These are headless transaction tests. The carrier fixture exercises the pilot controls.
