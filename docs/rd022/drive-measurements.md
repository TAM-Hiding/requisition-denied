# Physical drive measurements

The 202.86 kg production reference carrier was assembled with twelve ordinary Uni-Bolts on the Hall delivery pad. The 60 Hz test drove the installed cluster and sampled the Jolt center of mass, wheel patch forces and battery meters. The camera recording uses the same reference build in the running Hall. Its stereo export adds 9 dB of gain.

[Watch the carrier strafe, reverse, turn and brake](review/transport-maneuvers.mp4) · [Read the numerical results](review/drive-metrics.json)

| Trial | Measured result |
|---|---|
| Forward for 1.67 s | 0.804 m forward, 0.799 m/s final, less than 1 mm sideways |
| Strafe right for 1.67 s | 0.824 m right, 0.817 m/s final, 0.037° yaw drift |
| Turn in place for 1.67 s | 88.79° clockwise or counterclockwise, less than 1 mm center displacement |
| Forward from rest for 0.267 s | 0.206 m/s unoccupied, 0.183 m/s carrying an unsecured 24 kg battery on the rear plate, 0.147 m/s with 88 kg in the seat |
| Unsecured cargo | The rear pack shifted 1.3 mm in the acceleration trial. The four normal loads ranged from 533 to 579 N. Only the original installed pack supplied current. |
| Low-grip surface | Peak transmitted tangential force fell from 252 N on the slab to 19 N on a 0.012-friction test surface. Upright wheels entirely above the floor transmitted 0 N. |
| Relocated wheel | After moving one wheel 110 mm laterally and 45 mm longitudinally and reinstalling its bolt, the carrier strafed 0.410 m and turned 11.85° in 1.08 s. An inverted wheel reported an orientation fault. |
| Mixed batteries | A Stage II pack bolted beside the Stage I pack raised the peak electrical input from 240 W to 916 W. During the 0.75 s trial the packs delivered 0.1218 Wh and 0.0244 Wh respectively. |
| Braking and obstruction | Braking reduced the speed after combined motion to 0.015 m/s in 1.67 s. A separate wall collision stopped the vehicle with the motors still pushing. The collision produced a larger acceleration transient than motor thrust. |

The remaining cases cover reverse, left, combined commands on a rotated chassis, complete depletion, independent simultaneous vehicles, cutoff after a wheel bolt shears, conflicting controllers, detached batteries, disassembly and seated lifting mass. To reproduce, run `godot --headless --fixed-fps 60 --script tests/validate_vehicle_drive.gd -- --metrics=/tmp/drive.json`. The 49 assertions passed on Godot 4.7.2.

## Force and energy model

The manager caches actual fastener islands after topology or component lifecycle changes. A cluster defines forward, right and yaw. Each contacted wheel contributes a wrench column consisting of its roller-axis direction and its moment arm about the physical center of mass. A regularized three-axis solve allocates force to the installed geometry. Missing directions have reduced authority. A pair of clusters inhibits propulsion on the shared island.

A short contact ray runs down the local wheel frame. Up to 16 mm of compliant radial tread surrounds the solid Jolt collision shape. Relative patch velocity, normal direction, radial deflection and effective supported mass determine normal support. Traction is limited by that normal force, surface friction and the wheel's motor rating. On a loose support the patch applies equal and opposite forces. A caster can support weight but contributes no drive force. The model excludes independent roller bearings, powered steering joints, intentional adhesion and high-fidelity tire deformation.

Drive losses include a 4 W controller standby draw, motor copper losses, free-running wheel losses, and mechanical work at 80% conversion efficiency. Each pack's per-tick supply is limited by its continuous rating and remaining watt-hours. Compatible packs share draw in proportion to available power. The model has no regeneration or temporary boost. Structural membership supplies the electrical connection. Component charge stays with the physical pack on removal.

A seated rider adds actual inertial mass to the solver root. A gravity moment accounts for seating away from the center, and crane mass queries include that rider once. As the tires take load, the chassis uses rolling resistance and reduced linear damping. The manager restores the original stock properties on release. Rated motion, traction and power remain bounded; a top-heavy chassis can roll or lose wheel contact.
