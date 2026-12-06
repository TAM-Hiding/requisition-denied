# Facility infrastructure

The Engineering Test Hall's west service bay is the reference installation. Stand beside the personnel bench and look toward the mill. A flanged coolant header feeds a motor-driven bypass pump. The motor sits on a bolted shelf. Three enclosures feed a cable tray above it. The pipes and tray stand clear of the portal columns, and the headers turn into the shell near the end of the run. Across the room, a second riser passes above the stair. The large stationary extractor on the far mezzanine gives the room a landmark visible from the personnel door.

The Systems Test Chamber uses the same wall brackets, cable tray, conduit elbows, disconnect, grilles and enamel signage on a smaller scale. Existing functional terminal and machinery identities remain with their gameplay components.

## Constructing a wall bay

Create an `IndustrialKit` under the relevant architectural node. Its origin is the finished wall surface. Local **+Y** is up, **+Z** projects into the room, and **+X** runs to the right when facing the wall. Distances are metres. The two Hall side walls use opposite quarter-turns around Y. Call `finish()` after placing the parts.

| Component | Placement convention | Typical finish |
| --- | --- | --- |
| Straight and bent pipe | Specify centerline points, outside radius and elbow setback. `route` trims the adjoining straights and samples the bend. | Teal painted supply, machined return or ivory overhead main |
| Flange and valve | Set the flange normal parallel to the pipe. The isolation valve straddles an X-axis pipe and presents its wheel on +Z. | Machined faces, rubber gasket, cast body and red handwheel |
| Structural bracket | Place its backplate at the high wall. Set reach to the outside support edge. | Graphite mount and slate angle stock |
| Cable ladder | Give the two X endpoints, elevation and centerline stand-off. Rungs, cables and braced supports follow the run. | Slate rails, machined crossmembers and rubber cable |
| Motor and pump | Set the shaft center. Local X runs from fan cover through the guarded coupling into the pump casing. The underside seats on the wall shelf. | Ribbed teal motor, yellow guard, cast pump |
| Panelboard or disconnect | Place the rear of the enclosure at the wall and supply its face width and height. Hinges, latches or switch handles face +Z. | Graphite reveal, teal or olive enamel |
| Ventilation grille | Specify the face center, width and height. Slats sit over a dark panel inside the rim. | Slate or teal |
| Axial extractor | Specify the shaft center and impeller radius. Seven pitched blades sit inside a bolted octagonal intake with four guard struts and a motor hub. | Graphite throat, slate casing, cream powder-coated vanes and a cast boss |
| Enamel sign | Set the plate center and dimensions. An optional identifier occupies the left tab. Font size is fitted to the available face. | Ivory field, dark lettering, teal tab and steel fixings |
| Floor legend | Set the text baseline width and cap height. A −90° rotation about X lays the letters on the slab. | Muted safety yellow |

## Rendering and gameplay

Each named bay owns a set of `MultiMeshInstance3D` batches grouped by primitive and material. Repeated hardware shares meshes and the Facility palette. The renderer drops rivets and thin gaskets after 11 m, narrow conduits after 17 m, ladder rungs after 18 m and individual grille slats after 19 m. The extent of each batch stays within its installed wall bay. Major pipe runs, cabinets, grille surrounds and the far extractor keep their silhouettes at all distances. Small conduit uses eight sides and open ends inside fittings. Fixed lettering uses the same mounted datum as its backing. These nodes have no physics processing, collision layers, inventory entries or saved identities. Working doors, tools, maintenance hardware, shelves and the crane retain their original physics bodies. Floor-level decoration is confined to surfaces or existing equipment faces. Keep new pipe runs and supports above normal access and outside the crane's working envelope.

Module definitions live in `scripts/rendering/industrial_kit.gd`. The six installed assemblies are in `scripts/rendering/industrial_scenery.gd`. Room and storage signs reuse the same components from `scripts/world/engineering_test_hall.gd`.
