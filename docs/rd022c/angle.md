# Squaring structural angle iron

While holding an angle, press **B** and aim at a nearby, visible face of the reference member. Turn the piece with **MMB** until its length runs approximately along or across the reference, or until the broad side of either flange is parallel to that face. Release MMB to let the correction settle. The readout identifies the captured axis, flange, or both. Hold **Ctrl** to bypass the correction, or press **B** again for free placement. The default capture band is 4° with 2° of release hysteresis. Mechanical Settings controls the band and strength.

## Diagnosis

The 650 mm angle has two 12 mm steel walls along local X. The horizontal box measures 650 × 12 × 120 mm and is centered at local Y −59 mm. The upright box measures 650 × 118 × 12 mm and is centered at Y +6 mm, Z −54 mm. Both rendered flange bounds matched their corresponding colliders, including their local offsets. The two long directions agree and the broad-face normals are perpendicular.

RD-022B selected the actual pointed-at collider correctly. Its generic candidate first compared the complete orientation and then considered a single plane parallel to the surface. An angle with its length 3.700° off a channel cross-axis and its flange deliberately rolled 20° met neither condition. It stayed 3.700° off after 60 preview updates. The same occurred lengthwise on another angle.

B now measures the section's physical longitudinal direction and flange planes independently. The axial reference comes from the logical member under the reticle, including a bolted chassis member. Each qualifying direction has its own release band. An isolated axial correction preserves roll, and an isolated flange correction preserves in-plane heading. The normal placement collision sweep applies the turn. B controls orientation only. A visible local reference within placement reach and near the held stock is required for these structural cues.

## Measured preview

Each run physically grabbed catalog stock, sent B through the normal input handler and stepped the placement preview 60 times at 60 Hz. Loose references used 31° yaw and 9° tilt. The chassis trial used a complete, independently assembled Stage II cart turned 31° and aimed at its transverse rail.

| Case | RD-022B | RD-022C |
|---|---|---|
| Lengthwise on angle, crosswise on channel, 3.700° axis error and 20° roll | Axis remained 3.700°, roll 20° | Axis <0.001°, roll 20° |
| Flange 1 lengthwise and flange 2 crosswise on angle, plate, square tube, W12×50 I-beam and channel, starting 3.808° off axis and face | Both errors <0.001° | Both errors <0.001°, with the captured flange identified |
| Side of an angle, I-beam web, and custom cart crossmember, starting 3.700° off | Both errors <0.001° | Both errors <0.001° |
| 20° intentional skew, 3.700° flange error | Flange <0.001°, skew 20° | Flange <0.001°, skew 20° |
| Axis and flange 4.700° off at onset | Both remained 4.700° | Both remained 4.700° |
| Ctrl held at 3.700° | Pose preserved | Pose preserved |

The focused candidate suite passed 69 checks, including continued capture at 5.5°, release at 6.5° and an end-on free pose. The earlier placement suite passed 48 checks. Reproduce with `godot --headless --fixed-fps 60 --script tests/validate_angle_alignment.gd` from the project root. Set `RD022C_ANGLE_FRAMES` to an output directory under a graphical display to record the same views.

| Longitudinal on flange 1 | Crosswise on flange 2 | Along the custom chassis rail |
|---|---|---|
| ![Parallel structural angles](angle/flange-1.webp) | ![Crossed structural angles](angle/flange-2.webp) | ![Angle aligned to transverse chassis rail](angle/angle-frame.webp) |
