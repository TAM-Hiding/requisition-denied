# Building and recovering a custom vehicle

RD-022B follows the RD-022A operator playtest at `b8b7fea`. Development and comparison runs used Godot 4.7.2 and Jolt on Linux. The reported vehicle's save was unavailable. The fixtures reproduce specific failures with separately dispensed stock and real Uni-Bolts. Construction fixtures aim parts at recorded poses, so these tests establish physical behavior and persistence but do not rate mouse feel.

## Operator acceptance run

1. Order four Stage II powered wheels, three crossmembers, two long rails and three plates. Join the wheels in pairs. Place a plate across the rails and let it settle. Walk around and inspect both supporting edges.
2. While holding the next member, press **B** near the frame to square it to local axes. Hold **Ctrl** to make a deliberate angle. Use **J** while pointing at a nearby mounting surface to seat a module against it. Slide the module along the face and rotate it about the face normal.
3. Fire a Uni-Bolt through two nearly flush planar parts. A successful draw-in reports **SEATED**. Try a second bore and compare the far ends of the pieces. An existing rigid island keeps its assembled pose.
4. Bring a loose battery into the underside channel, push up, try rotating, then draw it back out. Check that the chassis stays supported by its wheels and the battery can be released and picked up again. Bolt it beneath the rear deck and drive with cargo.
5. Press **F3** and point at a wheel, plate or lifting eye. Identify the solver root, mass, bolts, fixed anchors and sling tensions. On an overturned vehicle, attach two eyes and slowly raise the hoist. If it reports an obstruction, pay out and reposition. An intentional structural anchor must be unfastened.
6. Save from the Facility terminal, quit, relaunch and choose **Continue**. Check the battery orientation, four wheels, cargo, identities and installed bolts. Repeat with a suspended manual save or development recovery checkpoint.

## Physical results

| Setup | RD-022A | RD-022B |
| --- | --- | --- |
| Plate resting on a free three-tube compound | 10.891 mm settled penetration | Below 0.001 mm |
| Fixed tube frame, plate released 40 mm above it | 11.141 mm settled penetration | Below 0.001 mm |
| Plate on the suspended deck, final capture | 4.979 mm penetration | 0.029 mm clearance |
| Loose 8 kg battery held under a falling 91.14 kg bolted deck | Battery arrested and supported the deck | Incoming load displaced the battery and the deck settled |
| First bolt, planar faces 6.012 mm apart and 2° out of alignment | Gap and angle retained | 0.200 mm gap and 0° mismatch |
| Four additional bolts | — | Neither member shifted at subsequent bores |

A solver root could lose the detailed contact handling of its attached tube members. The new compound handling keeps the root's contacts consistent as members are joined or removed. A separate failure came from the frozen preview body acting as an effectively immovable support. Held workpieces now use swept real shapes and bounded contact impulses. The grip can yield to an incoming load. Intentional anchoring, supported dragging and the approximately 75 kg nominal unloaded chassis lift remain available.

The staged underside trial did not reproduce the operator’s exact overturn. On the new build, pressing a loose 24 kg battery against a 259 kg chassis raised it 0.74 mm. A separate crowded-world timing variant allowed re-grabbing but only partial withdrawal.

The crane trials distinguish a free inverted vehicle from a real snag. With no obstruction, an inverted custom frame lifted from one eye or two. With a solid member above the load, the old motor could take up 1.6 m of line while the load hardly moved. A new brake checks upward obstruction when a taut sling stretches against a stationary load. It holds the lift, identifies the obstruction and permits lowering without detaching the slings.

## Cost and independent review

The fixed-step contact stress test kept twelve three-tube assemblies awake. Median processing rose from 1.367 to 1.890 ms per frame. The occupied-world test with three carts, material deliveries and a loose deck plate measured 4.56 ms median and 6.08 ms at p95. Median Uni-Bolt probe and rebuild time on the custom vehicle rose from 15.29 to 16.85 ms. These are shared-host measurements. The linked reports describe the sample sizes, renderer and workloads.

Independent review exercised the live camera grip, fixed structure, obstructed release, reinforcement/removal on one joint and a historical save. It caught a stale F3 count on reinforcement, contradictory handling text on fixed structure and a seating refusal when a loose part rested tangent to the slab. The revised cases passed. The graphical restart sequence passed 195 checks across five processes.

## Evidence and reproduction

- [Flat and suspended contact measurements and before/after renders](compound-contact.md)
- [Custom chassis construction, driving, cold saves and performance](review/README.md)
- [Precision placement, contact forces and battery withdrawal](workpiece-contact.md)
- [Square and face alignment controls and examples](alignment.md)
- [Uni-Bolt seating tests, tolerances and close-up images](fastener-seating.md)
- [Free lifts, overturned chassis, structural anchors and an overhead snag](crane-recovery.md)
- [F3 connection inspection and example frame](inspection.md)

Run `bash tests/validate.sh` from the repository root for automated regression coverage. Run `python3 tests/validate_custom_restart.py --graphics --evidence /tmp/rd022b-playtest` in an X11 session to exercise the live renderer and actual restart choices. Workstation frame rate and hands-on placement feel still require a playtest on the operator's Dell.
