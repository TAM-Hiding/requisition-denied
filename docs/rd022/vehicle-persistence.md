# Vehicle checkpoints

The manual checkpoint and the development recovery file use the same format-v1 payload and validator. A manufactured part keeps its `RD-SCRAP-<serial>` ID when it is moved, detached, attached to another chassis, or restored. A control cluster does not mint an identity for its vehicle. Its current assembly is the set of workpieces connected through retained Uni-Bolts.

| Record | Saved state | Restore behavior |
| --- | --- | --- |
| Generated part | Existing stock serial, actual recipe, ownership, pose, condition and physical state | The original rack factory rebuilds the module. Recipe data determines handedness, stage, rated power, capacity, wheel radius and mounting geometry. |
| Battery | Charge on that battery's entity record, in Wh | Empty, partially discharged and full packs restore independently. Values must be finite and within that recipe's capacity. |
| Fabricated chassis and cargo | Each workpiece, bolt endpoint, per-body pose and motion | The fastener solver rebuilds the actual assembly, preserving attached cargo and loose cargo as separate cases. Recognition runs after the bodies and constraints exist. |
| Autonomous task | Controller ID, follow or destination mode, pause flag, target coordinates | The same controller retains its assignment, including when disconnected. The navigator checks current power, support and clearance before issuing commands. |
| Operator | Physical seat ID, connected controller ID and first-person or exterior camera | The actor's gear restores through the ordinary equipment system. The seat restores at its physical datum, with driving keys cleared and brakes applied. |

Save an occupied vehicle after bringing it to a stop. The seat and control cluster must still be connected. The acceptance thresholds are below 0.55 m/s of chassis travel and 0.45 rad/s of angular speed, with the seat's up direction at least 0.72 along world up. A tilted but safely occupied seat uses the seat's room location, even if the origin of the seated character extends below floor level. Manual throttle, yaw and designation clicks are transient.

The optional top-level `vehicles` table allows an earlier world to load with empty occupancy and no vehicle assignments. Once a world contains manufactured vehicle modules, that table is required. The disk validator checks recipe and module kind, serial uniqueness, battery energy, assignment targets, camera mode and actual seat-to-controller connectivity. A broken bolt in the service history cannot establish occupancy.

## Historical fixture and regressions

The preserved RD-021 checkpoint was published by Linux build `7f8a8c6` after restoring its RD-020A workshop, repairing the crane and registering a negative bridge endstop incident. It contains 56 original entity records, an existing fastened assembly, worn equipment and damaged machinery. Its SHA-256 is `cd03d90e6a9d16632ee1ddb3523f595c3902d275ae63ff96333631bb598f9140`.

- [Released RD-021 checkpoint](../../tests/fixtures/rd022/rd021-world-v1.json)
- [Seeded factory and persistence checks](../../tests/validate_vehicle_persistence.gd)
- [Independent main-menu cold-restart driver](../../tests/validate_vehicle_restart.py)

The seeded checks start with the published RD-021 file, manufacture every available module variant with independent charge and orientation, save to disk, and rebuild a fresh Facility. They also test malformed records and disconnected occupied seats.
