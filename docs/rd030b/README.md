# RD-030B · Build and pilot a machine

Godot 4.8 stable, Jolt. This is a Linux operator test. Otis remains in the Hall. Use a separate profile for experiments and keep that same profile on **both** launches. Changing the data directory changes the world shown by Continue.

```bash
git fetch origin feature/rd-030b-functional-articulation
git switch feature/rd-030b-functional-articulation
XDG_DATA_HOME="$HOME/.local/share/rd030b-trial" GODOT_BIN="$HOME/.local/bin/godot48" ./packaging/linux/launch
```

1. At the Hall robotics kiosk, choose **JIG → Service biped · two arms → Assemble prototype in Hall**. Leave the delivery strip clear. Inspect a camera or the VC-1 and choose **Pilot Machine · Development**.
2. Try WASD, Q/R or horizontal mouse, Alt, Shift and Space. Stop and inspect the ground contact readout. Ctrl+1–0 switches assigned cameras and Ctrl+Tab restores primary. Esc returns to Otis. Use **Rotate Forward 90°** on an idle VC-1 to change chassis heading clockwise from its local −Z axis.
3. Bring a small article to the jaw. Jog J/L, I/K and U/O. Watch for **At jaw**, use G for grip or release and E for local service. Tab changes arms and drops the current load. Try the three-arm plate with numbered views, then drive the wheeled service arm with a load.
4. Compare the powered digitigrade walker, fabricated biped, four-outrigger plate and radial machines. Then [build the ski biped](skis.md) from individual articles. Test a blocked limb, extra ballast, a disconnected pack and a second controller.
5. Exit piloting. At the administrative terminal choose **Checkpoint → SAVE FACILITY STATE**. Wait for **FACILITY STATE SAVED**. Exit completely, use the same launch command, Continue and inspect the moving attachments before saving again. [Checkpoint evidence and recovery precautions](checkpoint.md).

[Hall configurations](rigs.md) · [Moving attachments](links.md) · [Pilot and jaw controls](pilot.md) · [Gait and load trials](gait.md) · [Ski construction and independent review](skis.md)

## Mechanical and electrical boundaries

- FasteningSystem retains rigid groups for bolts, welds and socket latches. Each moving link has a serial derived from its cartridge and hinge index. A foot or spar remains the solver root of its own rigid group, including any attached stock. Rebuilding the fastener graph binds each hinge to the new parent solver. A rigid bridge across an existing bearing, two moving links in one island or direct anchoring of a moving link is rejected. Hinges can carry service power without becoming bolt or weld strength records.
- Precision lifting measures all connected solver masses, tests each collision shape in the lifted frame and carries the other islands at their captured offsets during the lift. Release restores physical motion. A supported floor drag leaves the joints active. The test uses the existing lift allowance.
- MachineNetwork traverses rigid and bearing connections in either direction. It visits each root once. Machine identity, controller identity, operator and solver remain independent. One working installed VC-1 is required. Competing controllers disable operation. Camera slots, assignments and heading survive a restart. Commands, grip and temporary ownership expire.
- MachinePower budgets 4 W standby, then the optics bank, then active actuator requests. Powered leg support reserves rated leg demand throughout piloting. A working arm or manual motion requests its rating once. Bench poses require full output. Pilot motor speed and torque share any shortfall proportionally. This is a conservative rated-load electrical model. Wheel losses and work use the remaining output. VehicleDrive debits the parallel battery bank once per machine per tick. The [domain test](../../tests/fixtures/rd030b/domain.gd) measures 4 W idle through three bearings, limits actuator supply to 25%, adds a conflicting controller, then disconnects the supply by unbolting its foot plate.
- A mixed machine sends the same heading and steering intent to leg and wheel controllers. The existing powered wheel solver requires wheels on the controller island. Legs require physical support. Both can contribute where grounded. The measured wheeled trial pairs wheels with an arm. Simultaneous wheel and leg traction has no dedicated tuning trial.

## Limits and follow-up

Ground motion uses contact-limited assistance with physical link travel. Expect tread slip, especially in lateral movement. Payload, support and clearance matter. Stage I pad diagnostics estimate capacity only. Active adhesion, wall and ceiling transitions require a contact and power budget through changing support planes. Round-bar welding remains deferred. RD-030C covers damage, repair and physical identity transfer.

Run `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh` for the consolidated suite. The final eight commands exercise the RD-030B fixtures, including separate checkpoint writer and reader processes. These headless trials stage some hardware and inputs. Native interaction feel and unconventional operator builds remain acceptance tests.

## Verification record

Headless Linux, Godot 4.8 stable `6b1d9928d`. Editor import succeeded. The combined validation run used isolated data directories for independent jobs, sharing a directory for each writer/reader pair. All 159 non-editor commands passed. The totals below use the latest result per fixture, including 43 focused reruns after integration, with no double counting. The crane recovery rerun passed all 68 checks and warned of eight ObjectDB instances at exit. This intermittent shutdown warning remains open.

| Fixture | Reported checks |
| --- | ---: |
| Existing suite including adapted physical limb and weld expectations | 13,631 |
| Bearing power domain and topology | 18 |
| Link limits, guards, contact and attachments | 86 |
| Kiosk rigs | 77 |
| Piloting, camera changes, three hands and mixed drive | 94 |
| Seven gait configurations | 172 |
| Hand-built runner chassis | 40 |
| Administrative checkpoint and cold Continue | 55 + 43 |
| **Total** | **14,216** |

The final ski run travelled 2.466 m forward with 68 mm cross-track drift in four seconds. The jaw moved three separate blocks 28.9, 31.1 and 29.6 mm and lifted a rod 73 mm on the service biped. On the wheeled rig the chassis travelled 275 mm and the load 258 mm forward. The load returned 321 mm from its turnaround point. See the [independent construction review](skis.md) for the seating issue found during integration and the limits of this evidence.
