# Hall lighting and renderer observations

The Shift profile puts a cool pool down the central aisle and a warmer one across the west bench. The wall-mounted bench light casts contact shadows from tools and stock. A pair of broad, shadowless lights on the upper window banks grazes the runway and nearby pipework. Above the rear deck, a guarded lamp on a cantilever lights the extractor across its blades. The fan is visible from the personnel entrance. The final diffuse fill was raised after checking the new concrete and metal finishes at standing and probe height.

The three views below use the same camera, geometry and finish set at the west-bench checkpoint. The center study narrowed the high-bay pools and transferred one central shadow pass to the bench. The right study added the extractor inspection lamp. This isolates the lighting decisions from the subsequent roof, wall, machinery and finish changes.

![Three Hall entrance views showing the lighting iterations](lighting-study.jpg)

| Live profile | Direct lights and materials | Maximum shadow-casting Hall lights |
|---|---|---|
| Shift | Cool general illumination, warm task and inspection lamps, full material detail | 2 on Compatibility, 4 on Forward+ |
| Overcast | Broader, neutral work pools and brighter ambient fill for inspection | 2 on Compatibility, 4 on Forward+ |
| Economy | Bench illumination, reduced high-bay count and albedo with scalar roughness. Window spill, extractor lamp, fog, normal and roughness texture samples are disabled. | 0 |

The project starts in Compatibility and respects the configured render resolution. Requesting Forward+ with Godot 4.7.2 on this host produced a missing `VK_KHR_surface` error and an automatic fallback to OpenGL 4.5, Mesa 25.0.7 llvmpipe. Only an actual Forward+ backend enables the additional central and extract-light shadows, restrained ambient occlusion and subtle glow. Native Vulkan and the operator's laptop GPUs have no measured results in this pass.

An isolated Economy render-scale experiment used the same 960 × 540 window, west-bay camera path, 42-frame samples and 22 warmup frames per setting in one process. Native scale took 74.20 and 73.87 ms per frame across two passes. At 85% it took 82.80 ms. At 70% it took 56.37 ms, with only 672 × 378 scene pixels available for the small hardware and printed marks. The shipping Economy profile retains the operator's full selected resolution and reduces material and lighting work instead. These figures are software-renderer observations for the scale experiment. The full benchmark uses the integrated operator and scene.
