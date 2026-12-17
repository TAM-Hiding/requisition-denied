# Uni-Bolt aiming

The parent Hall M carrier test at `8fb6db72` acquired the front plate through the OC-3, drew the UD-1 tool and held RMB. The HUD was already centered in this run. The unsupported assumption was that the barrel pointed along the camera ray. Sampling every ten physics ticks after zoom produced these perpendicular distances from the intended surface point to the actual bore line, in mm.

| Tick after zoom | 10 | 20 | 30 | 40 | 50 | 60 |
|---|---:|---:|---:|---:|---:|---:|
| Parent miss | 31.26 | 31.24 | 31.24 | 31.25 | 31.25 | 31.25 |

The old reticle could also inherit an earlier prone projection upon entering pilot. The pilot now explicitly resets the HUD center every frame. The parent run did not reproduce a pixel offset.

## Controls and implementation

E equips the loose gun or promotes the selected cargo grip. G alone leaves it inert in player controls. The active equipped arm tracks the reticle even without RMB. Holding RMB zooms and raises the arm. In chase, hold RMB to move the sight independently of the orbit. Release RMB and move the mouse to orbit around an obstruction. The wheel changes chase distance. The installed optic still needs a clear line of sight. Wait for **Ready to install** or **Remove bolt** before clicking LMB. A blocked wrist, a blocked muzzle or an unreachable target can each prevent a shot. Move the cart or change viewpoint to clear the path.

Otis and OEM optics use the same viewport projection and the same third-person visibility check. Otis keeps the established eye ray and separate prone clearance path. The stock sight pose and blend timing also drive the wrist lift at reduced travel. The arm solves the transverse muzzle offset from its wrist pivot before sending a goal to the motor controller. On the trigger tick the live grip, intended surface, bore alignment, carrier, operator and intervening bodies are checked again. Installation requires the physical muzzle transaction to hit the intended member within 10 mm of the requested point. Removal uses the existing head selection radius and the same member check. Stock mode timing, serialized magazine transitions, removal, grade and refill commands use FasteningTool on both operators. The construct's supply comes from the installed rack.

## Headless measurements

Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b72/aim.gd` with the Godot 4.8 executable. The machine trial enters via the VC menu and sends viewport events, including E, RMB, C, wheel, Ctrl+2, LMB, R and 1. The fixture adds a second OC-3 with an ordinary bolt on the rear deck, switches removal to Toggle and uses mouse feedback to center the painted pads. It does not write a gun, arm or carrier transform. It tests the same high center, low left and middle-height right surfaces in each view. A rear stop, a muzzle-only obstruction and Otis standing in the chase line must all reject shots. After orbiting clear of Otis the far pad must work.

The human comparison stages Otis at three clear foot positions and sets his view toward the same pads. It equips the original workshop gun through his equipment controller and sends tool actions through the interaction UI. These are controlled comparisons, not a walking or native mouse test. Reticle error is measured in viewport pixels at the HUD center or the projected rear prong for first-person ADS. Surface error is the actual installed bolt head's distance from the optical hit. Range starts at the muzzle for the machine and at the eye for standing Otis. All rows require installation and recovery of the same serial.

| View | Viewport | Range m, near / middle / far | Peak reticle error px | Surface error mm, near / middle / far |
|---|---|---|---:|---|
| OC-3 primary, RMB | 1280 × 720 | 0.653 / 1.631 / 2.148 | 0.000 | 0.589 / 2.159 / 0.673 |
| Chase, zoom + RMB | 1280 × 800 | 0.653 / 1.631 / 2.148 | 0.000 | 0.442 / 0.446 / 0.376 |
| OC-3 offset, hip | 1280 × 800 | 0.647 / 1.630 / 2.132 | 0.000 | 0.750 / 1.196 / 0.817 |
| Otis, first-person ADS | 1280 × 720 | 1.664 / 2.238 / 2.691 | 0.002 | 0.001 / 0.000 / 0.000 |
| Otis, shoulder | 1280 × 800 | 1.668 / 2.240 / 2.691 | 0.000 | 0.000 / 0.002 / 0.001 |

One fixed-step run passed 96 checks and 15 install/remove cycles. Values describe that run. Physics settling can vary between runs. Pixel readings are geometry checks. Rendered visibility and subjective handling still need a native pass.
