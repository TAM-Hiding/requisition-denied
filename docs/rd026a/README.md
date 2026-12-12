# RD-026A stage 1 · West service bay lighting

[Expanded Hall, machinery and character pass](expanded.md)
The bench's existing wall practical now casts a tighter warm task pool. The extract fixture adds cooler fill to the overhead services in Shift and Overcast. Economy keeps the bench fill and omits both local shadow passes. Compatibility uses the revised light pools. Forward+ can also cast the bench shadow. The latter path still needs a native Vulkan check.

The captures use the existing benchmark cameras at 820 × 720 on Godot 4.7.2 Compatibility and Mesa llvmpipe. The left half shows RD-027A at `7c356d3`, the right half shows this lighting checkpoint. The largest change is around the bench and existing fixture pools. The probe-level shot changes only slightly.

![Standing workshop lighting comparison](workshop.jpg)

![Probe-height lighting comparison](probe.jpg)

Run `tests/fixtures/rd026/benchmark.gd` with a graphical display and `RD026_CAPTURE` set to an existing output directory to reproduce the captures. In the Hall, stand west of the main aisle at the service bench beneath the galvanized extractor. Compare Shift and Economy under Facility lighting. Check labels, loose stock and the aisle at standing height before inspecting the headers with OP/01.

The Hall shell and collision audit passed 57 and 12 checks. The lighting fixture passed 56 of 59 checks, including the three new profile checks. The same three failures occur at the baseline, where the older assertions expect untextured galvanized steel and no structural collision proxies in two service walls.
