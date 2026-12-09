# RD-026 · Otis silhouette pass

Otis has a shallow, layered instrument head with one offset cyan optic, a compact chest with separate service covers, exposed waist hardware, and deeper thigh housings. The procedural meshes are original to Requisition Denied and editable in `scripts/character/wayfarer_geometry.gd`. They reuse Facility finishes. The supplied droid images informed the proportions, joint exposure, and placement of cream housings.

All module pivots, rig and grip sockets, and worn equipment mounts retain their baseline transforms. The head shell is approximately 240 mm wide and its crown is 168 mm above the existing head mount. The forward thigh covers end above the knee and leave the right rear/outboard holster mount clear in the standing captures. The gameplay capsule is still 1.8 m tall with a 0.3 m radius.

## Matched Engineering Test Hall captures

Baseline `97b9168` and RD-026 each use the same standing pose, equipment, room lighting and orthographic camera positions. Godot 4.7.2 rendered the captures in Compatibility mode on Mesa llvmpipe.

| View | Baseline | RD-026 |
| --- | --- | --- |
| Front | ![Baseline front](before-front.webp) | ![RD-026 front](after-front.webp) |
| Right side | ![Baseline right side](before-side.webp) | ![RD-026 right side](after-side.webp) |
| Rear | ![Baseline rear](before-rear.webp) | ![RD-026 rear](after-rear.webp) |
| Workshop | ![Baseline in workshop](before-workshop.webp) | ![RD-026 in workshop](after-workshop.webp) |

## Local verification

| Existing fixture | Passed |
| --- | ---: |
| Equipment poses | 38 |
| Workshop equipment | 57 |
| Locomotion | 117 |
| RD-024 physical grip, including mezzanine handrail and suspended beam | 24 |

The equipment pose fixture emitted an ObjectDB cleanup warning after its checks passed. Posed image review for hanging and held tools, character surface finishing, Aurora, the environmental benchmark and collision audit, and rendering profiles and performance measurements belong to later stages.
