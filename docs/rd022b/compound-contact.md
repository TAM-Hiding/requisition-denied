# Deck plates and fabricated supports

On the accepted RD-022A build, a loose 18 mm deck plate settled 10.89 mm inside a free three-tube frame. A 40 mm drop onto a fixed frame produced 11.14 mm of persistent overlap. Both cases now settle within 0.001 mm of the steel surface. The loose plate and the frame retain independent rigid-body motion.

| Accepted frame | Corrected frame |
|---|---|
| ![Thin plate partially embedded in the tube tops](contact/free-frame-before.webp) | ![Full thickness of the plate visible on top of the tubes](contact/free-frame-after.webp) |

## Cause and correction

The individual square tube carries four box colliders and requests one reported contact. Round tubing uses twelve convex wall segments. Uni-Bolt assembly copied those exact shape resources into the solver root and preserved the shape-owner poses. In the measured assemblies the maximum discrepancy between source and copied shape origins was 0.0012 mm. The highest rendered and collision vertices differed by less than 0.00002 mm over the tested rail orientations.

The former dominant plate root requested zero contact points after absorbing its protected followers. The simulated compound consequently used reduced Jolt contact manifolds. Turning on one reported point on the solver root alone eliminated the several-millimetre overlap in the same scene. The production change transfers that contact mode when an island contains an existing protected member or a stock deck plate. This also covers static scenery that owns attached stock. Extracting the last qualifying connection restores the original solver setting. Individual loose flat plates keep their original zero-report setting. Material dimensions, geometry, global collision margins, solver frequency and contact callbacks retain their previous values.

## Measurements

Godot 4.7.2, Jolt, 60 Hz. The fixture fabricated each frame with actual catalog parts and Uni-Bolts. Frame yaw was 17.8°. Plates were released from 2 mm unless otherwise specified. At every physics tick the test sampled the plate's transformed lower plane at points on the support face within its footprint. The loaded contact region moved with the underlying body. The observations cover three seconds, including the final half-second's maximum gap variation. Negative final gaps indicate overlap. Values below are millimetres.

| Support and action | Prior peak depth | Revised peak depth | Prior final gap | Revised final gap |
|---|---:|---:|---:|---:|
| One flat bar | 0.089 | 0.089 | −0.061 | −0.061 |
| Two / three flat bars | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Two / three angle flanges | 0.005 / 0.005 | <0.001 | −0.003 / −0.003 | <0.001 |
| Two / three square tubes | 6.103 / 6.139 | <0.001 | −6.103 / −6.139 | <0.001 |
| Two / three round tubes | 6.573 / 6.781 | <0.001 | −6.573 / −6.781 | <0.001 |
| Free three-tube frame | 10.892 | <0.001 | −10.891 | <0.001 |
| Vertical flat members under normal load | <0.001 | <0.001 | +0.001 | +0.001 |
| Adjacent plates on three tubes | 6.138 / 6.158 | <0.001 | −6.138 / −6.158 | <0.001 |
| Tangential release at 0.18 m/s | 10.698 | <0.001 | −10.698 | <0.001 |
| 40 mm drop | 11.141 | <0.001 | −11.141 | <0.001 |
| Solid block on tube bolted to static scenery | 0.090 | <0.001 | −0.090 | <0.001 |
| Powered Stage I vehicle on its wheels | 1.000 | <0.001 | −0.799 | +0.001 |
| Same vehicle during a 0.92 m two-leg crane lift | 5.583 | <0.001 | −4.979 | +0.029 |
| Manually fabricated Stage II chassis | 0.033 | 0.034 | −0.033 | −0.034 |

The released plate slept after 0.48 s on the ordinary fabrication frames, or 0.57 s following the 40 mm drop. The latter reached its 2 mm band by 0.067 s. The tangential release slid 2.20 mm before stopping. During the powered lift the plate travelled 1.28 mm in the deck plane, returned to the 2 mm band by 0.80 s, and showed 0.0023 mm of final gap variation. The custom chassis remained on four real Stage II wheel suspensions, with 0.0069 mm of final gap variation.

## Processing cost

The stress fixture keeps twelve three-tube frames and their loose plates awake, for 24 simulated bodies and 36 real bolts. Three alternating pinned-core headless runs per build used a 180-step warmup and five 360-step timing batches. Median elapsed time per fixed frame increased from **1.367 to 1.890 ms** (+0.523 ms, 38%). This is a test-process frame measurement with active contacts throughout. The production manager selects the contact mode only when bolt topology changes. The ordinary frame trials confirm that released stock can still sleep.

The [accepted samples](contact/before.json), [candidate samples](contact/after.json) and [timing batches](contact/frame-times.json) retain the measurements. Reproduce the contact matrix and the awake-body benchmark with:

```sh
godot --headless --fixed-fps 60 --script tests/validate_compound_surfaces.gd -- --metrics=/tmp/contacts.json
godot --headless --fixed-fps 60 --script tests/benchmark_compound_surfaces.gd
```
