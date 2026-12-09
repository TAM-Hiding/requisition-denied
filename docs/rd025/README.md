# OP/01 Observation Probe

At the development scrap terminal, choose **Deliver OP/01 Observation Probe**. The unit arrives on the Engineering Test Hall pad. Walk over, aim at the probe, hold E to open its contextual menu and choose **Remote Pilot**. You can also carry it to a starting point, place it, then connect. If you leave one on the ceiling, use **Link Deployed OP/01** at the same terminal and select its article ID.

| While piloting | Control |
| --- | --- |
| Aim and pitch through a complete loop | Mouse |
| Move forward, backward or sideways relative to the optics | W/S, A/D |
| Descend / ascend relative to gravity, even when inverted | Hold LMB / RMB |
| Boost / precision movement | Hold Shift / Ctrl. Precision takes priority when both are held. |
| Bank left / right | Tilt the mouse wheel left / right, or hold Q / R |
| Switch FPV / Inspection optics | V |
| Attach or detach | E |
| Walk on a supporting surface | WASD. W climbs a wall viewed head-on. |
| Jump away from the supporting surface | Space |
| Nest and return to Otis once stable | N |
| Switch between the optical view and close exterior view | C |
| Return to Otis immediately | Esc |

**Try it in the Hall.** Hold RMB to climb, then W and Shift to accelerate on a clear straight. Use Ctrl as you line up on a narrow opening. Look through vertical until Otis is overhead and try RMB again. Tap the wheel sideways or hold Q/R to bank. Switch to Inspection with V. Face a wall, press E and walk upward. Press Space to launch away, then steer immediately. Switch to the exterior camera with C to see the legs try for purchase during a fast, oblique approach. A failed Nest leaves you piloting. A successful one returns you to Otis. Reconnect at the terminal and press Esc while holding flight inputs to check the handoff.

**FPV** starts each new Facility with free local yaw, full pitch and retained intentional bank. The mouse rotates a normalized quaternion around the current view axes. **Inspection** keeps full pitch and uses gravity-referenced yaw. Its horizon gently levels toward the nearest upright or inverted orientation when the view moves clear of vertical. Intentional bank centers after input ends in Inspection. Both views use the same physical controller.

With the default roll sensitivity, a wheel tilt requests 14° and held Q/R changes bank at up to 105°/s. Intentional bank is bounded to ±65°. Change the multiplier (0.25–2×) under **Settings → Controls → OP/01 roll sensitivity**. The profile stays selected across remote sessions in the same Facility. Reconnecting starts with neutral bank and the probe's saved heading. C changes the camera position independently of the optics profile.

## Flight, legs and optics

The inventory item owns a 75 mm sphere collider, 180 g mass and swept continuous collision detection. It can roll or fall while idle. Direct flight uses bounded thrust, gravity compensation and velocity feedback. Normal, boosted and precision flight command 9, 17 and 1 m/s. Surface commands are 0.90 m/s normally and 0.20 m/s with Ctrl. A torque servo orients the physical shell while the optics retain their independent reference through contact and rolling. Only the operator session owns the camera and key state. Otis continues to receive gravity, moving support and contact while the world and Aurora keep running.

Four folding legs emerge from sockets along the lower housing. Ivory and cream hemispheres meet at a graphite equatorial seam. A recessed front optic and a marked rear service panel distinguish front and back. Each leg has a hip, knee, lower link and foot. Deployment takes about 0.22 s. Diagonal leg pairs alternate as surface travel accrues. Short spatial PCM taps mark half-strides. The equipment and machinery audio buses control the taps, actuator and flight bed.

E or Nest searches up to 0.34 m for a surface, prioritizing the viewing direction. The spherical body must fit along the approach and at least three sampled foot positions need support. Thrust closes the gap. Contact transfers bounded reaction forces to movable supports only after the feet settle. Each walking step checks the next contact and the leading edge. Continuous fixed panels can share the footprint. Straightforward inside corners can change the supporting normal. Gaps stop walking, and a blocked approach times out into hover. Releasing a support clears adhesion. Flight provides the route around outside corners, deep gaps, fragmented edges and structures narrower than the feet.

## Ownership and saving

Held and packed units cannot generate thrust. The same live object goes through pickup, placement, the satchel and compatible physical containers. Requisitions use the existing delivery clearance search and serial numbers. Remote Pilot ends on Esc, focus loss, storage or deletion. The session restores Otis’s camera preference and equipment controls. The probe stays where the operator left it. Development inspection has no battery or signal limit.

World records use the normal generated article ID and equipment owner. Additional fields record operating mode, heading and, for attached modes, the supporting member's stable ID plus a local contact point and normal. Restore rebuilds the support after fasteners and machinery have been reconstructed. A missing or invalid support falls back to flight. Continue always gives control to Otis. Existing saves without OP/01 load through their existing format.

[Measured flight and surface trials](flight-review.md) · [Graphical review and recordings](review.md) · [Aurora voice and grab cleanup](cleanup.md) · [Approved roadmap](../ROADMAP.md)
