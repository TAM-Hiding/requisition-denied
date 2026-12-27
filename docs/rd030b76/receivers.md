# Receiver service and Continue

## Fit and swap

1. At **OEM Parts**, order a BP-01 through BP-05 and its matching numbered BS receiver. For example, BP-03 fits BS-03. Bolt through a marked corner of the receiver's 16 mm base into real backing material with the Uni-Bolt. Leave the rails and the space above the pack clear.
2. Stow the gun. Aim at the loose pack, press **E → Move**, then scroll for distance and drag with the middle mouse button to line up the arrows. Lower the pack onto the rails and tap **G** to set it down. Use floor support or lifting equipment for overweight hardware. Unrig before servicing.
3. Aim at the pack or tray and tap **E → Insert Module**. Watch both yellow pawls close. Use **E → Machine Diagnostics** to check the retained serial on the tray, the pack's charge and the connected machine's supply. A structural fastener through a flat pack casing alone leaves it electrically isolated.
4. For a hot swap, latch the second pack first. Check that the remaining pack can carry the demand. Aim at the first pack and use **E → Release Latch**. Hold **Shift+G** for 0.2 s, release the keys, raise the pack above the rails, move it clear and tap **G**. Releasing the latch leaves the cell loose where it was. On an inclined or moving machine it can slide or fall.
5. Test loss of the last supply in a clear lane. The unpowered wheeled carrier can coast. Refit the same pack, check its remaining charge and explicitly park or issue a fresh command. **Hall Jigs → P** provides a drilled two-tray carrier with BP-02 latched and BP-03 resting loose in its own guides. Use **E → Service Crawl** on the VC-1 while standing alongside.

## Contact rules

The new datum is 16 mm above the tray underside, along local +Y. The forward key faces −Z. To close the latch, the loose pack must be centred within 25 mm, its up and forward axes each within about 15°, its underside at most 120 mm above the plate, and its relative speed and angular speed at most 0.65 m/s and 1.5 rad/s. A 5 mm lower allowance covers contact settling. The alignment test uses the moving carrier's local velocity.

The operator places the real rigid body. Final seating is an atomic operation after a centre ray and sampled shape clearance checks along the transfer, including rotation. The largest pack's corner is less than 300 mm from its origin. Samples are spaced at most 4 mm apart including that corner travel. Only the receiving tray's guides and plate are exempt. The action retains the carrier's solver root. On release, the loose pack inherits angular velocity and linear velocity at its own centre of mass. The latch neither stores an impulse nor moves the cell into inventory.

[RoboticsService](../../scripts/robotics/robotics_service.gd) derives conduction from the live graph. Each flat cell needs one matching retained receiver with a separate bolt or weld to a support. Charge stays on the numbered pack. Loss of mounting, a broken receiver, a gap over 1 mm or a relative angle over 0.002 rad opens the circuit. An unmounted tray may still mechanically retain its pack. The original BS-I, II, III and controller sockets keep their 24 mm seat. The BP-II S fits the original BS-II. Existing direct packs retain their dimensions, flanges and electrical ratings. Loose batteries keep their charge and have no connected output.

## Persistence and compatibility

The world format and latch records are unchanged. [WorldRobotics](../../scripts/persistence/world_robotics.gd) uses the same recipe and seated-pose checks as live contacts. [WorldEntities](../../scripts/persistence/world_entities.gd) stores used peak seconds on burst-rated packs alongside Wh. [WorldEntitySchema](../../scripts/persistence/world_entity_schema.gd) bounds that value to the model's peak duration and rejects it on other hardware. An absent value restores as zero. Existing saves need no recipe, pose or bolt remapping.

A disposable pre-pass Sprint checkpoint captured on `15a4c982340db0a19b06f75b69a952c062957206` was loaded in a fresh B.7.6 development process. The direct BP-II S retained serial RD-SCRAP-6, bolt #45 into RD-SCRAP-1, controller RD-SCRAP-7, 369.547215552881 Wh and 7,000 W. Immediately after restoration the measured position and rotation differences were 0 mm and 0 rad. Both local bolt anchors were unchanged to engine precision. The resaved state validated without a peak field. This separate migration check passed 9 assertions.

The [bank checkpoint](../../tests/fixtures/rd030b76/bank_save.gd) fabricates three receivers and a VC on one plate, retains two packs and leaves an empty BS-01 with the loose BP-01 nearby. It bolts a legacy BP-I directly onto a second plate. After a two-second 7,000 W draw, the test saves, exits, and uses the production **Continue saved world** button in a new process. A standby tick ran before sampling the restored values.

| Hardware | Saved Wh | Restored Wh | Used peak seconds before / after |
| --- | ---: | ---: | ---: |
| BP-02 in BS-02 | 748.888492 | 748.888487 | 2.000000 / 1.998335 |
| BP-03 in BS-03 | 1997.221230 | 1997.221217 | 2.000000 / 1.998335 |
| Loose BP-01 | 73.250000 | 73.250000 | 4.250000 / 4.250000 |
| Direct BP-I | 176.000000 | 176.000000 | No burst rating |

The bank supplied 7,000 W of available peak output after Continue and 5,000 W after releasing BP-02. The save and restore runs passed 25 and 34 checks. The [contact probe](../../tests/fixtures/rd030b76/contacts.gd) passed 31 checks including backwards keying, an off-axis obstruction between clear poses, interrupted reticle selection, rigging interruption, rotation on release and a detached receiver. Its part placement and velocities are scripted. The [exchange replay](../../tests/fixtures/rd030b76/exchange.gd) covers gameplay input. Native operation and handling remain open.

## Repeat locally

Run from the project root after a clean editor import. The last two runs share only the temporary profile.

```bash
(
  set -eu
  profile="$(mktemp -d)"
  trap 'rm -rf "$profile"' EXIT
  export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  test "$("$GODOT_BIN" --version)" = 4.8.stable.official.6b1d9928d
  fixture=tests/fixtures/rd030b76
  "$GODOT_BIN" --headless --fixed-fps 60 --path . --script "$fixture/contacts.gd"
  "$GODOT_BIN" --headless --fixed-fps 60 --path . --script "$fixture/bank_save.gd"
  "$GODOT_BIN" --headless --fixed-fps 60 --path . --script "$fixture/bank_save.gd" -- --restore
)
```
