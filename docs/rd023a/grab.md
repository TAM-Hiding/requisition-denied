# Releasing an obstructed workpiece

On RD-023 at `14909653`, grabbing a Stage I left wheel, bringing a crossmember into its volume, tapping G and pressing Esc left the wheel frozen on the preview layer. Otis still owned the wheel and saving was refused. The same independent test on RD-023A restored normal collision filters, released ownership and allowed a save. [Independent trial](review.md)

**Tap G to place. Press Esc to let go.** G checks the current geometry. Esc takes priority whenever a world grab owns the workpiece and displays “Grip released.” It clears pending rotation, alignment, seating reservations and drag controls. If a fastener edit has transferred the workpiece to a different rigid body, the compound keeps ownership of its collision shapes. Later unbolting restores the original world filters.

When a shallow intersection has a usable contact normal, the release path attempts a swept withdrawal of up to 25 mm. It checks the other intersecting surfaces and Otis. The workpiece is handed back with zero commanded linear and angular velocity. A deeply trapped body can remain caught between structural members. Native contacts can move it farther as the solver separates overlapping geometry.

## Physical trials

Three fixtures moved actual scrap-supply flat bars into held workpieces between physics ticks. Gravity was disabled on these three parts to isolate overlap correction. The 12-tick measurements include the native solver's motion following abandonment.

| Workpiece | Crossmembers | Peak sampled linear speed | Displacement after 12 ticks |
| --- | ---: | ---: | ---: |
| Stage I Mecanum wheel | 1 | 0.00 m/s | 84.5 mm |
| Chassis plate | 2 | 0.00 m/s | 27.2 mm |
| Stage I battery | 2 | 0.00 m/s | 7.0 mm |

The post-release speed samples exclude position correction inside the physics engine. These figures apply to the recorded fixtures. A moving flat bar also entered a pinned wheel under its own velocity. G rejected the placement while the bar was still moving and Esc released it. A separate gravity-on wheel dropped when its obstruction was removed.

| Targeted suite | Checks | Observations |
| --- | ---: | --- |
| Grab cancellation | 40 | G and Esc through the viewport, later re-grab, destroyed object, replacement anchored root and disconnection, crane pendant operation, hotkey stow and saving with a trapped wheel |
| Wedged workpieces | 28 | Gravity-loaded deck and battery under a player-built chassis, both on an anchored stand and suspended by the actual two-leg crane |
| Mechanical assembly | 163 | Failed installation, Esc with a blocker still present and Esc with a reserved mount |
| Strength | 35 | Nominal 75 kg capacity and abandonment of a 95 kg floor-supported drag |

[Watch the 6.75-second in-engine wheel trial](grab-cancel.mp4). The camera uses the running Facility scene. The harness holds the preview update during the middle caption so the rejected-placement state can be inspected.

## Operator acceptance

1. Hold G to grip a loose wheel beside a vehicle crossmember. Bring the parts into contact and tap G while the preview reports an obstruction.
2. Press Esc. Check for “Grip released,” then select equipment or operate the crane pendant. Inspect the wheel and fasteners in place.
3. Raise or move the obstruction. Grab the wheel again from a clear direction and place it. Repeat with a plate or a battery on a custom chassis.
