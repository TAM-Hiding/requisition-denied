# B.7.6 · Power and load limits

Aim at a part, tap **E** and choose **Machine Diagnostics**. The first line identifies the individual article and its service class. Check the pack or actuator, the total installed mass, then the supply and margin. The reading is a snapshot. Reopen it after a swap.

**Lower suspended cargo before unplugging.** The existing spring-loaded joint brakes resist motion. A powered grasp releases when the pilot loses the optical link. It cannot hold cargo after the last pack leaves. The loose article retains its momentum and falls. Check for moving equipment before approaching it.

## Catalog mapping

| Class | Stock and legacy articles | Flat packs and receivers |
|---|---|---|
| I · General service | Otis reference, AW-2 Wayfarer, LW-1, LW-2, RF-I, AF-12, BP-I, BS-I, VC-1, CS-1, MW-I, OS-1, CS-1 caster, LE-15, OC-1, OC-3, OH-I | BP-01 Micro, BP-02 Compact and matching BS-01/02 |
| II · Industrial service | RF-II, AF-23, MA-2, LS-2, LW-3, LW-2H Sprint, RC-8, LR-1, BP-II, BP-II S, BS-II, MW-II, OH-II | BP-03 Service, BP-04 Industrial and BS-03/04 |
| III · Heavy handling | RF-III, MA-3, LD-3, BP-III, BS-III, MW-III, OH-III | BP-05 Heavy and BS-05 |
| IV · Shipyard machinery | Reserved | — |
| V · Experimental | Reserved | — |

The two existing CS-1 articles retain distinct recipes `oem_socket_vc` and `veh_caster`. Similarly `veh_battery_1` (BP-I) differs from `oem_bp_01` (BP-01). Original `battery_sprint`, old BS trays, direct mounting holes and serials remain in service. The AW-2 model retains its `oem_arm_wayfarer_*` IDs. No second WA-1 has been introduced here.

Class describes the work family. A suffix or a flange stage can differ from the service class. The Class I reference uses the Otis-pattern hardware already in the shop. Two 360 W LW-2 legs, two 165 W AW-2 hands, a 6 W OH-I and a 4 W VC-1 total 1,060 W. An existing 1,200 W BP-II or a 1,400 W Compact covers this use. Stock Otis retains his controller and speed. Sprint uses two 3,000 W legs and reaches 6,340 W on the same supporting equipment. A BP-II S can sustain that. A Service cassette cannot.

The bolt ray, backing material, load path and keyed contacts decide fit. The installed motors and grip ratings govern effort. The bench bolts a Class III MA-3 onto the crown of an RF-I cradle with a Micro, a VC-1 and a steel base. The arm remains rated for 110 kg. The 107.2 kg assembly requests 554 W for one full-rate pose. A cool Micro can meet this. After the peak allowance is spent the motor gets 496 of 550 W and a new full-power test pose is refused. This bench checks fit and allocation. Structural stability during a 110 kg lift is a separate question.

## How the meter works

- **Idle** includes the healthy controller's 4 W standby and fitted working optics. The active balance solver adds a variable stance load to the live reading. **Rated** sums idle and working limb and wheel nameplates. Margin subtracts that rating from sustainable supply. A negative margin can still support individual operations. Actual wheel current depends on contact, speed, copper loss, slip and braking.
- **Demand** is the last physics tick's request before limiting. **Delivered** is the single debit after allocation. The controller, optics, requested OEM motors and then wheel drive share the bank. Starved motors get proportional effort. Stored Wh includes isolated or failed articles still physically in the assembly. When the online amount differs the panel flags it. A loose flat pack shows its own charge with zero available output.
- **Peak** reports the combined rating of online cells and seconds until the first one reaches its limit at that rate. The 5 s reserve on each new pack is a gameplay model for converter heating. Half the excess over continuous output consumes the reserve in 10 s. Spare continuous capacity restores 0.1 peak seconds per unloaded second, scaled by unused fraction. Recovery runs during bank operation. A loose pack retains its reserve. The charge meter never receives this thermal allowance as energy.
- Share steady demand in proportion to usable continuous watts. Once that budget is used, divide the excess by remaining boost headroom. The last partial tick respects available Wh and remaining peak time. Contact failure, a stale topology, duplicate references or a removed cassette cannot add watts. Inspecting the circuit cannot consume energy or cool the converters.
- `charge_wh` and `peak_used_s` travel with the pack. Legacy packs have no boost timer. Receiver ownership derives from the physical latch. The gauge follows charge changes including restore. The existing development recharge command fills Wh only.

