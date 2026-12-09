# Driving and local navigation

Hold **Shift** while seated to request one quarter of the current translation and turn rates. It works with forward, reverse, strafe, diagonal movement and yaw. Release Shift to return to normal demand. The motors still accelerate and brake the actual mass on its contacting wheels, so the speedometer changes progressively. **Space** applies the brake.

The lower edge lists the driving controls. In the upper right, **PRECISION** identifies the active modifier beside measured horizontal speed and drive status. Grounded wheels, assembly mass, traction, battery energy, actual and available electrical power, and faults remain visible. The center of the driving view is clear.

[Normal driving](driving/normal-drive.webp) · [Precision driving](driving/precision-drive.webp)

## Obstacle courses

A reference cart began moving toward a floor destination 7.4 m away. After 55 physics ticks, an obstacle was introduced 3.65 m ahead of its starting point. The cart was already traveling at 1.00 m/s. One run used a 20 ft flat bar lying 12.7 mm high. The other used a machinery casting with a plate installed through the normal Uni-Bolt operation.

| Obstacle | Peak speed | Lateral departure from direct path | Final horizontal range | Cart contacts with obstacle |
| --- | ---: | ---: | ---: | ---: |
| Flat bar | 1.69 m/s | 1.70 m | 0.37 m | 0 |
| Bolted plate and casting | 1.69 m/s | 2.04 m | 0.37 m | 0 |

Both obstacles retained their positions to four decimal places in metres. Independent Jolt body contact reporting detected no contact with the cart. The following frames show each course from the same fixed camera.

![Two reference carts approach, detour and stop beyond a flat bar and bolted casting](driving/obstacle-courses.webp)

The local controller sweeps the bolted assembly’s physical envelope and checks the floor at 20 Hz. Its look-ahead grows with horizontal speed and estimated braking distance. Before changing direction around an obstruction, it checks clearance along the current velocity. It uses the ordinary wheel commands for the detour and reduces demand near the destination. Follow uses Otis’s speed along the route and a stand-off distance based on wheel spacing.

Local navigation covers the accessible Engineering Test Hall floor. Its conservative rectangular envelope may reject passages an experienced driver can negotiate by hand. At a long barrier or missing floor, it can stop until a route clears or a new destination is selected.

To repeat the course, run `godot --headless --fixed-fps 60 --script tests/validate_vehicle_obstacles.gd`. For rendered frames, run the same script in a graphical session without `--headless` and set `RD022A_VEHICLE_FRAMES` to the output directory. Normal and precision screenshots were captured during the same seated run, at 1.77 m/s and 0.87 m/s respectively. Both show the live HUD during motion.
