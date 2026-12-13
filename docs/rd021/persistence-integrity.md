# Worn equipment and OC-01 service records

## Reproduced failures

Both failures were reproduced against RD-020A commit `2bce1dc`, using the Facility's save and publication code on Godot 4.7.2/Linux. The operator's original checkpoint was unavailable.

| Case | Reproduction | Finding |
| --- | --- | --- |
| Worn utility belt | Equip the loaded service belt, leave Otis in place, then apply 1,125 four-pixel yaw increments through the locomotion controller. | The inherited X and Z basis columns both had squared length 0.9999788403511. The determinant was 0.9999788403511. Both belt velocities were zero. The worn body's global basis failed the rigid-pose comparison. |
| Crane service incident | Run four alternating endstop contacts through the horizontal travel controller. The final impact had side +1 and magnitude 1.21667 m/s. Save after the drive is damaged. | Live validation accepted the integer side. The staging file decoded it as float 1.0. Godot's membership test against the integer array `[-1, 1]` returned false. The axis passed with both its live StringName and decoded String representation. |

The old validator reported whichever affected worn item it encountered first. In the baseline traversal that was RD016-UHOL. Moving the worn belt ahead of its siblings without altering its pose, physics or ownership reproduced the exact terminal message `Invalid physical pose or velocity: RD016-BELT`. The crane's full Save returned `Invalid OC-01 service event.` when validating the staging file.

## Format-v1 ownership

| State | Authoritative data |
| --- | --- |
| Loose or fixed world body | World pose, mobility, motion, freeze and rotation lock. Fastened bodies use the solver root's point velocity. |
| Installed mechanical part | Named mount, compatible component and mating transform. The world-space mating datum remains available for fastener and rigging consistency checks. Installed parts are frozen. |
| Container contents | Owner ID, insertion order, packing flag and container-local packing pose. |
| Worn belt or integrated thigh socket | Authored identity and unique attachment role on Otis. |
| Belt-mounted pouch or holster | Parent belt ID, mounting cell and orientation. |
| Active hand | The single hand's equipment identity and its recorded return location. |

Format v1 retains its original fields. New captures write an identity pose and zero motion for owned inventory and equipment. Continue rebuilds them through the attachment and inventory operations. Legacy saves with valid world-space accessory snapshots still restore. Conflicting ownership, repeated mount cells, unresolved IDs, cycles and malformed loose-world physics remain errors.

Standing and prone turns now maintain an orthonormal basis. Otis's snapshot also projects small drift from a near-rigid frame, bounded to 0.001 on the determinant and on each basis-column correction. Loose bodies still require a finite position within the save bounds, a proper orthonormal orientation and finite, bounded velocities.

## Maintenance journal and diagnostics

A service record carries the axis name, signed direction, finite impact-speed magnitude, affected component IDs and fault description. JSON integral directions +1.0 and −1.0 restore as native integers. Fractional, zero, out-of-range and nonnumeric directions are rejected. The runtime journal normalizes component identifiers on restore. The journal, component conditions and pending impact count are independent so repair can clear current faults without erasing earlier incidents.

When a physical field or service event is invalid, the terminal identifies its record and field. The development log records validation stage, subsystem, ID, actual value and type, expectation and, for body fields, owner and attachment. The publisher still checks the staged data and checksum before atomic publication. Regression coverage compares both manual generations byte for byte after deliberate rejected saves.

Run `godot --headless --fixed-fps 60 --path . --script tests/validate_persistence_integrity.gd` from the repository root. The fixture saves a partial impact count, reloads it, produces a negative-side fault, repairs it, adds a positive-side fault and reloads again. It also checks a loaded worn belt, stale hidden-body velocity, invalid loose-body geometry and motion, malformed journal fields, and preservation of primary and backup.

Disk-backed generator checks remove both physical panel bolts, save, and restore the loose cover and bolt conditions. The staged validator rejects a detached panel with a retaining bolt, a bent configuration with zero initial bend, and an ordinary configuration with an initial bend. The same audit covered Aurora’s signed follower side and the integer-valued belt mount orientation.
