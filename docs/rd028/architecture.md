# RD-028 · Physical machines

[Run the Engineering Test Hall trial](README.md) on Godot 4.8 stable. The cart is the first consumer of this interface. Building one by hand or using the delivery jig produces the same kind of assembly.

## Membership and identity

`Facility.machines` exposes a `MachineNetwork` for one world. Call `describe(body)` for a fresh snapshot from any member, including ordinary stock. Read `members`, `roles`, `machine_id`, `clusters`, `cluster_id`, `controlled`, `owner`, `capabilities` and `status` separately. Treat these values as observations. Never save the snapshot.

* `members_of` delegates to FasteningSystem. `assemblies()` visits each physics root containing a MachineComponent once. A wheel touching a deck and a battery lying on it contribute nothing to that deck. Future joints must participate in the same connected-members, physics-root and topology-revision contract, including removal and failure.
* Every part keeps its world ID. The assembly takes its name from the lowest natural stock serial among structural members, then other non-module IDs, then module IDs. Changing solver roots, remounting a cluster and replacing batteries on a stock frame preserve its name. A split keeps the name on the side containing the reference part. A join elects a single reference again. Removing that part or adding older structural stock can change the name. Module-only builds have no fixed frame reference.
* The physical VC-1 retains its own ID. A lone loose cluster, a failed cluster or a missing controller grants no command authority. Two or more installed clusters lock out **all** commands, even if one is broken. Inspect the IDs and detach extras. Passive structures and charged packs still exist independently.
* MachineComponent holds the role, stage, condition interface and energy fields. VehicleModule supplies the existing articles. Register capability callbacks on the Facility network and resolve ownership after capabilities are known. Only the drive adapter interprets the wheel arrangement. A powered controller without wheels still has Control.

## Power and motion

| Stage | Pack mass | Energy | Output | Motor rating | Wheel force limit |
| --- | ---: | ---: | ---: | ---: | ---: |
| I | 8 kg | 180 Wh | 400 W | 300 W | 125 N |
| II | 24 kg | 720 Wh | 1,200 W | 800 W | 350 N |
| III | 74 kg | 2,400 Wh | 4,500 W | 2,000 W | 900 N |

Mixed stages work. For each physics step MachinePower limits each healthy pack to the lesser of rated watts and remaining Wh × 3,600 / step seconds. A broken pack retains its charge and supplies zero. Total output above 4 W enables control with one healthy installed cluster. Standby costs up to 4 W even on an anchored frame. Diagnostics show current supply and the last step's requested and delivered watts.

VehicleDrive currently schedules the single bank debit per connected domain. It budgets standby, motor idle, mechanical work and winding losses, then MachinePower shares delivered Wh in proportion to each pack's sustainable output. Additional consumers must share the same allocation before debit. No wiring, conversion losses between packs or regeneration are modeled.

Drive readiness additionally requires a movable chassis and healthy, correctly oriented wheels. Rank, contact, load, traction and roller geometry determine actual motion. An airborne machine can retain the capability without traction. Diagnostics distinguish available electrical power from drive readiness. A topology revision clears short-lived inputs. Active routes depend on the same chassis reference and viable drive. After a loss of authority, check the assembly and explicitly resume a paused route. Direct control takes precedence.

## Persistence and verification

RD-019 continues to validate and save the physical articles, serials, cell charge, fastening records, parking state, seat and route data. The existing vehicle module record format remains unchanged. Continue rebuilds membership, power and capabilities from restored parts. Route bindings are reconstructed from the restored chassis. Held inputs are transient.

Run `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh` from the repository root. For focused runs, import first using the headless editor, then use the RD-028 commands in that script with a disposable XDG data directory. Run both persistence commands as separate processes with the same profile.

* `tests/validate_machine_network.gd` strips and rebuilds a physical frame, tests failure and repair, then joins and separates powered assemblies.
* `tests/fixtures/rd028/inspection.gd` checks the interaction panel, ownership, lost power and a route on a split chassis.
* `tests/fixtures/rd028/persistence.gd` checks a custom build, swapped controller, a sheared connection, detached parts, cold Continue and re-save.
