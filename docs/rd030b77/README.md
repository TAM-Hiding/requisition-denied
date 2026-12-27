# RD-030B.7.7 · OEM service department

Built on [draft #56](https://github.com/TAM-Hiding/requisition-denied/pull/56) at `e1f05d0d5011d4bc71db5fac02c8febbdbb408e2`. See the B.7.7 draft for the pinned candidate, verification logs and Linux launch instructions. Godot 4.8 stable 6b1d9928d, Jolt, 60 physics ticks/s. **Operator acceptance is open.**

[Arms, legs and measurements](models.md) · [Grappler](grapple.md) · [Loadmaster](forks.md) · [Power and receiver baseline](../rd030b76/README.md)

## First visit

1. Keep a backup and use a disposable development world. At the development scrap rack press **E → Hall Jigs → Q · OEM service department → Deliver Hall Jig**. Enter the Engineering Test Hall. Look for five tall teal RS-1 stands flanking a walker. The stand with two charge trays is beside the walker. The yellow marks lead toward the recovery beam.
2. Stay on foot. Face the **RS-1** sign on either inner stand and press **E → Exchange Limbs**. Hover over the family buttons to see the real stock, serial, kg, watts and limit. Select a side, wait for the hardware to settle and use **Recheck parked hardware** if needed. The retired arm or leg takes the replacement's place on its stand. The panel also rebinds individual equipment controls. Esc cancels key capture.
3. Return to the center walker. **E** on the VC-1 or head → **Pilot Machine · Development**. **Tab** changes arms. Check the selected family, because physical serial order can change after a swap. **WASD** moves, **Q/R** turns, **C** changes view, **Y** changes heading and **Z** cycles steering with the default binding. **Esc** returns to the floor operator. Power loss also returns control to Otis.
4. Stop upright at the stands. Release all lines and loads and leave Pilot. **E → Exchange Limbs → Restore stock** reinstalls the local WA-1 hands and LW-2 legs on both sides. The usual single order returns the exact originals. An extra matching rack can supply a different serial of the same model. Check the serial on hover.
5. Use **OEM Parts → Arms / Legs** for loose hardware and **Other** for RS-1, FL-3 and the flat packs. The aliases WA-1 and AW-2 refer to the same article. Use a Uni-Bolt to mount loose stock to suitable steel. Take the frame load off a joint before unbolting it.

Otis keeps the current chassis, inventory and position. The stand services a **separate physical RF-II**. Empty battery, loss of both general hands and simultaneous replacement of both legs leave the floor operator able to restore the machine. Park the hip within 2 m of an upright stand and keep the other racks within 4.7 m of the service point. If you tipped over or dismantled a flange, recover the frame with the existing crane and real fasteners. The press needs a complete parked set. It never recalls distant parts, makes missing limbs or erases another assembly. This Hall exercise is optional and makes no campaign or map changes.

## Try four jobs

| Job | Fit | Exercise |
|---|---|---|
| Maintenance | TA-1 + WA-1 | Use the loose red Uni-Bolt by the practice plate. E couples an accessible free gun. RMB sights, LMB uses it, R changes mode and X drops it. A fitted dock enables stow and draw. With the other hand, hold G at loose stock. |
| Exploration | RA-1 + PA-1, LD-2 | Hold I to extend or K to retract. Release to brake. Try the short steel rod with the slower precision jaw. Aim and hold G. Try the same work after swapping in Scout or reinforced legs. Space requests a jump when supported. |
| Salvage | MA-1 + GA-1 | G at clean steel switches pickup on or off. Try a nonferrous article. Tab to the cable, aim at the loose SB-4, tap G then I. E brakes, K pays out, X unloads and releases, F cuts the selected line immediately. |
| Logistics | Hall R or T | Order the wheeled carrier on the adjacent strip or try the reinforced walker. On R use V for forks, Y for body-relative drive and C for the chase view. Narrow fully with U before advancing. Lift and lock before the right turn. Follow the marked berth and [full exercise](forks.md). |

**Use two GA-1s for the high lift.** A single outboard line rolls the frame. Fit both at Q or start fresh with **Hall S**. Q and S use the same center delivery space. Use an empty lane for each order. Keep the camera independent, approach the lip in short bursts and use both marked underside targets. Shift+I winds both attached lines, Shift+E brakes and Shift+X unloads both. See the [recovery sequence](grapple.md) before releasing. A mechanical brake can hold while the carrier has no power. A cut can drop it.

RS-1 accepts a BS-04 on each of its rear lands. The stand beside the Technician pair starts with a donor BP-04 in the upper tray. Seat a second BP-04 below. The upper battery loses up to 1,000 W and the lower receives up to 900 W. Both packs and both physically mounted receivers must be live and aligned. A controller on the stand disables transfer. An empty donor, a full recipient or a released latch stops it. **No mains or free recharge.** An unpowered MA-1 releases its workpiece.

## Scope and checks

The press performs an immediate, local bench operation between physics steps. It checks the parked bases, aligned 160 mm lands, single service bolts, free links, attachment state, overhead access, incoming collision shapes and slide clearance. It can seat the unloaded telescopic wrist. The other links take the existing station's working pose. It exchanges the bodies using the real retainers, probes both backings, reinstalls the bolts and refreshes the joint graph. A failed probe triggers refitting of the original bodies. The stand has no animated handling robot or continuous swept transfer across the room. The ordinary stock, joint, latch and charge records remain authoritative.

The Q menu test stages only Otis at the fascia, uses the terminal and range-checked E interaction, emits real menu button signals and then exercises the service API for repeated exchanges. It restores a partly extended wrist from serialized world data and verifies the original four serials. The three service walks use the production stand with synthetic Pilot inputs. The specialist fixture stages specimens at the live jaws. It uses engineering contact for precise repeatability and normal mode for the remapped magnet. The 2.49 kg rod moved about 57 mm on the PA-1. MA-1 supported 11.28 kg, rejected the Uni-Bolt and released the bar on outage. RA-1 rejected that 11.28 kg block at full extension and pulled the 2.49 kg rod back.

The Technician test deliberately substitutes TA-1 on one shoulder of a BP-04 Hall N jig. It repeats both handed presentations, dry gap, fastener endpoints and recovery with the live gun. The demonstrated powered implement is the Uni-Bolt. The Technician has no virtual cargo jaw. MA-1 uses a positive list of the existing steel scrap catalog. Unspecified materials and electrical equipment stay ineligible. PA-1 and RA-1 are cargo jaws with limited control access. Fixed support, climbing and general tool use stay with the general hands. The existing grip, tool, climb, dock, cockpit and camera suites still run.

Use a clean checkout and a disposable XDG profile. The full suite starts with an editor import. The optional Sprint stress run below is a known failing release phase. Preserve the result separately from the strict 72-tick Sprint trial.

```bash
profile="$(mktemp -d)"
export XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache" XDG_CONFIG_HOME="$profile/config"
godot --version
bash tests/validate.sh
function replay_equipment() {
  local fixture="$1"
  shift
  godot --headless --fixed-fps 60 --path . --script "tests/fixtures/rd030b77/$fixture.gd" "$@"
}
replay_equipment service
replay_equipment specialist
OPPOSITE=1 replay_equipment technician
replay_equipment legs_service
replay_equipment grapple
replay_equipment grapple_mixed
replay_equipment grapple_limits
replay_equipment fork -- department
replay_equipment fork_limits -- overload
replay_equipment legs -- LW-2H
```

### Native acceptance remains open

- [ ] Find Q from the starting rack. Read model labels, mark orientation, align the reach reticle and rebind a key. Check leg and arm clearance, overlays and audio at normal viewing distance.
- [ ] Swap both general hands and both legs. Inspect the removed stock and enter Pilot. Exit, save, Continue and restore the original four serials. Test an occupied station and an unpowered carrier.
- [ ] Use the small rod, magnet, reach slide and gun on both sides. Check ordinary climbing, pouch, dock, socket, belt, gimbal and crosshair handling with WA-1.
- [ ] Retrieve the case and try the two-line hoist, brake, Continue, release and recovery. Verify slack and sight lines at the landing. Test unloaded disconnect before trying a suspended load.
- [ ] Drive R into the pallet, turn, stop, set down and withdraw. Repeat with fresh stock. Try the single tine and walk T in a separate clear lane.
- [ ] Check playability, input latency and frame cost on the Dell. Verify the B.7.6 battery exchange and legacy checkpoints again after integration.

### Carry-forward

Stock LW-2 remains slower than Otis. Preserve the B.7.5 slip, penetration, seam falls and long-route misses, LR-1 skid, loaded LD-3 turns and LS-2 startup. B.7.6 flat-power refits missed the strict stopping limits. Sprint still tips on a separate 108-tick release in the +Z trial on both this code and its parent. The new legs keep their distinct support and power limits. Studio renders show supplied meshes and recorded transforms. A headless run cannot settle native appearance, feel or sound.

Keep Class II WA-2 Tradesman, CA-2 parallel clamp, GA-2 recovery winch, HA-2 heavy handler, FA-2 fabricator and XA-2 multistage reach as design notes. Class III CA-3 crusher, HA-3 heavy manipulator, EX-3 excavator, MG-3 salvage magnet and WB-3 impact arm remain deferred. So do LC-2 climbing feet, LM-2 magnetic soles, LP-3 pillars, LT-2 stilts, LH-1 retractable rollers, articulated waist, pelvis and shoulders, telescoping spine, counterweight, turntable, outriggers, joint locks, wrist receivers, mobile power banks and auxiliary distribution. IV/V remain reserved. Keep B.8 crane rigging and table restraints, B.9 ranged fastening, C damage and repair, D chassis transfer and E autonomous fabrication separate.

## Track B handoff

Against infrastructure draft #55 at `36b6bf4933afc43be03b8dabdc4f3a0c5bd4d4b6` the only shared path is [tests/validate.sh](../../tests/validate.sh). Retain the Track B driver and append the B.7.6 block once, then all fourteen literal B.7.7 launches, including both hands and both adverse load cases. No new parser flags. Add the [prior categories](../rd030b76/README.md) plus the following lines. Save-roundtrip fixtures perform their own world reloads in process.

```text
mechanical rd030b77/models
mechanical rd030b77/specialist
save rd030b77/service
mechanical rd030b77/technician
mechanical rd030b77/legs
mechanical rd030b77/legs_service
save rd030b77/grapple
mechanical rd030b77/grapple_limits
mechanical rd030b77/grapple_mixed
save rd030b77/fork
mechanical rd030b77/fork_limits
mechanical rd030b77/fork_walker
```

The `oem` extension stores measured RA-1 `extension`, optional retained GA-1 `line` and FL-3 `fork_locked` alongside physical link poses. The optional entity collection flag `grapple_lane` reconstructs the beam once. Fork marks derive from installed hardware. Key bindings go in `user://oem_controls.cfg`. No global format bump. Keep the specialized world validation and physical endpoint checks when combining loaders. The service panel uses one interaction menu branch and existing pilot help. The jig assembler accepts an optional search strip for R/T. The starter test now requires 73 lifts and the original hand test still runs all six legacy cartridges. Run a fresh integrated suite before accepting either track. Old revisions cannot load the new articles. Restore the backed-up profile when rolling back.
