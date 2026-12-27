# FL-3 Loadmaster

## First lift in the Engineering Test Hall

1. Choose **Hall Jigs → R**. The eight-wheel carrier faces a loose FS-15 skid and one loose steel plate. The yellow line curves to the right. The service department in Q can remain installed.
2. Use **E** on the VC-1 and choose Pilot. Press **V** for fork controls, **Y** for chassis steering and **C** for the chase view. Check that the prompt says **Pair**. Hold **U** until the two blades reach their inner stops. Their centres start 636 mm apart and must narrow to 446 mm to enter between the runners.
3. Drive straight with **W** until the control station reaches the lift mark. Release to brake. Check the tines are inside the skid. Raise with **I** to about 255 mm of stroke. Tip up with **J** to about +3°. Press **E** for **LOCK**.
4. Hold **W + R** along the arc. Release R just before completing the quarter turn. Release W when the skid is over the yellow rectangle. Wait for a complete stop.
5. Press **E** to unlock, level with **L** and lower with **K**. Watch for **WITHDRAW**. Hold **S** until the tines are clear. **DELIVERED** turns green once the free skid and its plate rest inside the marks.
6. To repeat, clear the pickup mark with the whole carrier. The scripted return pivots another quarter turn right, then drives toward the starting end of the aisle. Order **R** again for a fresh loaded skid. Occupied pickup marks refuse delivery. The earlier skid stays where you left it. Move it clear of the destination before the next delivery.

**Tab** cycles the pair and the individual arms. **O** widens the spacing. **Shift** reduces actuator speed to one fifth and on-wheel travel to one quarter. **V** exits fork operation. **M** interrupts motion and selects engineering controls. Key labels follow the local OEM bindings. The lock stays engaged across ordinary driving, disconnection and Continue. The unlocked brake resists a limited load after loss of power.

## Build and limits

Each left or right Class III cartridge has a 220 mm square mounting flange, 20 mm of bearing land and four indicated drill points at ±85.8 mm. Bolt to a horizontal deck with the mast upright and the blade forward along local −Z. Leave the heel clear below the deck edge. A 536 mm mounting height positions the lowered blade for the FS-15. Opposite hands on one rigid assembly can pair if their centres are 320–660 mm apart and their levels agree within 5 mm, their fore-aft offsets within 8 mm and their axes within about 0.8°. Locks must agree. Pairing stops if lift or mirrored spacing diverges by 9 mm, or pitch by 0.012 rad. Jog the individual arms back into alignment before reselecting the pair.

| Per arm | Physical value |
| --- | --- |
| Mast and moving tine | 26 kg + 40 kg |
| Blade | 1,220 × 98 × 38 mm, stepped tip |
| Rated payload | 150 kg at 750 mm from the heel |
| Vertical drive | 840 mm at 170 mm/s, 1,950 N |
| Side shift | ±95 mm at 55 mm/s, 760 N |
| Tilt | ±10° at 9°/s, 1,420 N·m |
| Electrical demand | 950 W per commanded arm including a blocked jog |

The lift force supports about 199 kg including the 40 kg moving body. The rated external load leaves about 9 kg of lift margin. Chassis stability and the moment arm can limit a lift sooner. Each physical tine has a separate limited Jolt joint reacting against the current bolted assembly. A mechanical hold fixes its attained pose on the guide. The carried stock remains separate. Contact, friction, gravity and tire reactions determine whether the load stays aboard. A contact count indicates collision, with no conversion to an inferred payload.

Hall R uses a steel spine, four plates, crossmembers, eight MW-II wheels, two FL-3 arms, a rear BP-III, VC-1, stalk camera and bolted bin. Early four- and six-wheel prototypes exhausted suspension margin. The final layout distributes front load over four patches and retains four more under the frame. Pilot travel in fork mode requests up to 0.60 m/s. A custom eight-wheel VC assembly with an installed fork also qualifies for R resupply. The painted goal is reconstructed from the fixed Hall location on Continue. The observer checks the FS-15, the 280 mm plate and tine clearance four times per second. It applies no forces.

Hall **T** is a raised transfer build with four reinforced LW-3 legs. Its working height suits elevated stock. The walker exercise covers an unloaded lift, locking and walking. Use R for floor entry and the loaded turn.

## Automated evidence

Godot 4.8 at 60 physics ticks/s. The Hall orders use scripted stock assembly through ordinary bolt probes and installations. The adverse test stages Otis beside the VC and selects Pilot through its interaction menu. Other tests call the pilot entry point. All driving and carriage motion use routed inputs. The off-centre and overload tests stage their loose articles before settling. These are automated development runs. Native operator feel and a hand-built carrier remain separate playtests.

| Exercise | Observed result |
| --- | --- |
| R, 496.50 kg tare | 110.85 kg skid + 17.01 kg plate, 1,908 W during paired lift, 8 W stationary under lock |
| Loaded turn | 89.70° right, minimum skid centre rise 245 mm, 5.1 mm centre error at stop |
| Q installed first | 90.25° right, 29.7 mm centre error |
| Off-centre plate | 206 mm lateral offset, about 100 N change in right-minus-left wheel reaction averaged over one second |
| Blocked width | Runner contact stopped outward movement at 76 and 74 mm remaining inward shift |
| Missing arm | Removing a real mounting bolt stopped paired motion. The surviving arm moved 22 mm in 40 fine ticks. Removing its bolt revoked operation. |
| Overload | 401.28 kg tipped the carrier onto four front patches. The VC rose 144 mm while the skid's forward edge remained on the floor. |
| Loaded Continue | Lock held at 255 mm and +3°. Unlock resumed lift. Power loss stopped the operator at 312 mm with the free load supported. |
| Reinforced T | 445.12 kg tare, 980 kg standing support, 142 mm locked lift and 1.50 m forward |

The reference input sequence after connecting uses 111 ticks narrowing, 160 forward, a full stop, 90 raising, 20 tipping, lock, 290 forward and right, 86 forward, a full stop, unlock, 20 levelling, 100 lowering and 190 reversing. Stop marks and measured pose are more useful than timings on a different build.

The fixtures in `tests/fixtures/rd030b77/` are `fork.gd`, `fork.gd -- department`, `fork_limits.gd`, `fork_limits.gd -- overload` and `fork_walker.gd`. Continue validates the physical `-L0` link, masses, allowed transforms and boolean `fork_locked`. A malformed lock or displaced link is rejected. Pilot input and pairing are transient.
