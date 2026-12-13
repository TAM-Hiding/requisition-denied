# RD-026A · Six manufacturing benchmarks

**Operator review checkpoint** · Godot 4.7.2 · baseline `8681969`

Start with the pump and valve. Their cooling passages, flange joints and rounded transitions show what the profile geometry can do. Compare the workbench and cabinet for a second question. Do the folded parts look convincing with less detail and flatter paint?

![Six finished models isolated under the same studio lights](overview.webp)

## Inspection plates

Each **four-view plate** shows neutral clay and clean material across the top, then finished material and the installed Hall asset below. Each panel is a 1280 × 960 Godot capture. The **Hall pairs** use identical cameras with the prior build on the left. Open a plate at full size to inspect an edge or read a tag.

| Asset | Studio and Hall | Matched comparison | Construction to check |
| --- | --- | --- | --- |
| P-2 motor and pump | [Four views](pump.webp) | [Before and after](pump-pair.webp) | Flared end bell, cooling fins, swept guard with open slots, casing ribs, paired port faces and a separate motor on its original pivot |
| VM-27 knee mill | [Four views](mill.webp) | [Before and after](mill-pair.webp) | Drafted column, undercut T-slots, telescoping quill, fluted cutter, cable gland and dished handwheels |
| Stores cabinet | [Four views](cabinet.webp) | [Before and after](cabinet-pair.webp) | Pressed leaves, folded louvres, recessed paddle latches, hinge barrels, interior rods and shelf edges |
| WB/01 workbench | [Four views](bench.webp) | [Before and after](bench-pair.webp) | Returned channels, pierced gussets, levelling feet, replaceable pad and clamping lip with a 1.5 m rule |
| V-02 isolation valve | [Four views](valve.webp) | [Before and after](valve-pair.webp) | Open bores, studded weld necks, gasket lands, gland, screw and tapered wheel spokes |
| E02 floor and wall | [Four views](section.webp) | [Before and after](section-pair.webp) | Precast returns, sloped sill, formed intake, open grille, witness marks and a flush bar drain |

![Installed models under the accepted Shift lighting](hall.webp)

[Probe-scale comparisons](probe.webp) show the motor above and the E02 sill below. The inspection cameras use OP/01-scale clearances. These are fixed views, independent of the flight controller. The plate lettering and fins stay distinct at close range. The grate and fastener slots remain readable on the shallow approach. The adjacent older wall treatment still shows its repeated mottling.

## What to try in the Hall

1. Use Shift lighting in the approved layout. Approach the mill from the aisle, look up at P-2 and V-02, then compare the cabinet with a neighboring older one. Open both leaves and inspect the latch side from inside.
2. Lay flat stock on WB/01. The rule has 10 mm intervals and disappears if the editor changes the bench width. The work surface stays at the original 940 mm datum.
3. Inspect the E02 filter at standing height, then bring OP/01 down along the sill to the slotted fasteners. Move sideways and check for shimmer or a recurring pattern. Try Economy for comparison.
4. Decide whether the silhouettes, paint, bare edges and surface scale should carry over to other assets. The work stops at these examples. Nearby machinery, other bays, accepted characters, environmental lighting and flight code retain their earlier treatment.

## Authoring method

The geometric references inform manufacturing proportions and readability. All models and markings are original. No external art, paid content or additional tools are needed for play.

- [Formed geometry](../../../scripts/visual/formed.gd) builds metric pressings, profile turns, bores, tube paths and polygon sections. The profiles carry analytic normals around fillets and retain separate normals across abrupt section changes. Local UVs and tangents move with each part. UV seams and sharp corners split vertices where needed.
- Editable part definitions live in [pump](../../../scripts/visual/benchmark_pump.gd), [mill](../../../scripts/visual/benchmark_mill.gd), [furniture](../../../scripts/visual/benchmark_furniture.gd), [valve](../../../scripts/visual/benchmark_valve.gd) and [E02](../../../scripts/visual/benchmark_section.gd). The cabinet and workbench variants use the two existing layout IDs. The mill is the single mill model in the approved layout. A newly placed mill also uses this model.
- The [offline builder](../../../tools/materials/bake_formed.gd) packs nine indexed meshes, keeping leaves and the vibrating motor independent. Each part gets a short-range contact tint from 32 cosine-weighted samples per eligible vertex out to 65 mm. Broad triangles skip this bake to avoid shading across a full shelf or slab. Runtime resolves named surface slots through the [shared palette](../../../scripts/rendering/facility_palette.gd). Small ink and wear layers remain editable geometry or type.
- Formed finishes omit the older repeating albedo. Shared filtered normal and roughness maps provide subtle relief. Enamel uses 0.18 normal scale, other mapped finishes 0.32. Each E02 pour varies the angle of its 1.2 m grain and interpolates broad tones on a 10 × 10 grid. Scuffs concentrate at catches, guides and low service edges. Economy drops the detail samples. The clean pass removes the maps, vertex tint, separate wear layers and lettering. Painted component colors and modeled instruments remain.
- The [review fixture](../../../tests/fixtures/rd026a/asset_review.gd) copies visible geometry from the loaded Hall for studio views. It uses neutral lights and 4× MSAA in the isolated stage. The installed views use the existing game profile. The plates only arrange the captures.

