# Precision handling from moving surfaces

## Reproduction and correction

On `70bcb68`, an Otis aim ray followed by a precision grab worked on all nine mounting cartridges and failed on all 29 moving bodies. Each LD-3 had four failing surfaces. The reported 69.00 kg was accurate. The clearance solver first looked up a child named `CollisionShape3D`, which the generated moving parts did not have. The earlier ski trial always grabbed the cartridge.

The solver now collects enabled collision owners on each rigid island, chooses the first enabled collider on the grabbed island for its reference and retains every supported shape at its own offset for clearance checks. Empty or unsupported geometry still fails. Initial recovery excludes the other islands of the same lifted body. During translation, partner shape sweeps catch obstacles even when the selected body can move the full distance and all final positions would be clear. Partner contact can conservatively shorten the whole translation step.

The live drag check also accounts for the other islands when available force changes. Suspended lifts and supported drags retain their existing capacity thresholds. Handling a bearing does not authorize fastening to it.

## Hall checks

With the nominal chassis, dispense a loose LD-3. Approach a clear side, aim at the shin, hold G, lift, rotate with middle mouse and lower it before releasing. Repeat from the foot and cartridge. Try both handed variants. Unload gear if the remaining lift capacity is below the displayed assembly mass.

Bolt a flat bar to an LS-2 sole and lift by the protruding bar. Move the opposite end against a shelf and check that the whole chain stops. A 750 mm plate on an LD-3 exceeds the normal lift capacity and should remain floor-supported.

## Headless evidence

Run from an imported checkout with Godot 4.8 stable.

```sh
"${GODOT_BIN:-godot48}" --headless --fixed-fps 60 --script tests/fixtures/rd030b1/pickup.gd
```

The fixture stages stock, places the eye for each ray and invokes the regular placement methods. All 38 individual targets across nine recipes lifted, translated, rotated and released. Both LD-3 variants also settled on the floor for 90 ticks, then rose 335 mm in 30 ticks when lifted by the upper link. A 26.89 kg leg and bolted runner lifted from the runner. A 10 mm obstacle blocked the far cartridge during a 400 mm sweep. A separate obstruction blocked confirmation until removed. A 114.57 kg plate and leg dragged with live joints and released after the available force was reduced. The fixture passed 424 checks. Manual aiming and mouse feel require native playtesting.
