# RD-026 · Otis exterior redesign

Otis has a shallow optical pod, a tapered enameled equipment enclosure, and a separate cast hip crossmember beneath an exposed waist drive. Split upper-arm rails reveal the drive links. Slim forearms and shins contrast with the wraparound thigh covers. The rear service panel, visible drive rods, and layered optics give the assembly recognizable front, side, and rear features. The supplied reference images informed the proportions, joint exposure, and placement of cream housings. The meshes are original, reuse the Facility finishes, and are editable in `scripts/character/wayfarer_geometry.gd`.

The head is approximately 256 mm wide, its crown is 164 mm above the existing head mount, and each thigh cover is up to 146 mm wide. These are exterior dimensions. The gameplay capsule is 1.8 m tall with a 0.3 m radius. Module pivots, hand geometry, equipment mounts, and locomotion remain at baseline. The thigh covers end above the knee and leave the low outboard holster mount clear in the captured poses.

## Matched Engineering Test Hall captures

Baseline `97b9168` and RD-026 use the same equipment, room lighting, and camera setup for each pair. The hanging pair uses the existing physical grip fixture with the support deck removed. The hammer pair uses the authored service belt and its normal quick-draw action. Captured with Godot 4.7.2 Compatibility and Mesa llvmpipe.

| View | Baseline | RD-026 |
| --- | --- | --- |
| Front | ![Baseline front](before-front.webp) | ![RD-026 front](after-front.webp) |
| Right side | ![Baseline right side](before-side.webp) | ![RD-026 right side](after-side.webp) |
| Rear | ![Baseline rear](before-rear.webp) | ![RD-026 rear](after-rear.webp) |
| Workshop | ![Baseline in workshop](before-workshop.webp) | ![RD-026 in workshop](after-workshop.webp) |
| Hanging | ![Baseline hanging from a rail](before-hanging.webp) | ![RD-026 hanging from a rail](after-hanging.webp) |
| Held hammer | ![Baseline holding a hammer](before-hammer.webp) | ![RD-026 holding a hammer](after-hammer.webp) |

## Local verification

| Existing fixture | Passed |
| --- | ---: |
| Equipment poses | 38 |
| Workshop equipment | 57 |
| Equipment interaction | 36 |
| Locomotion | 117 |
| RD-024 physical grip, including handrail and suspended beam | 24 |

The filmed handrail fixture also passed on both versions. The equipment pose fixture emitted an ObjectDB cleanup warning after its checks passed. Visual evidence covers the shown poses. Aurora, the environmental benchmark and collision audit, and renderer profiling belong to later stages.
