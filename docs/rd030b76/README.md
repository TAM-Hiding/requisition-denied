# RD-030B.7.6 · Live battery exchange

Track A builds on [#54](https://github.com/TAM-Hiding/requisition-denied/pull/54) at `15a4c982340db0a19b06f75b69a952c062957206`. The draft records the exact candidate, verification and launcher pin. Use Godot 4.8 stable 6b1d9928d, Jolt, 60 Hz physics and GL Compatibility. Native approval stays open.

[Model dimensions, mass and comparisons](models.md) · [Power classes, limits and discharges](power.md) · [Fit, controls and saves](receivers.md)

## Two-minute playtest

1. Close the game. From the installed Linux checkout, use the pinned command in the draft. Keep the backup. Use a disposable world. A B.7.5 build cannot reconstruct recipes introduced here.
2. Press **E** at the development scrap rack. Choose **Hall Jigs → P · Live battery exchange → Deliver Hall Jig**. Go through to the Engineering Test Hall. Leave the delivery lane clear. Stand alongside the small pack with the VC-1 in reach.
3. Use **E → Machine Diagnostics**. BP-02 is latched. BP-03 rests loose in the far guides. Only BP-02 should supply the cart. On VC-1 choose **E → Service Crawl**. The request is 1 m straight at 0.08 m/s, with a 15 s cutoff, obstacle stop and no detour. Use **Stop Vehicle** or **Park Vehicle** at any time. Issue a new crawl from rest if you need more time.
4. Aim slightly toward the leading edge of BP-03 and choose **E → Insert Module**. Both packs should discharge. Choose **E → Release Latch** on BP-02, hold **Shift+G** for 0.2 s, release the keys, scroll down two clicks, look up to lift clear, turn away from the cart and tap **G**. The wheels should keep driving. The menu rechecks the reticle when you select an action.
5. Release BP-03. Expect coasting and zero motor power. Use **Park Vehicle** while unpowered. Lift BP-03 clear with **Shift+G**, lower it with the wheel, tap **G** to leave it in the guides and choose **Insert Module** again. Check the charge and brake. Request a fresh crawl and watch it stop automatically. On a second run re-latch while coasting without parking first. Expect neutral until explicitly commanded.
6. Order any matching pack and tray under **OEM Parts → Other**. Check the scale, terminal arrows, data plate, charge lights and pawls from both camera modes. Bolt the receiver, lower the matching pack by hand or crane and try a reversed one. Save and **Continue saved world**. Verify all serials and the empty and loose hardware. Check reach, menu timing, mouse capture, collisions, feedback, sound and frame pacing on the Dell.
7. Repeat [Hall O and Hall N](../rd030b75/README.md) and check the stock tool draw, holster, grip, climbing and chase camera. A power failure can release powered hands and drop a suspended load. Use a clear lane.

The [Hall P replay](../../tests/fixtures/rd030b76/exchange.gd) stages Otis alongside the actual delivered jig. Headless mode supplies pointer capture. Scripted aim follows the live article. E routes through the reticle and menu, with a 40-tick wait on battery choices. Button signals, Shift+G and wheel events exercise production actions. The fixture never positions a battery after delivery. During development the one-pack, two-pack and remaining-pack speeds were 0.076, 0.078 and 0.078 m/s. The first pack cleared the guides by about 350 mm and the reissued crawl stopped at 0.996 m. The default trial applies the unpowered brake and lifts the final cell 417 mm before setting it back down. The coast trial leaves it loose in its guides for re-latching. An earlier test let a variable number of physics frames pass during the wall-clock hold and once caught the guide at 5 mm. Both now use the same measured 225 ms key hold as Hall N before advancing the lift. If a hand catches, re-centre over the guide before dragging sideways. Hand alignment, time pressure and native feel remain operator checks.

## Repeat measurements

The movement comparison uses the same 72-tick straights and 90° sight sweep as B.7.5. Both refits use real RF-II rear mounting bolts, trays, latches and charge debits. The paired BP-03s have 10 mm between the two rotated tray footprints. Their centre of mass sits closer to the spine. Matching mass and electrical supply alone does not reproduce the older chassis inertia. The equipped N versions add 4.65 kg of hardware.

| Build | kg | Steady W | W / D speed m/s | W / D stop mm | Body / camera ticks | Within 10% |
|---|---:|---:|---|---|---|---|
| Stock Otis | 80 | — | 4.000 / 4.000 | 412 / 412 | 45 / 45 | Reference |
| Original LW-2 | 129 | 1,200 | 0.655 / 0.549 | 75 / 97 | 47 / 45 | 2 of 6 |
| Sprint BP-II S | 133 | 7,000 | 3.644 / 3.635 | 428 / 449 | 48 / 45 | 6 of 6 |
| Sprint 2 × BP-03 | 133 | 7,000 | 3.634 / 3.632 | 463 / 465 | 48 / 45 | 4 of 6 |
| Sprint BP-04 | 136.2 | 8,000 | 3.646 / 3.634 | 452 / 485 | 48 / 45 | 5 of 6 |

The original Sprint strict test stays mandatory. **Both refits miss the lateral stop target.** Dual Service also misses forward. A separate 34 mm lower mount trial missed both at 452.84 and 458.44 mm. The exact bound is 1.1 times the measured 411.667 mm reference. Keep the centred installation for comparison. Motor draw on each refit was 16.861 Wh, with zero boost used. Forward and lateral loaded foot slip on the pair measured 2.62 and 2.72 m/s. No Otis speed, motor, contact or timing changes were made for these measurements.

Both refits ran dry and mated N trials with either hand. The 40 mm loose gap must reject, the angle must physically mate within 25 mm and Standard #134 must enter the intended two materials and return to the tool. The four-per-refit cases use scripted assembly and aim. The original Sprint also has a separate 24-case hand, steering, view and joint matrix.

## Validation and retained failures

Before implementation, the full clean B.7.5 rerun passed 242 engine launches in 2,421 s with five ObjectDB shutdown warnings. [Parent CI](https://github.com/TAM-Hiding/requisition-denied/actions/runs/50753000975) had 242 launches. Earlier local attempts stopped at launch 85 (equipment audio notification thread error, signal 11, exit 134) and 47 (locomotion Alt, crouch camera and speed). Each affected fixture passed three isolated repeats before the successful full run on unchanged code. Keep these with Track B's lifetime investigation. The parent startup, cold RD-028 reader, old Sprint checkpoint, strict short drive and all 24 Sprint N cases passed separately.

The original long-route negatives are independent of the registered regression suite. At B.7.5 the seam approach fell, the five-tick B.7.3 route missed its grip and the sixteen-tick route missed its shot. Routes 8, 11, 20, 23 and 25 completed. Keep the sustained Sprint braking drift, loaded foot sliding, rigid plate penetration, LR-1 skid, slow LS-2 startup, loaded LD-3 turn and tipping issues on the [existing backlog](../rd030b73/backlog.md). The power pass leaves locomotion tuning and native acceptance open.

Run from a clean checkout with the specified Godot. The full suite creates a temporary data directory. For individual replays isolate all XDG paths. The last two commands deliberately enable strict performance assertions and currently exit nonzero.

```bash
profile="$(mktemp -d)"
export XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache" XDG_CONFIG_HOME="$profile/config"
bash tests/validate.sh
function replay_power() {
  godot --headless --fixed-fps 60 --path . --script "tests/fixtures/rd030b76/$1.gd" "${@:2}"
}
replay_power power -- --ticks
replay_power exchange
replay_power exchange -- coast
replay_power bank_save
replay_power bank_save -- --restore
OPPOSITE=1 replay_power refit -- 0 mate dual
PARITY_STRICT=1 replay_power drive
PARITY_STRICT=1 replay_power drive -- dual
```

## Track B handoff

The only shared change against `36b6bf4933afc43be03b8dabdc4f3a0c5bd4d4b6` is the tail of [tests/validate.sh](../../tests/validate.sh). Preserve the infrastructure driver and the historical prefix. Append these 18 literal commands once. The two save launches share a profile. The positional `dual` argument and existing OPPOSITE flag need no new parser axis. Add these lines to the infrastructure categories when combining branches.

```text
mechanical rd030b76/models
mechanical rd030b76/contacts
mechanical rd030b76/power
mechanical rd030b76/power_loss
mechanical rd030b76/exchange
save rd030b76/bank_save
mechanical rd030b76/drive
mechanical rd030b76/refit
```

The existing [starter lift test](../../tests/fixtures/rd030b5/capacity.gd) pins 14 vehicle and 44 OEM entries and requires 58 successful lifts. Two earlier CI runs lifted all 58 before failing the outdated 48-entry count. The ten new articles are now included in that exact expectation. All original per-item mass, pickup, leverage and release assertions remain.

Track A changes the existing machine sample and debit, vehicle diagnostics and Hall service action, OEM catalog and visuals, contact checks, Hall jig selector and three narrow world adapters. The optional pack field is `peak_used_s`. Existing pose, charge, bolt, latch and owner records remain authoritative. No global format bump. Service travel is transient. Preserve both tracks’ tests, dry-run the inventory and run a fresh full integration suite. No dependency on a merged infrastructure branch.
