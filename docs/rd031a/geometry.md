# Measured rooms and routes

## Building a pair

Start in Plan, press **D** and drag between the two inside corners. Inspect **W**, **D** and clear height before accepting with **Enter**. With that room selected, scroll down to **Attach room**. A 6 × 6 m bay with the default freight door gives 2.4 × 3 m of clear passage. A new neighbouring room uses the selected wall face and its thickness. For already adjacent rooms, add a port on one side and pair it across the wall. Keep one record per opening.

Use **Move wall** to push an inside face out by a signed distance. A +100 mm edit in a 12 m shop beside a 6 m store makes the two widths 12.1 m and 5.9 m. Their opposite walls stay fixed. Check the preview, including the dependent features. Cancel with **Esc** if a pocket runs out of room. Redistribute the offending opening or unlink it before retrying.

Use the wall's own coordinates. Rotation carries these axes with the room.

| Feature | Reference |
| --- | --- |
| Room | Centre on the finished floor. Width follows X, depth follows Z. Height ends at the underside of the ceiling. |
| Wall | E faces +X, W faces −X, N faces −Z, S faces +Z. Offsets increase along +Z on E/W and +X on N/S. |
| Opening | Bottom centre halfway through the wall. Sill is measured above room A's floor. Local +Z points from A to B. |
| Floor and roof | Slab thickness extends below the floor and above clear height. For stacked rooms, allow for both slabs. |
| Item | Bottom centre in the room, with local yaw. Optional pitch and roll use Godot's Euler order. |
| Rail, partition, beam | Length along local X. Rail depth sets the section thickness. |
| Flight | Climb from −Z to +Z. Width runs along X, depth is horizontal run, height is rise. |
| Landing | Standing surface at base Y plus thickness. A 200 mm deck at +2.8 m meets a +3 m flight. |
| Straight duct | Clear width and height inside 40 mm skins. End centres at ±half depth along Z, halfway up the bore. |
| Bend | Equal width and depth. Mouths face −Z and +X. Rotate to place the outgoing arm. |

A wall vent cuts the actual boundary. Place a duct end on each vent mouth with equal clear dimensions and opposite normals. A free end inside a room discharges there. An unmatched end against a wall raises a warning. A vent above a door works when the framings do not intersect. An exterior window can have an empty B and still has a solid pane. Unpaired passable ports remain in the plan for later repair and prevent Play.

## Geometry and checks

The document stores metres, radians and stable IDs. A room's Y coordinate comes once from its named floor. Attachments, snap points, portal transforms and live collision use those same coordinates. The design reader limits a plan to 32 floors, 96 rooms, 384 links and 2,000 items. These are input bounds. Interactive performance depends on what is built.

Each shared wall region goes to one physical owner, selected by stable room ID. The generator subdivides that region around openings and preserves strips outside partial overlaps. When offset bays have intersecting wall skins, one solid panel fills the gap. Pairing still requires a face at the authored thickness, within 1 mm. A flush doorway has a separate threshold. An elevated doorway uses the supporting wall up to its sill. A denser slab pattern on screen is surface decoration.

The movement preview stages all adjoining faces together, preserving the world position of free items. Flush fixtures follow the changed wall. A perpendicular straight duct stretches at its wall end. Wall movement validates dependent apertures and room overlap before publishing. Snaps are regenerated from geometry after each edit. Port data includes a frame, owner, allowed mates, clear dimensions, approach and occupancy. Stair ends have separate upper and lower datums. Duct and stair matches are derived at coincident mouths. Free placement is also available.

Check 60 mm of framing at either jamb and above the head. Sliding leaves require a wall at least 90 mm thick and room on each side for travel of at least half the clear width plus 10 mm. Two 60 mm leaves retract into protected channels. Each sliding opening has one controller in Play. A body occupying the aperture prevents closure. An obstruction encountered while closing reverses the leaves. Glazing and moving leaves reject fasteners.

