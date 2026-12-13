# Uni-Bolt face seating

Aim through the primary workpiece into its backing. A valid first bolt can draw a loose planar face up to 7.5 mm and correct up to 2.5° of angular mismatch. **SEATED** appears with the usual installation or anchor clunk. A blocked correction returns **SEATING BLOCKED**, preserving the magazine, the workpiece pose and a current placement grip.

The drill locates the exit face of the first material and the entry face of the backing. Flat box and convex faces and cylindrical end caps qualify. Curved sides and deliberately angled joints retain their orientation. The original checks for range, shank length, compatible materials, occupied head positions and load capacity run before seating. The existing 25 mm contact-proximity rule still applies to a valid uncorrected joint.

The clamped piece is the independently held one or, when both are loose, the lighter one. The correction moves about the pierced face, retaining 0.20 mm of separation for solver clearance. A 25 mm limit on motion at the outermost edge prevents a small angular correction from swinging a long member through the workshop. Released parts that already belong to rigid islands, crane-suspended loads, installed machine components and fixed supports keep their existing pose. A second bolt on the same island adds strength at its own bore without applying another correction.

The installer checks the workpiece's individual colliders along the translation and rotation path. An inflated midpoint sweep protects against thin obstacles as the part turns, followed by a sweep and overlap checks of the real geometry against the backing's compound. For translation or yaw on a horizontal slab, the clearance query can omit a single-box support only after showing that its entire top stays below the entire workpiece throughout the move. After a successful correction it repeats the original ray and verifies the same two endpoints before releasing a held workpiece. World restore rebuilds persisted connections directly.

## Measured behavior

| Scenario | Measurement |
| --- | --- |
| RD-022A baseline, two 40 mm plates | 6.0122 mm and 2.0000° before and after installation |
| RD-022B, heavier movable backing | 0.1998 mm and 0.0000° after installation |
| RD-022B, fixed backing | 0.2000 mm and 0.0000° after installation |
| Four additional bolts | Both poses retained through four distinct bores |
| Deliberate 8° joint | Accepted at its original orientation |
| Thin obstacle beyond the bore | Installation rejected, original pose and available round retained |
| Previously assembled plate islands | Joined without repositioning either established island |
| Historic disk checkpoint | A genuine RD-022A Grade 8 joint retained 6.00553 mm and 2.00000° after loading in RD-022B |

The Stage II dual-battery speed trial also exposed an existing intersection outside the bore. The centered battery flange entered the seat base by 2.75 mm before the bolt was fired. The regression now verifies that this placement is rejected without moving the battery or consuming the round. Placing the pack 10 mm farther aft clears the seat while keeping the flange on the same deck.

The fixed-step seating regression checks both movable-primary and movable-backing cases, protected anchors, original shank and material restrictions, and no unintended post-install acceleration. The tool interaction suite exercises the held, query-only preview through normal equip, aim, fire and ownership transfer. One iteration starts with a 6 mm gap and checks the new seated pose. The other fifteen retain their original 8 mm spacing. The paired screenshots below use a close inspection camera in the hall and the production flat-plate recipes.

| Before installation | After the Grade 8 bolt |
| --- | --- |
| ![Two workshop plates with a visible wedge-shaped gap](seating/before.webp) | ![Same plates seated parallel at the original bore](seating/after.webp) |

Run the normal regressions with `tests/validate_fastener_seating.gd` and `tests/validate_universal_fastening.gd`. To reproduce the historical comparison, run these separately with the same temporary output path. The fixture script path must refer to the current checkout in both commands.

```sh
godot --headless --fixed-fps 60 --path /path/to/rd022a --script /path/to/current/tests/fixtures/rd022b/seating_checkpoint.gd -- write /tmp/historic-joint.json
godot --headless --fixed-fps 60 --path /path/to/current --script /path/to/current/tests/fixtures/rd022b/seating_checkpoint.gd -- read /tmp/historic-joint.json
```

On the reference chassis, fit a second Stage II battery **10 mm aft of the rear plate center**. A centered pack gives the Uni-Bolt a clear bore through the deck, but its mounting flange overlaps the OS-1 seat base. Jolt measured 2.751 mm of penetration into that other compound member before the first seating step. Moving the same pack aft leaves 7.25 mm between flanges, with the battery base still wholly on the rear plate. The speed regression checks rejection of the centered pack, then installs it in the clear location and drives using both batteries.
