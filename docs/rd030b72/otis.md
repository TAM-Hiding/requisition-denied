# Otis in a remote view

On parent 8fb6db72, starting a pilot called `rig.show()` once. The next
Wayfarer update saw a non-current player exterior camera and reapplied the
first-person rule. After ten frames the original character contributed zero
visible mesh instances in both onboard and chase views. Both cameras already
excluded the first-person hand layer. Changing the mask alone would have
left the entire rig hidden.

The rig now tests the current machine camera each frame, alongside the existing
probe, aim and grip cases. Both machine views use the same camera. The normal
exterior display follows the original right-hand grip and moves the first-person
source meshes onto the excluded layer. The prone pose already places the
source at that grip. Restoring the player camera uses the existing layer
cleanup. Otis keeps his original CharacterBody3D, load, gravity, platform
motion and move_and_slide throughout. No stored player transform or extra
collision response is needed.

## Reproduction

Run the existing 4.8 binary with `--headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/otis.gd`.
The fixture wears the loaded issue belt and stages Otis just above the floor
ahead of stock walker 12. It starts the pilot via the pilot API, presents
each side by rotating Otis, and uses viewport keys for C, T, Escape, reverse
and forward. It measures layer-visible rig parts, frustum inclusion and the
first collision between the optical near plane and the upper torso. It
checks the inventory close, contact displacement, return camera, instance
ID and held tool through focus loss, a broken optic and loss of charge.
A separate moving deck exercise tests transport on an AnimatableBody3D.
This is a controlled physics test, separate from the Hall M operator route.

For native captures set `OTIS_CAPTURE` to an existing output directory and
omit `--headless`. Inspect all four PNGs for visible head, clothing, tools,
correct occlusion and absence of eye-camera arms. A headless ray test cannot
establish final pixels.

## Equipment geometry

MachineSkin batches and caches the formed panels, webbing and metal hardware
by finish. The original adjustable shoulder path carries a sliding buckle.
The boot, gussets, bound flap and pocket follow the same fullness deformation.
The wrench passes between open ears. The right receiver has paired keepers.
The UD-1 has grip guides and a magazine saddle above the existing bolt plate.
The raised trim is cosmetic. The dock still collides and accepts fastening at
the original base, and the four corner marks and rear mounting line are clear.
The worn representations retain their socket poses. Loose bench packing
envelopes, storage limits, masses and tool meshes are unchanged.

Godot triangle and surface counts with the default issued hammer, wrench and
cherry-red Uni-Bolt II stowed follow. Surface counts are a submission estimate
before batching, culling, shadows and extra passes. No GPU timing is implied.

| Part | Parent triangles | Candidate triangles | Parent surfaces | Candidate surfaces |
| --- | ---: | ---: | ---: | ---: |
| Satchel and strap | 216 | 2,100 | 18 | 20 |
| Thigh socket with tool | 280 | 580 | 19 | 22 |
| Loaded belt | 624 | 2,796 | 32 | 26 |
| Total worn | 1,120 | 5,476 | 69 | 68 |
| Empty UD-1, separate | 132 | 852 | 11 | 15 |

The offline sheets use exported Godot triangles, base material colors and
matching orthographic views rendered in Blender 4.3.2 Cycles. The loaded
view uses the full shell scale. The empty view removes the three tools
and allows the satchel to settle. Textures, game lighting, UI and depth
against the hall are outside this comparison. The motion samples use the
actual rig pose tracks at selected instants, including a 40% scramble.

Triangle intersection checks on these samples found no satchel shell or
stowed Uni-Bolt penetration into the limbs. The right pouch and hammer
overlap the upper thigh, including at rest. Deep crouch and scramble also
intersect the left wrench and pouch with the raised thigh. At the scramble
sample the webbing crosses the hip plates. Socket flanges and grasping fingers
intersect their mating surfaces. The attachments stay rigid, so inspect the
full cycles in motion, especially with a loaded belt. These samples do not
certify continuous clearance.