The stair uses visible treads and a continuous inclined walking collider with a short level finish. Minimum width is 0.8 m and maximum rise/run is 0.8. Check both ends of the upper edge for deck support. The rail has individual posts and three horizontal members with real gaps. Exposed-landing estimates sample up to 48 points per edge. Headroom checks sample 11 points along the centreline against selected fittings and the roof, warning below 1.8 m. These approximations can miss narrow or off-axis obstacles. Test the actual actor and load in Play.

## Development evidence

These independent checks ran under Godot 4.8 stable on Linux with Jolt at 60 Hz in isolated profiles. The geometry reviewer exercised a separate copy of the editor, session, file handling and five-room exchange. All actions below were automated. A human still needs to assess native editing feel, sight lines, aiming and final playability.

| Run | Procedure and result |
| --- | --- |
| Blank, 20 checks | Headless 1440 × 900 viewport events clicked Facility Builder from the title, dragged a 12 × 9 m room, attached a 6 × 6 m store and accepted the freight door. Ctrl+Z and Ctrl+Shift+Z preserved identities. Catalogue and plan clicks placed an Otis start. F6, F7, F6, F8 entered, saved, returned and resumed. A nudge blocked mismatched Continue. Undo restored the saved revision. Export excluded Test state and opening a truncated file preserved unsaved work and history. |
| Fresh recipient, 9 checks | A new profile opened the single two-room export, matched its normalized revision, moved the shared wall +100 mm and played the changed pair. The profile could not resume the author's Test. The source file stayed unchanged. |
| Five rooms, 19 checks | A separate clean profile opened a copy of Returns-Extended.rdplan, used Save As and moved the shop west wall outward 500 mm. The resulting 12.5 m shop exposed about 2.6 m of unguarded landing edge, as reported. All room, link and item IDs and surveyed item positions survived. Ctrl+S persisted the copy. F6 installed 14 equipment records, three sliding controllers and the five expected room readouts. Return left the source file unchanged. A scripted stacked layout then resolved the same plan click on each active floor and kept the intermediate void outside the runtime map. |

The review supplied file names to the dialog's selection signal. Save As, face movement, stacked fixture setup and level switching used editor calls. The other named menu, pointer and keyboard steps used viewport events. The five-room run passed on two successive development exports whose copied room IDs differed. Each run ended with zero orphan nodes. Earlier setup exposed an empty catalogue on an unfiltered search, fixed in the editor. The test harness also changed its float comparison to tolerate Godot's single-precision 2.4 m vector component.

## Repeatable physics suites

- `tests/fixtures/rd031a/geometry.gd` checks a quarter-turned store, shared edits, collision on both sides, withdrawn and replaced openings, one wall owner at an offset join, blocked and interrupted door closure, glazing and negative clearance. A 2.55 m sweep hit the jamb while a 2.30 m sweep passed. A 110 kg rigid test load, guided against rotation and driven by an impulse and force, stayed on the slab through the 2.4 m opening. Otis walked both ways and reached a 3.001 m landing. A scripted OP/01 launch and commands sent the actual probe through the vent, around the elbow and into the store. This is separate from evaluating hand carries or remote piloting.
- `tests/fixtures/rd031a/generation.gd` starts the integrated runtime from Dispatch in seeds 314 and 815. Scripted steering and the ordinary forward action take the same Otis through Inspection, up the flight, through the gallery and into both exchanges, returning to the gallery each time. The headless input adapter bypasses only cursor capture. At the first threshold, the stopped actor was 13.8 mm beyond the midpoint on one run and 25.0 mm before it on the other. Ownership stayed stable for five more physics ticks. The exact midpoint resolves to A. Both routes preserved the actor and remained mapped throughout.

The focused runs passed 81 geometry checks and 52 route checks. In earlier diagnostics the load stalled without sufficient drive and a wall test moved the wrong face. The initial route assertion also assumed braking always stopped on side A. The current checks measure the actual half occupied after braking. No player movement tuning changed for these tests.
