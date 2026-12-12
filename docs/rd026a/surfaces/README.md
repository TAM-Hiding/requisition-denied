# Architectural finish review

**Left** shows the accepted asset checkpoint at `1ff4d7a`. **Right** shows the material correction. Both use Godot 4.7.2 Compatibility, the existing Shift lighting, fixed cameras and the same 1280 × 800 viewport. Each surface plate pairs a standing view at 1.65 m above the floor with an OP/01-scale inspection below it. The close views use fixed cameras at the surface, independent of the flight controller.

![Central aisle under the original lighting](aisle.webp)

[Concrete and painted wall](wall.webp) · [Sealed lane and bare floor](floor.webp) · [Folded ceiling and steelwork](ceiling.webp) · [Mill and pump in place](equipment.webp)

## What changed

The concrete, zinc and enamel maps already had mipmaps. The full profile used anisotropic filtering. The same pattern repeated at standing height and resolved into a mottled face up close. The correction removes those samples from the broad architectural finishes. Separate material instances keep the original machinery maps, roughness and normals independent of this change.

The backing shows through the existing panel joints. A single small tint change per concrete panel varies the pours without a repeating image. The base shell in the adjoining test chamber also uses the smooth variants. The E02 sample retains its approved localized vertex shading and filtered highlights. No construction vertices, collision proxies, lighting settings, characters or gameplay scripts were redesigned.

## Verification

- All six isolated finished asset captures matched the original lossless WebP files byte for byte. The installed mill and pump comparisons above show the changed surroundings.
- 393 headless checks passed across architecture (75), the benchmark asset audit (139), Hall collision and traversal (12), facility art (133) and machinery (34). The architectural captures passed eight checks per revision. The equipment review passed 33. The west service wall, envelope and equipment layout retained the ordered collision summaries for 159, 166 and 196 shapes respectively.
- Some short headless processes still warn about retained objects on exit. These were targeted checks. The unrelated inventory, fixed-surface catalog and reported malformed-fastener issues remain outside this correction.
- These captures used Mesa llvmpipe. Review the joints and markings in motion on native hardware for final acceptance.

## Reproduce

Use the same [camera fixture](../../../tests/fixtures/rd026a/architecture_review.gd) in both imported worktrees. Copy that fixture into the earlier checkout for the graphical run only. Give each run its own output directory. The headless audit applies to the corrected build.

```sh
mkdir -p /tmp/hall-surfaces
RD026_CAPTURE=/tmp/hall-surfaces godot --audio-driver Dummy --disable-vsync \
  --resolution 1280x800 --script tests/fixtures/rd026a/architecture_review.gd
godot --headless --fixed-fps 60 --script tests/fixtures/rd026a/architecture_review.gd -- --check
```