## Discharge traces

The scripted bench uses a bolted steel plate, direct bolts on the legacy packs and a drilled receiver plus latch on every flat pack. The production bank debits constant loads at 1/60 s intervals between simulation frames. Time below is accumulated electrical time through the last partial interval. In-game driving duration varies with duty. The first four traces agree with the parent at `15a4c982340db0a19b06f75b69a952c062957206`.

| Article | Start Wh | Continuous W | 5 s peak W | Test load W | Wh at 60 s | Wh at 300 s | End s |
|---|---:|---:|---:|---:|---:|---:|---:|
| BP-I | 180 | 400 | — | 400 | 173.33 | 146.67 | 1,620 |
| BP-II | 720 | 1,200 | — | 1,200 | 700.00 | 620.00 | 2,160 |
| BP-III | 2,400 | 4,500 | — | 4,500 | 2,325.00 | 2,025.00 | 1,920 |
| BP-II S | 720 | 7,000 | — | 7,000 | 603.33 | 136.67 | 370.30 |
| Micro | 250 | 500 | 750 | 400 | 243.33 | 216.67 | 2,250 |
| Compact | 750 | 1,400 | 2,000 | 1,200 | 730.00 | 650.00 | 2,250 |
| Service | 2,000 | 3,500 | 5,000 | 3,500 | 1,941.67 | 1,708.33 | 2,057.15 |
| Industrial | 5,000 | 8,000 | 12,000 | 7,000 | 4,883.33 | 4,416.67 | 2,571.43 |
| Heavy | 12,000 | 20,000 | 30,000 | 4,500 | 11,925.00 | 11,625.00 | 9,600 |

Micro and Compact cover the first two traction loads with reserve. Industrial covers the 7 kW Sprint and Heavy covers BP-III for five times the measured duration. Service is an intermediate choice. Large banks add real mass and can overload a small carrier.

**Unequal bank.** After a 1 s debit at 4,900 W the Compact and Service pair supplied 7,000 W against a 9,000 W request. At ticks 1, 150 and 300, remaining energy measured 2,748.60648, 2,743.77778 and 2,738.91667 Wh, with 4.983, 2.500 and 0.000 full-peak seconds left. The next tick was limited to 4,900 W. After 10 s idle, the next 2 s interval averaged 5,950 W. Disconnect and re-seat retained charge and converter state. A broken Compact receiver left only 3,500 W.

**Loss of the last pack.** The fixture replaces Mantis's direct pack with a bolted BS-02 and latched Compact, stages two 11.28 kg steel articles at the jaws and uses pilot grip inputs. The 289.36 kg carrier drew 14 W at idle and 374 W with both MA-2 arms working. Opening the physical latch via the service API caused no immediate cargo velocity change. After 15 physics ticks the articles had descended 342 and 342 mm. All six arm joints commanded zero work. The parked carrier stayed within 25 mm, reconnected with unchanged Wh and did not reacquire the load. The diagnostic panel occupied 500 × 478 px at 1280 × 720 in this setup. The fixture stages the panel and checks layout. Live input feel and other native display sizes remain open.

## Reproduce

From a freshly imported checkout with a temporary XDG profile and Godot 4.8 stable, run the following commands. The regular electrical check uses one-second discharge intervals and 60 Hz burst checks. The longer second command reproduces the discharge table. The outage fixture runs real Jolt physics at 60 Hz.

```bash
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/power.gd
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/power.gd -- --ticks
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/power_loss.gd
```
