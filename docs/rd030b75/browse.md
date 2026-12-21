# OEM Parts at the development and Hall kiosks

## Diagnosis

On parent `08e93c3`, the turntable constructed a temporary part outside the scene tree, copied its meshes and released it. The Wayfarer arm and leg scenes built the shell meshes on entry to the tree. The turntable saw only the flange and trim. A nonempty preview was therefore an inadequate check.

| Product, each side | Visible meshes on parent | Visible meshes now | Installed view |
|---|---:|---:|---|
| AW-2 Wayfarer arm | 3 | 32 | +Y outboard, +Z forward |
| LW-1 Scout leg | 4 | 27 | +Y down, +Z forward |
| LW-2 Wayfarer leg | 4 | 27 | +Y down, +Z forward |
| LW-3 Shop leg | 4 | 27 | +Y down, +Z forward |
| LW-2H Wayfarer Sprint leg | — | 27 | +Y down, +Z forward |

A single geometry builder now runs once per shell, including off-tree previews. The camera fits individual projected mesh bounds and resizes with the preview control. Assemblies retain their own transforms. The catalog keeps original recipe keys, model names and order. Filters carry the original catalog index through selection, activation and delivery. Individual limb views rotate to the installed pose. Delivery still uses the ordinary loose-stock pose. Equipment previews use the physical stock decoration and the same Uni-Bolt II visual builder as the live tool without loading a magazine or spending serials.

## Playtest

1. At the Hall kiosk select **OEM Parts → Arms**. Compare AW-2-L and AW-2-R, drag each model to inspect the fingers and plate, then deliver one. Confirm the selected side in the receipt and at the pad.
2. Select **Legs**. Compare LW-2-L and LW-2-R with the Scout and Shop versions. Check the toes face forward and the outer covers switch sides. Deliver one.
3. Switch to **All**, **Jigs** and **Equipment**. Confirm the prototype list and Uni-Bolt II remain distinct from individual OEM orders. Esc exits.

## Automated evidence

Godot 4.8 stable, headless at 60 Hz on the development checkout. The B.7.5 fixture passed 322 checks and the existing RD-030A catalog test passed 138. The former selected 31 structural, 14 vehicle, 5 equipment, 15 Hall jig, 12 prototype and 34 individual OEM rows. It sent pointer clicks to the Hall screen viewport for the OEM tab, part filters, on-screen rows and all 34 delivery buttons. It used list signals for off-screen rows and other catalogs. It verified the recipe, handedness and display name of each delivered article and compared the transforms and mesh bounds of all visible Wayfarer shell pieces at the mounted orientation. It removed each test delivery before continuing. The fixture does not walk Otis to the kiosk or commission every prototype.

Run `tests/fixtures/rd030b75/browse.gd` as a Godot script in an imported checkout with an isolated user data directory. Optionally set `OEM_CAPTURE` to an existing writable directory. With a rendering display, it exports the terminal viewport as PNGs. Headless runs export measured control text and rectangles, preview camera, transforms, triangles and colors as JSON. The offline contact sheet uses these measurements with approximate typography, sorting and lighting. Native kiosk readability, pointer feel and on-screen shading remain for playtest.
