# Using the two-handed grip

Enter the Engineering Test Hall with free hands. Walk up to a rail or workpiece, point at a surface within arm’s reach and hold **G** until both palms engage. Let go of the key. The hands stay with the surface. Press **G** again or **Esc** to release immediately.

| Context | Controls |
| --- | --- |
| Standing with a grip | WASD pushes or pulls from the feet. Mouse turns the body and view. |
| Hanging or floating with a grip | WASD shifts body weight and applies effort through the hands. |
| Moving the hands along stock | Hold Shift with a movement key along the member. On an upright use Shift+W/S to move up or down. Ends, adjacent obstructions and arm reach limit travel. |
| Viewing the grip | C changes between first and third person. Hold middle mouse for independent free-look under the ordinary camera controls. |
| Precision fabrication | With free hands, start by holding Shift+G. With the Uni-Bolt equipped, hold G as before. Once engaged, use the wheel for range, middle mouse to rotate, B to square, J to mate, Ctrl to bypass assistance, G to place and Esc to cancel. |
| Carrying an item | Tap G to drop or hold G for ordinary placement. Use the established belt bindings for equipment. |
| Seated in a vehicle | WASD translates. Mouse X requests a chassis turn, mouse Y adjusts the view, and holding middle mouse decouples view from steering. Q/E also steer. Under mechanical settings, disable **Steer seated vehicle with mouse** for keyboard steering and mouse look. Shift selects quarter-speed precision. Space brakes, P parks, N selects Neutral, C changes camera and F dismounts. |

## Contact and release

The gameplay ray retains the logical member and the physical collision shape it hit. A grip stores two local palm positions on that shape. Individual compound flanges retain their own frame. An arm-reach check and shoulder sightlines gate acquisition. Two-link arm poses use the actual upper-arm and forearm lengths in both cameras.

Each physics tick uses target point velocity, relative shoulder motion and the effective mass at the contact, including rotational inertia. A damped spring supplies a force limited by Otis’s manipulation rating. A movable assembly receives the opposite force at the grip, so an off-center handhold can turn it. Ground effort uses bounded traction. When the feet leave the floor, lateral compliance allows a swing while the arms support the body vertically. Shift moves the local anchor along an elongated box face at up to 0.29 m/s after a clearance check. A grip stays on its originating member.

Release drops these transient anchors. It preserves current velocities, including inherited platform motion. Excess separation, sustained separating overload, target deletion or topology invalidation can break a grip. Changing equipment, opening the operator controls or losing focus relinquishes it. A save records the ordinary world and operator state. Continue starts with free hands. Existing save formats apply.

Automated carts can apply wheel yaw on clear stretches. The turn check uses the bolted footprint. A cart can still strafe past close obstacles. Short-range sensing and braking depend on actual motion and available stopping force. The alternating-obstacle trial uses two opposing 20 ft bars.

## Operator acceptance in the Hall

1. Approach the side of loose stock at a comfortable hand height. Grip it, walk forward, then backward. Repeat with heavy stock or a crouched grip on a cart in Neutral. Park the cart and compare.
2. Hang a beam from the bridge crane and induce a little yaw. Stand at one end, hold it and watch the swing. Release, then pick it up with Shift+G and try B, J and a fastener.
3. From a reachable position at a mezzanine rail, grip, move off the footing and traverse. Try to continue through a post or past the end, then use Esc. Check the two palms with C and resume normal equipment use.
4. Raise a two-eye assembly just high enough to reach its edge. Grip it while it is moving and let go. The repeatable carrier trial stages the lift and lateral crane travel for a solo operator. Compare Otis’s direction at release with the direction of the load.
5. Save while gripping, leave and Continue. Try another grab, then operate a vehicle using both steering profiles. Check precision, free-look and parking using your own assembled vehicle.
6. To try weightlessness, run the interactive fixture from the repository root with Godot 4.7.2. F4 resets at the other station. Hold G on the fixed rail or floating channel, apply effort, and press F10 to restore gravity. Release before and after restoring gravity to compare.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --path . --script tests/fixtures/rd024/grip_lab.gd
```

The trial covers slender structural handholds and exposed workpiece surfaces. Box faces support traversal. Curved and irregular surfaces require two visible contact points and support a fixed grip. The vehicle sensor accounts for bolted geometry. Loose overhanging cargo and arbitrary maze routes still need operator judgment. Qualitative comfort, discoverability and unusual builds remain operator acceptance items.

[Independent measurements, frame costs and six gameplay recordings](review.md) · [Approved development roadmap](../ROADMAP.md)
