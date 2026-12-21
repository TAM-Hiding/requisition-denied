# Tool presentation • B.7.5

The first-person camera now blends from the actual grip into a short low carry before the existing ready pose. The stock hand remains at the socket until 0.40 seconds. A 112 mm drop, 107 mm withdrawal, 35 mm inward offset and small wrist cant below the sightline limit how far the tool crosses the view. Stowing follows the same clock backwards. A blocked pose still hides the model. Crawl and station poses retain their separate handling. The external rig continues to follow the live grip and belt frames.

## Matched observation

Run `tests/fixtures/rd030b75/presentation.gd` by absolute path in an imported checkout at 60 fixed frames/s. The test wears the Hall service belt and draws and returns its three mounted tools with numeric bindings. The independent B.7.4 draw test moves the loaded pocket, interrupts the reach, switches items and restores both sides of the handoff.

| Item | Eye travel before → after, mm | Eye angular travel before → after | External travel before → after, mm |
|---|---:|---:|---:|
| Uni-Bolt II | 978 → 884 | 98° → 94° | 978 → 978 |
| Wrench | 902 → 805 | 199° → 185° | 902 → 902 |
| Hammer | 873 → 829 | 191° → 187° | 873 → 873 |

These are total camera-relative displacement and accumulated quaternion angle over 38 held samples, including samples below the visible frame. They do not directly measure occluded pixels or isolate rotation about the barrel. Both views reached ready at 57 ticks. Swap, removal and interruption remain subject to the same inventory rules. Native comfort and the pendant in motion still require playtesting.

The offline draw replay samples both Godot cameras at alternate physics ticks, including the real visibility layers. It shows the Uni-Bolt drawn across the belt from a reassigned deep pouch, return, wrench and return. Blender renders the mesh poses against a neutral background. This excludes Hall lighting, HUD and direct GPU performance.
