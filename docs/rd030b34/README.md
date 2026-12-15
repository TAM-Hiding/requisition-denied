# RD-030B.3 / B.4 integrated playtest

Godot 4.8 stable `6b1d9928d` on Linux, stacked on #44 at `9f0de30`. Operator acceptance is pending. All five images are Godot Compatibility viewport captures with Mesa llvmpipe. The tests stage starting positions and use inspection cameras for the head and rail crossing. They do not measure native GPU performance.

## B.3 • Maintenance

[Head installation](mount.md) · [Component release](release.md) · [Crane and floor contact](lift.md)

Support a service biped from above. Unbolt the stub and VC-1, lift and lower the frame, then fit the OH-III forward on the crown. Work from above the torso and sight across the rear corner of the exposed flange. Move the VC-1 aft to clear the head sweep. Use ordinary Uni-Bolt II fasteners. Lower to slack and disconnect. Pilot, tilt the head, walk, stop, exit, save, cold Continue and save again. Check for independent contact while removing the controller and battery. Repeat a lift on a discharged heavy walker and a fabricated frame.

![Mill head and relocated control cluster](head.webp)

The scripted changeover hoisted the torso 363 mm and walked 1.065 m. Balance remained active for 180 of 180 idle ticks before saving and again after Continue. The restore checked 12 links and seven bolts. A separate abrupt pilot exit mid-stride tipped this top-heavy build. A checkpoint during the fall rejected a 75.76° hip pose. A repeat allowing six more seconds to settle saved successfully. Stop before disconnecting during this trial.

A stale hinge collision exclusion reproduced on detached limbs. The specific deep VC-1 trap and permanent foot embedding did not. The released controller settled 0.58 mm into contact in the final run and cleared a 25 mm withdrawal. Unpowered shoes still compress into the slab transiently, up to 13.92 mm in the three matched lifts. See the individual reports for the less favorable fabricated-frame mean and the overload behavior of legacy straps.

## B.4 • Traversal

[Grip and pose](grip.md) · [Guard and probe collision](rail.md) · [Matched swing measurements](swing.md)

1. With empty hands, hold G on the upper mezzanine rail from outside. Check the fingers and wrists in both views. Shift+A/D should alternate hands, including when reversing near a post. Face the deck and press Space. A blocked path should keep the grip.
2. Try the lower stair guard from the side. Try a 1.25 m square tube bolted to a fixed support with a landing behind it. Repeat with blocked headroom or insufficient backing clearance. Fly OP/01 through a bay and back into a post. Aurora crossed under commanded thrust in the fixture. Her autonomous avoidance still reserves extra clearance.
3. Pump W/S on a high clear handhold, then on the lower crane cheek or the middle of the curved hook. Repeat with trolley motion. Tap G while moving and check the release direction and retained velocity.

![First-person grip](grip-inside.webp)
![Exterior grip](grip-outside.webp)
![Crossing the mezzanine rail](vault.webp)
![Aurora between rails](aurora.webp)

The vault fixture failed 8 of 17 checks on #44. It now checks the Hall deck, a stair ramp, and a bolted hollow rail. A rounded capsule can hang partly beneath the lip. Space tests any required backward clearance before sweeping up, across and down. The full standing collider moves along the path, with a center and four corners required on a stable landing. The Hall trial cleared the 1.13 m top by 160 mm and landed 440 mm beyond the rail center. The new rail path supports Hall guards and fixed, elongated box-shaped stock sections. Loose, moving and round members do not gain automatic vaults. Existing ledge climbs remain available. The 300 mm hand gap did not reproduce. A high catch exposed 66 mm and crossed arms on the parent. Mid-traverse support and hand placement still use rigid-link animation and collision queries.

## Verification

Set `GODOT_BIN="$HOME/.local/bin/godot48"` and export it. Run `bash tests/validate.sh` from the repository root. For a focused check, import first and run the commands for `tests/fixtures/rd030b34` at the end of that script. Keep the two mount processes in the same disposable data directory. For captures set `RD_CAPTURE=1`, omit `--headless`, and use Compatibility at 960 × 540 with 60 fixed fps. Capture mode on mount exits after the picture, so use the ordinary headless pair for checkpoint evidence.

| Package | Checks passed |
| --- | ---: |
| B.3 removal, lifts, installation and cold Continue | 61 + 53 + 164 + 44 = 322 |
| B.4 grip, openings, vault and suspension | 35 + 121 + 17 + 40 = 213 |
| Existing numbered regressions | 14,944 |
| Consolidated | 15,479 |

The validation commands ran in parallel with isolated data directories and ordered checkpoint pairs. The count uses each numbered result once, excludes extra graphical checks, and excludes unnumbered launcher, publication and startup checks, which also passed. The world-entity process stalled during the initial parallel run. Two isolated runs passed all 32 checks. A focused rerun covered 27 commands after integration. Intermittent ObjectDB exit warnings remain.

Independent review flagged two issues. Restored legacy crane straps now undergo full suspended-mass rating before the first strap impulse, allowing an overloaded connection to release with feedback after restoration. Horizontal grip direction uses the original approach in the member's local frame so looking around cannot reverse the curl.
