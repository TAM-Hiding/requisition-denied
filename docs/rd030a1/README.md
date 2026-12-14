# RD-030A.1 · Which joints can the LF-01 follow?

[31-recipe matrix](matrix.md) · [24 OEM articles and shoulder brace](oem.md) · [Deposition and cold restart](deposition.md)

![A 75 mm LF-01 weld follows the diagonal into the lower left vertex of a bolted gusset](images/assembly.webp)

## Operator trial

Use a disposable profile on Godot 4.8 stable. From the project root run

```bash
XDG_DATA_HOME="$HOME/.local/share/rd030a1-trial" GODOT_BIN="$HOME/.local/bin/godot48" ./packaging/linux/launch
```

1. Dispense a 240 mm triangular gusset and a 750 mm plate. Lay the gusset flat on the plate and put a bolt near the square corner. Take the LF-01 handpiece within whip range. Aim from the open side of the hypotenuse.
2. Hold RMB for precision. Start about 72 mm from a sharp corner and guide the bead towards the vertex. Carry the cursor around the corner without releasing. Look for a stop at the vertex. Release before starting another edge. Inspect the mixed joint, stow the handpiece, save and restart with the same profile.
3. Stand a second gusset on a shelf against a torso pad. Try each exposed leg. Move the backing so only part of the leg touches. Travel should end at the last supported point. Try the reverse fit with a plate edge crossing the diagonal on a flat gusset.
4. For a rod or tube laid lengthwise on a flat, sight along the plate at a shallow angle. The actual contact line must be visible from the nozzle and eye. Circumferential paths and end rims remain unsupported.

## Findings

At `b7102cf` all three flat plate sizes passed the ordinary plate-on-plate trials. A plate could still fail in three distinct ways.

- The resolver discarded every non-box collision owner. A triangular gusset could supply neither an edge nor a backing face. Even an already bolted gusset failed the first tack.
- The broad surface of the RC-8 stopped at the central collision square. This discarded usable backing beyond the chord and let the artificial chord validate as an edge.
- A pitched and yawed 500 mm plate butt at exactly 4 mm failed acquisition while pair validation succeeded. The original clipping path had no allowance for conversion error at the gap boundary. Both paths now use the same half-space tests with 5 µm numerical tolerance. The rotated 4.0 mm pair passes and 4.1 mm fails.

The [profile builder](../../scripts/welding/weld_profile.gd) reads collision data in shape coordinates and caches topology per owner. Box corners and the two ordered rings produced by ScrapCatalog.add_prism define real perimeter and thickness edges. This assumes the catalog's extrusion convention. Arbitrary unordered hulls would need a different face extractor. Bounds only narrow the search. The [resolver](../../scripts/welding/weld_seam.gd) clips projected lines against the polygon and limits the original line to the allowed normal separation. Each retained section keeps its material owner, edge, face and local endpoints. A section cannot turn onto the next edge. Coplanar compound walls suppress internal splits.

The RC-8 uses the combined physical convex outline for its two flat faces. It contributes no straight rim edge. Solid rods supply an analytical longitudinal tangent. The tube supplies the supporting extreme of the outer collision section, combining tied vertices on a flat. Sector boundaries, bore walls, render triangles and circular rims never become independent welding paths. Round-to-round welding, curved traces and cap support on round stock remain outside this implementation. A steep view can leave even a valid axial contact hidden. Fixed flanges retain the existing mounting restrictions. Moving feet and manipulators remain outside this pass.

Only the resolver and profile builder change production behavior. The tool retains 45 mm acquisition, 125 mm retention, 50 mm/s maximum advance, 1.885 m reach, a 6.1 m whip and the 4 mm gap rule. Strength, appearance, audio, bolt behavior and save format are unchanged. Existing saves still undergo geometric validation, including rejection of contacts on non-material boundaries.

## Verification

Run `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh`. The final five commands run the catalog, OEM, boundary and two-process deposition fixtures. The [boundary fixture](../../tests/fixtures/rd030a1/geometry.gd) includes a rotated convex pair, a chamfer backing face, a clipped plate edge, empty polygon space, a square tube web split, a genuine bore lip, obstruction and separation.