## Resources

Counts include the visible mesh layers in each installed group, including modeled markings. Label glyphs and the surrounding Hall are excluded. Surface counts are material batches before shadow passes. File sizes cover compressed geometry resources only.

| Asset | Triangles | Indexed vertices | Surfaces | 3D labels | Packed KiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| P-2 | 22,484 | 26,022 | 13 | 3 | 348.2 |
| VM-27 | 21,788 | 21,642 | 15 | 0 | 321.0 |
| Cabinet | 21,048 | 17,224 | 21 | 8 | 252.3 |
| Workbench | 15,720 | 14,858 | 9 | 2 | 201.3 |
| V-02 | 15,830 | 15,095 | 9 | 1 | 222.1 |
| E02 | 11,720 | 12,224 | 16 | 5 | 147.0 |
| **Total** | **108,590** | **107,065** | **83** | **19** | **1,492.0** |

The same 42-frame Hall sweep ran sequentially on both revisions in Compatibility at 960 × 540 on Mesa llvmpipe. The view passes the west machines. The six models are never all visible together. These are software timings. Forward+ and native RTX 3060 performance remain unmeasured for this checkpoint.

| Build | Mode | Mean ms | FPS | Draw calls | Primitives | Texture MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 8681969 | Shift | 129.74 | 7.71 | 611 | 62,178 | 27.03 |
| Benchmark | Shift | 143.60 | 6.96 | 631 | 121,862 | 30.20 |
| 8681969 | Economy | 67.73 | 14.76 | 420 | 62,201 | 27.03 |
| Benchmark | Economy | 73.56 | 13.59 | 438 | 121,884 | 30.20 |

Mean frame time rose 10.7% in Shift and 8.6% in Economy. Inspect native performance before repeating these densities across the Hall.

## Verification and limits

- 691 targeted headless checks passed. This includes 139 mesh, material, hinge and fit checks, 246 layout checks, 57 workshop equipment checks, 34 world machinery checks, 55 maintenance checks, 133 facility art checks, 12 Hall collision and traversal checks and 15 OP/01 checks across separate save and restore processes. The candidate capture run passed 33 checks and the baseline capture run passed nine.
- The ordered shape summaries for the west wall (159), envelope (166) and equipment layout (196) matched the baseline for shape class, dimensions, global pose, enabled state, layer and mask. The hinge test exercised opening to ±115° and closing. The rule hid during selection and resizing. No new interactive controls or collision on decorative fasteners were introduced.
- Independent visual review identified the pump and valve as the strongest benchmarks. It caught a floor patch and an interpolated shelf diagonal in the first contact bake. Restricting contact tint to short triangles resolved both in the follow-up views. The neighboring older objects remain uneven in fidelity. Operator acceptance is open.
- Some short headless processes warned of retained objects at exit. A verbose diagnostic showed WAV streams and their playbacks. The targeted checks reported no script errors. This was not a full-suite run. Earlier inventory and fixed-surface catalog failures and the reported malformed-fastener save issue remain outside this pass.

## Reproduce

Run from the project root. The bake is only needed after changing the authored profiles. Use a graphical display for the capture and timing commands.

```sh
godot --headless --editor --path . --quit
godot --headless --script tools/materials/bake_formed.gd
godot --headless --fixed-fps 60 --script tests/fixtures/rd026a/asset_review.gd -- --check
mkdir -p /tmp/rd026a-review
RD026_CAPTURE=/tmp/rd026a-review godot --audio-driver Dummy --disable-vsync \
  --resolution 1280x960 --script tests/fixtures/rd026a/asset_review.gd
godot --audio-driver Dummy --disable-vsync --resolution 960x540 \
  --script tests/fixtures/rd026/benchmark.gd
```

For baseline images copy only the review fixture to the same path on a separate imported `8681969` checkout and append `-- --baseline` to the capture command. For one current model append `-- pump`, `-- mill`, `-- cabinet`, `-- bench`, `-- valve` or `-- section`.
