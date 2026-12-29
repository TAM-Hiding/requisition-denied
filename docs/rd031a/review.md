# Independent Builder checks

These targeted checks used Godot 4.8 stable on Linux, private project copies and isolated profiles during development. They complement the registered suites and leave native usability and operator acceptance open.

## Blank editor and invalid imports

A headless reviewer sent mouse and keyboard events to the editor viewport. It started from Blank, clicked **+ Room**, accepted with Enter, selected plan view, searched for “material” and chose **Material Storage Rack**. A placement near the east wall in a 6 × 6 m room reported 6,392.1 cm² unsupported. Left-arrow nudges moved the centre to x = 1.2 m and cleared the blocking issue. Each committed nudge has its own undo step. Reversing the steps and redoing them reproduced both outcomes.

Ctrl+O opened the file dialog. For repeatability the harness supplied each path to the editor's file selection callback. Eighteen malformed files covered duplicate, oversized, non-string and path-like IDs, dangling references, invalid dimensions and version, unknown types and recipes, missing room references, invalid charge and mount data, incompatible pack, nonfinite coordinates and truncation. Each rejection preserved the unsaved design and undo history. The intentionally overflowing JSON number also produced Godot's exponent warning. All 29 checks passed. The OS file chooser itself was outside this test.

## Five-room play and return

A separate session opened **Returns-Extended.rdplan** directly. The 1.75 m opening to the service area produced a nonblocking 200 mm shortfall for the approximate loaded-carrier envelope. F6 started the authored world. The review exercised a Uni-Bolt pickup and stow, a ray-checked precision grab of the 36.74 kg long tube, remote OP/01 ascent using mouse input, save refusal during placement and piloting, successful F7 after leaving the pilot, F6 return and F8 reload. The probe remained in flight and the gun remained in the satchel. Returning with a pilot movement key held still allowed another new Play and a fresh probe link. All 19 checks passed. Actor alignment, equipment actions and link initiation were scripted. These checks cover ownership and input handling, with manual aiming still to be playtested.

## Hall compatibility

An independent archive of the pinned #58 parent wrote the storage-cell primary and backup in a fresh profile. The development reader continued cell B and recovered A through the menu with the saved poses, passing the 37 writer checks and 8 reader checks. Both file digests were unchanged.

In another clean profile the #58 ordinary Hall writer saved through the original world slot, the five-room Builder session saved and continued its own test, and a new candidate process continued the ordinary Hall slot. The three processes passed 26, 19 and 9 checks respectively. The SHA-256 of `facility_world.json` remained identical across all three stages. This was a targeted compatibility run on the development tree, separate from any final pinned verification.
