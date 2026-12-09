# Mating against a wheeled chassis

A free chassis can serve as a fabrication surface. Select **Park** at the control cluster, hold **G** to pick up the part and press **J** while looking at the intended mounting face. Slide along the face and use the middle mouse button to twist. If a flange encounters another member, move the part clear of that member before aiming the Uni-Bolt. The first trigger can draw the loose workpiece into contact. A second bolt reinforces the established joint at its current pose. **Ctrl** bypasses alignment for deliberate free positioning.

## Reproduction

On RD-022B commit `98f11fc`, a plate mated to an unobstructed vertical surface aligned at a 0.50 mm gap on both test carts, with less than 0.01 mm chassis travel. Adding a bolted flat bar beside the attachment location exposed a different response. The eye could still see the target face while the full width of the held plate stopped against the bar. The solver passed the unfulfilled alignment correction into the ordinary push controller on every physics tick. The vehicle rolled and turned under that pressure, and the subsequent Uni-Bolt shot missed its backing.

In RD-022C the complete held shape still follows the swept collision checks. Closing a mounting gap and tracking a moving target contribute zero active pushing force. A deliberate tangential movement of the operator's aim can apply contact pressure up to 2.5% of the normal precision-contact budget. Holding the tool in aim-down-sights pins the workpiece without applying corrective impulses. Ordinary free placement retains its physical push, and wheel contact, gravity and newly installed mass continue to affect the assembly.

## Measured results

Godot 4.7.2 and Jolt ran at 60 physics ticks/s. On each vehicle, the test installed a real 320 mm reinforcing bar on the seat back, grabbed a 280 mm plate, then moved the reticle 120 mm across that face toward the bar. Chassis displacement is peak movement of the original solver body's origin over 120 ticks. Rotation is the maximum change of its orientation. The Stage II chassis was constructed from four separate wheels, rails, crossmembers and deck plates. RD-022B used its existing inactive vehicle state.

| Build and configuration | Reference displacement | Custom displacement | Peak applied impulse per tick, reference / custom |
| --- | ---: | ---: | ---: |
| RD-022B, free placement | 311.9 mm | 316.8 mm | 4.63 / 4.63 N·s |
| RD-022B, J | 64.4 mm | 100.0 mm | 4.63 / 4.63 N·s |
| RD-022C, Neutral, free placement | 331.1 mm | 337.0 mm | 4.63 / 4.63 N·s |
| RD-022C, Parked, free placement | 4.73 mm | 4.39 mm | 4.63 / 4.63 N·s |
| RD-022C, Neutral, J | 0.044 mm | 0.030 mm | 0.00 / 0.00 N·s |
| RD-022C, Parked, J | 0.057 mm | 0.048 mm | 0.00 / 0.00 N·s |

The old J pulse of 4.63 N·s corresponds to roughly 278 N averaged over one physics tick. It rotated the reference cart 6.52° and the custom chassis 6.58°. On the revised J approach both remained within 0.04° of their starting orientation. After withdrawing from the obstructing bar, both plates reached a valid gap of approximately 0.50 mm. Across all four assisted trials the first shot seated the held steel, the target retained its pose during installation, and the second shot consumed one more bolt without changing the relative geometry.

These measurements describe fitting a plate on level concrete. A heavy or off-center installation still changes the vehicle's physical loading. Neutral remains appropriate for pushing or towing, and parking traction can yield under larger forces.

[Mounted plate during alignment](mating-face.webp) · [Two-bolt installation on the custom chassis](mating-fastened.webp) · [Executable comparison](../../tests/validate_mating_contact.gd)
