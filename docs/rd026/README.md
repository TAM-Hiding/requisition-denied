# RD-026 · Visual benchmark

Otis has a shallow optical pod, a tapered enameled equipment enclosure, and a separate cast hip crossmember beneath an exposed waist drive. Split upper-arm rails reveal the drive links. Slim forearms and shins contrast with the wraparound thigh covers. The rear service panel, visible drive rods, and layered optics give the assembly recognizable front, side, and rear features. The supplied reference images informed the proportions, joint exposure, and placement of cream housings. The meshes are original, reuse the Facility finishes, and are editable in `scripts/character/wayfarer_geometry.gd`.

The head is approximately 294 mm wide after a 15% increase. Its crown is 164 mm above the head mount. The thigh covers are about 131 mm at their widest after a 10% reduction. These are exterior dimensions. The gameplay capsule is 1.8 m tall with a 0.3 m radius. Module pivots, hand geometry, equipment mounts, and locomotion use the baseline geometry and behavior. The thigh covers end above the knee and leave the low outboard holster mount clear in the captured poses.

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

## West service bay and Aurora

The existing bench area demonstrates the galvanized extract duct, bolted seams, gasketed access cover, tube and ladder-tray services, and separate bench and service lights. The duct returns to the wall at both ends. Warm task lighting plays against cool overhead fixtures, with exposed wear limited to hardware and the service contact points. Aurora gets a satin instrument retainer, revised panel normals and isolated antenna collars. The optic and fins still animate on their existing pivots.

| View | Baseline | RD-026 |
| --- | --- | --- |
| Bench at Otis height | ![Baseline bench at Otis height](benchmark-before-workshop.webp) | ![RD-026 bench at Otis height](benchmark-after-workshop.webp) |
| OP/01 height between headers | ![Baseline header view at probe scale](benchmark-before-probe.webp) | ![RD-026 header view at probe scale](benchmark-after-probe.webp) |
| Aurora | ![Baseline Aurora](benchmark-before-aurora.webp) | ![RD-026 Aurora](benchmark-after-aurora.webp) |

The collision audit found a 3.4 m clear run for a 75 mm sphere between west headers before the isolation valve. The tray has independent rails and rungs, pipe and box proxies follow the visible faces, and substantial crane bridge and trolley parts move with their collision proxies. The lower hook block now follows its housing and curved hardware more closely. OP/01 attached and completed a controlled walk across the top of the resting block. Walking during active crane travel, probe-to-Otis force transfer, and attachment to fabricated assemblies remain open observations.

## Rendering measurements

Godot 4.7.2, Compatibility, Mesa llvmpipe software OpenGL, 820 × 720, 42 samples on the same west-bay camera path per run. These are single-run software measurements. Forward+ launch fell back to OpenGL because the host lacked Vulkan's surface extension. The discrete and integrated GPUs on the operator's laptop still need measurement.

| Revision and lighting | FPS | Mean / p50 / p95 frame ms | Draw calls | Visible objects | Primitives | Texture MiB |
| --- | ---: | --- | ---: | ---: | ---: | ---: |
| Baseline, Shift | 18.7 | 53.4 / 54.8 / 62.3 | 340 | 228 | 24,616 | 23.41 |
| RD-026, Shift | 18.6 | 53.7 / 54.2 / 62.9 | 346 | 250 | 27,266 | 23.48 |
| Baseline, Economy | 23.1 | 43.3 / 43.4 / 63.4 | 228 | 228 | 24,625 | 23.41 |
| RD-026, Economy | 27.8 | 36.0 / 35.7 / 41.1 | 250 | 250 | 27,276 | 23.48 |

The fixed-tick gameplay trial sent OP/01 through the 201 mm W12 opening at a peak of 16.84 m/s. It cleared the passage and braked beyond it. [Asset and renderer conventions](asset-conventions.md) describe how to reuse the kit and rerun the benchmark.

## Local verification

| Existing fixture | Passed |
| --- | ---: |
| Equipment poses | 38 |
| Workshop equipment | 57 |
| Equipment interaction | 36 |
| Locomotion | 117 |
| RD-024 physical grip | 24 |
| Final Otis filmed handrail | 5 |
| Aurora and chassis | 32 |
| Environment and actors | 19 |
| Approved Hall layout | 96 |
| Bridge crane | 139 |
| Strap constraint | 57 |
| Crane recovery | 68 |
| West bay and lower hook block audit | 12 |
| OP/01 boosted passage | 8 |

The equipment pose and approved layout fixtures emitted ObjectDB cleanup warnings after their checks passed. Visual evidence covers the shown poses.
