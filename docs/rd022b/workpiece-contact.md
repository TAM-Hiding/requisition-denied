# Battery obstruction and precision placement

The RD-022A fixture reproduced one route to an unintended load transfer. A Stage I battery held 0.65 m above the chamber floor arrested two falling, bolted 45.57 kg stock plates. The plates stayed at rest on the battery until the operator released it. Their 893 N weight exceeded the remaining lift of even an unloaded nominal chassis. The held object retained ordinary world collision while frozen, so Jolt treated it as a fixed support. No battery-to-deck bolt was present. The independent custom-cart test did not recreate the reported overturn on the earlier build. The original incident remains unconfirmed.

## Matched operating trials

Godot 4.7.2 and Jolt ran at 60 physics ticks/s, with the same stock, mass, aim steps and fasteners on both builds. The custom assembly weighed 259.18 kg after detaching its 24 kg Stage II battery. The sequence maneuvered the battery between the wheel pairs, pressed upward against the deck, attempted rotation, withdrew and released it. Small variation is expected across runs.

| Measurement | RD-022A | RD-022B |
| --- | ---: | ---: |
| Custom chassis peak vertical rise | 0.32 mm | 0.74 mm |
| Custom chassis peak linear speed | 0.016 m/s | 0.267 m/s |
| Custom chassis peak acceleration | 0.44 m/s² | 1.20 m/s² |
| Custom chassis peak angular speed | 0.020 rad/s | 0.113 rad/s |
| Peak chassis translational energy | 0.034 J | 9.23 J |
| Largest applied operator contact impulse | Frozen solver contact | 7.92 N·s, equivalent to 475 N over one tick |
| Battery speed immediately after controlled release | 0 m/s | 0 m/s |
| Deck root height after 90 ticks, falling-deck trial | 0.849 m, battery still held | 0.178 m, battery dislodged |
| Peak deck speed during that fall | 1.93 m/s | 3.13 m/s |
| Peak deck translational energy during that fall | 170 J | 446 J |

The new lateral motion is a measurable push on the free wheels. The deck’s higher free-fall energy in the separate falling-deck test comes from traveling farther under gravity. The first sampled battery speed following dislodgement was 1.12 m/s after the physical impact. The baseline abrupt removal of the fixed support allowed the resting plates to fall another 0.67 m. Both versions ultimately settled within 1 mm of the same root height.

The held world article remains selectable by the eye and Uni-Bolt. The placement solver sweeps its actual shapes against Otis and surrounding material. During a lift, the world solver can no longer use that article as an immovable support. Pressing into loose stock applies one bounded impulse at the actual contact point per physics tick. Its vertical component is limited by Otis’s remaining lift after gear, grip leverage and workpiece mass. Precision contact uses one fifth of the deliberate floor-push rating for horizontal pressure and caps the requested contact speed at 0.18 m/s. This allows small parts to turn and free carts to roll. A closing load that would exceed a 45 ms stopping budget within the 35 mm contact shell can dislodge the article and restore physical contact before impact.

Shallow withdrawal follows the operator’s direction. A 1 mm input into a separating direction can relieve a 10 mm embed by 1 mm. Each accepted step remains within 25 mm, respects swept obstructions, avoids new shape owners, and either clears the article or reduces penetration. The existing 0.02 mm world-contact tolerance still admits a flush release. G and Escape both retain control of a still-overlapping world article. The operator can withdraw it without activating dynamics inside a solid. A successful release clears the owner and target and restores the original collision layers. The development overlay identifies the body receiving pressure and shows its applied impulse.

## Operator check

Hold G on a loose battery near the open end of a chassis. Guide it between the wheels, raise it against the underside, and attempt a rotation that would cross a member. Lower the battery before withdrawing, then tap G to release it and hold G to re-grab. A stuck article identifies the obstruction when release is refused. The same test sequence preserves an intentional service-stand anchor and a physical two-leg crane attachment. At high incoming speeds, the 35 mm look-ahead has a finite horizon. The measured trials cover normal fabrication motions and a falling stock assembly.

[Underdeck pressure](underdeck-pressure.webp) · [Withdrawal](underdeck-withdrawal.webp) · [Reproduction and measurements](../../tests/validate_wedged_workpiece.gd) · [Shallow contact regressions](../../tests/validate_fabrication_contacts.gd)
