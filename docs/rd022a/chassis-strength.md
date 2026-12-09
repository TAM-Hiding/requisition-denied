# Otis chassis handling

The ICF-01 now has a nominal unloaded lift of **75 kg**. Manufacturing tolerance gives new units 71.25–78.75 kg. Previously published format-v1 worlds upgrade the installed actuators when loaded. A legacy unit at the low, middle or high end of the old 36–44 kg range retains that position in the new range. Body mass, walking speed, acceleration and stability retain their original manufacturing values. The next save tags the current actuator revision.

The operator's free capacity subtracts the weight of the satchel, active hand and worn equipment, including their contents. A close two-handed grip enjoys full capacity inside a 0.35 m horizontal radius from the physical center of mass. Beyond that radius, divide capacity by one plus 0.42 times the additional distance in metres. Grab near the middle of long stock to reduce torque. Precision travel and turn response taper continuously with load. Chassis damage or equipment contributions can adjust rated lift and horizontal force independently.

## Floor and lift measurements

Tests used actual factory modules in a Facility with Jolt at 60 physics ticks per second. The nominal chassis retained its 0.40 kg empty thigh socket. The response multiplier applies to translation follow rate and trackball angular input. Vertical travel below is measured 25 ticks after aiming 0.8 m above the starting point. Geometry and the camera-relative hold distance affect that travel.

| Real workpiece | Mass, kg | Response | Vertical travel, m |
| --- | ---: | ---: | ---: |
| Stage I wheel | 6.40 | 0.940 | 0.604 |
| Stage I battery | 8.00 | 0.925 | 0.544 |
| Stage II wheel | 14.00 | 0.869 | 0.625 |
| Stage II battery | 24.00 | 0.775 | 0.539 |
| Stage III wheel | 33.00 | 0.690 | 0.644 |
| Reference chassis plate | 45.57 | 0.572 | 0.549 |
| Stage III battery | 74.00 | 0.306 | 0.484 |

Separate 15, 35 and 55 kg calibration articles reached 0.544, 0.541 and 0.531 m. The 75 kg article stayed on the floor with the socket fitted. Holstering the standard 3 kg tool leaves 71.60 kg free on the nominal unit, so the Stage III battery also needs floor handling with that loadout. A 55 kg calibration bar measuring 6.096 m long required floor support at the tested end grip and lifted from the center.

A deliberate G grab spends up to **1,450 N horizontally** on supported stock. Carried equipment reduces that force. The acceleration cap, surface friction, object mass and collisions bound actual motion. The unloaded handling cutoff is approximately 185 kg. On the chamber floor, the 95 kg test article moved 0.640 m away and 0.989 m back in two 80-tick command intervals, with less than 1 mm change in height. A 400 kg article required the crane. Incidental walking contacts use the existing separate traction budget. Support forces and vehicle rider loads use the real chassis and carried mass.

## Operator check

1. Use the rack to supply a chassis plate and a Stage III battery. Leave them clearance on a level floor.
2. Aim near the middle of the plate and hold G. Raise the view, use middle-button rotation, then tap G to place it.
3. Repeat with the battery. If the capacity readout reports a floor-supported grab, remove equipment or use the crane. Aim horizontally to push or pull floor-supported stock.
4. Open a pre-upgrade checkpoint. The personnel terminal's inventory page reports the revised maximum lift and the original chassis mass.

[Plate handling in the running Facility](plate-handling.webp) · [Live strength and migration regressions](../../tests/validate_strength_upgrade.gd)
