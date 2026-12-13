# Facility asset conventions

## Geometry and materials

- Author in metres, with +Y up. Assets use local -Z as forward. Wall kits use +Z toward the room and +X along the service run. The Engineering Test Hall uses its floor as y = 0 and personnel entry as z = 0.
- Put pivots at the physical mount or hinge. Keep the bench, valve, actor joint, and moving-machine anchor frames stable when replacing exterior geometry. Character covers attach inside the existing module scenes. Fit them around the marked sockets and leave clearance for the full joint sweep.
- Name scripts, scenes, materials and textures in snake case. Name meaningful scene nodes for the part they represent, such as `HoistHousing` or `ExtractServiceLight`. Store textures for imported assets beside the asset's editable source. Use suffixes `_albedo`, `_roughness`, and `_normal`. Mark albedo as sRGB and data maps as linear.
- Reuse the batches, brackets, pipe flanges, trays and rooted wall kits in `IndustrialKit`. Organize batches by part and shared finish within a bay so each bay can cull separately. Use geometry for silhouette, access openings, edges and service connections. Use tiled maps for close surface texture. The duct's procedural galvanized tile is world-mapped and mipmapped.
- Keep editable source geometry in the project. The RD-026 characters and Facility parts are authored in GDScript and use Godot primitives, generated meshes and finishes. For future imported meshes, retain the source alongside its GLB, apply metre scale and object transforms on export, and check tangents and normals on import. All new RD-026 assets use original geometry and procedural finishes. Operator-supplied images served as visual references.

| Material | Shared palette keys and use |
| --- | --- |
| Painted steel and equipment enamel | `graphite`, `teal`, `olive`, `ivory`, `cream` for dark framing and satin, colored housings |
| Bare and stainless steel | `machined`, `stainless` for pivots, handles and connections |
| Aluminum and galvanized steel | `aluminum` for Aurora hardware and `galvanized` for duct skin |
| Cast metal | `cast` for rougher bearing seats and pump housings |
| Concrete | `concrete`, `concrete_light`, and `concrete_sealed` for slab, wall and service patch |
| Rubber and polymer | `rubber` and `plastic` for seals, soles and dark instrument trim |
| Optical windows | `sky_lens` for the modeled, softly emissive instrument optic |
| Markings | `yellow`, `floor_yellow` and enamel placards with readable system IDs |

The palette sets color, roughness and metalness together. Match real-scale surfaces in metres. Apply any normal maps lightly enough to retain clean satin highlights at ordinary standing distance. Add wear at access lips, handles and paint contact edges. Put markings beside the fastener, access panel, or equipment they identify.

## Collision and inspection

- Fit simple box or cylinder proxies to substantial manufactured surfaces. Keep tray rails and rungs separate. Keep clearances between parallel runs and beneath suspended equipment.
- Use a shared static support for a contiguous service bay. Attach moving proxies to the same assembly as the rendered parts. The crane's cable query ignores its own moving structure and still tests surrounding steel.
- Check both a standing Otis sightline and a 75 mm probe path. Keep fixtures such as trays and ducts in the same world for both views. The test fixture in `tests/fixtures/rd026/benchmark.gd` checks the west service bay, bridge and trolley, and lowers OP/01 onto a real hook block to verify walking on its upper face.
- Separate user-operable switches and other functional objects from passive structure. Keep hardware such as small fasteners, finish details and nameplates visual. Compare loaded crane movement and recovery after collision changes.

## Renderer

Compatibility remains the default. The existing **Facility lighting** setting offers Shift, neutral Overcast, and Economy. Economy reduces shadow and lamp cost. A Forward+ launch adds restrained SSAO, bloom and a local service-light shadow in Shift or Overcast. Screen-space reflections, heavy post-processing, and high-resolution texture overrides were left out of the benchmark. The tiled finish and reflection setup are shared by both renderers.

From the project directory, use `godot --path . --rendering-method forward_plus` on a compatible device to try the higher-fidelity path. Use `godot --path . --headless --fixed-fps 60 --script tests/fixtures/rd026/benchmark.gd -- --check` for the collision audit. To rerun the camera path on a desktop, set `RD026_CAPTURE` to an existing output directory and run `godot --path . --resolution 820x720 --disable-vsync --script tests/fixtures/rd026/benchmark.gd`. The fixture reports elapsed frame timings and Godot renderer counters.
