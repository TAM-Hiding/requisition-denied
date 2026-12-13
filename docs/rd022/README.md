# RD-022 · Modular transport in the Engineering Test Hall

[Updated driving, strength and delivery instructions for RD-022A](../rd022a/README.md).

The 203 kg reference cart has three stock plates, a flat-bar spine, four Mecanum wheels, a seat, a control cluster, a battery and two lifting eyes. The delivery jig installs twelve removable Uni-Bolts. You can take the cart apart, substitute a part or make a different chassis from the same stock. Fresh and restored workshops get vehicles only when the operator dispenses or builds them.

[Inspect the reference assembly](reference-cart.png) · [See the Mecanum wheel](wheel-detail.png) · [See the occupied cart](review/build-seated-exterior.webp) · [See the two-eye lift](review/drive-lift.webp)

## First drive

1. Enter the Facility and open the scrap supply CRT. Choose **Vehicle Parts → Build Reference Cart**. The industrial delivery pad must be clear. The pad is at hall-local (0, 0, 9.5 m).
2. Approach the seat, open its interaction menu and mount. Face the cluster’s forward mark. Use **W/S** for forward and reverse, **A/D** to strafe, **Q/E** to turn and **Space** to brake. Mouse look is independent. **C** switches between the cab and exterior view. Stop, then use **F** to get out. **Esc** brakes and opens **Resume driving** and **Save and Quit**. A moving vehicle must stop before it can save its occupant.
3. Set loose stock on the deck. Start gently, turn, then brake. A loose piece retains its own rigid body and can shift or fall. A Uni-Bolt adds the piece to the same physical assembly until removed.
4. On foot, open the cluster’s interaction menu. **Follow Otis** follows at a clearance based on wheel spacing. **Go There** takes a left click on nearby hall floor. Stop and Resume retain the assignment. Aim past a wall or across a floor gap to see the local obstruction check. The controller tries short lateral detours and checks a blocked route again as the scene changes. Choose a new destination for long barriers or building corners.
5. Inspect drive diagnostics. Pull the battery’s bolt and move the pack away. A pack touching the deck supplies no power. Reattach it and check the state. The development recharge action is on the battery.
6. For a crane lift, stop, dismount, put the hook over the two installed eyes, and enter **H** strap mode. Click the first and second lifting points, use the scroll wheel if the second leg needs extra paid length (50 mm per step), then aim at the hook and press **E**. Right-click removes a selection or releases a connected load. Check both leg loads and the center of mass while lifting slowly. A single selected surface retains the original one-leg operation.

## Build your own

Dispense individual modules from the same terminal. Use ordinary stock for the frame. Physically locate each part with the placement tool and fire a Uni-Bolt through two touching pieces. A seat is optional for an autonomous cart. One functional, bolted cluster defines the local forward and right directions. A loose cluster, two clusters on the same frame, an anchored frame, an empty battery or wheels clear of the floor each produce a different diagnostic.

Viewed from above with the cluster’s forward mark at the top, mount wheel axles across the chassis, with wheel forward axes parallel to the cluster.

| Position | Left side | Right side |
| --- | --- | --- |
| Front | Left-hand | Right-hand |
| Rear | Right-hand | Left-hand |

Misplaced or misoriented wheels still act along their own roller directions. Asymmetric builds can drift or turn under translation. Passive casters provide support without consuming energy or adding motor thrust. The 1,500 kg lifting eye is a separate bolted part. Its rated load is an axial leg load in this simulation. A shallow sling angle increases leg tension.

| Stage | Battery mass | Energy | Max discharge | Wheel mass | Wheel radius | Motor rating | Max motor force |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| I | 8 kg | 180 Wh | 240 W | 6.4 kg | 170 mm | 300 W | 125 N |
| II | 24 kg | 720 Wh | 1,200 W | 14 kg | 230 mm | 800 W | 350 N |
| III | 74 kg | 2,400 Wh | 4,500 W | 33 kg | 290 mm | 2,000 W | 900 N |

## Physics and saves

The fastening graph supplies the chassis, its members, collisions and combined mass. A topology revision invalidates the drive cache after bolt installation, removal or failure. Each contacting wheel samples ground normal and relative velocity at its patch, including angular velocity of both bodies. The drive limits motor effort by rating, available battery power and tire load times surface grip. Forces act at their own contacts, so they produce chassis torque. Driven contact on a loose rigid body also pushes that body. The target speeds are 1.9 m/s in translation and 1.05 rad/s in yaw. The roller constraint and compliant tire are approximations. Individual rollers have no simulated bearings.

Battery energy lives on each physical module. The drive apportions draw between working packs, includes standby and motor losses, and stores remaining watt-hours. The operator contributes mass and an off-center gravity moment while seated. The moving seat owns the camera and disables standing contact until an unobstructed standing exit is found.

The version-1 world format gains optional vehicle and bridle state. Old saves keep their existing industrial stock, bolts, actor, equipment, maintenance, anchors and door poses. New workshops gain 500 mm of clearance beside the mill cabinet. A save predating that change retains the previous service-bench datum to protect attached and resting objects.

## Workshop observations

The affected cabinet leaf first intersected the old bench at 46°. With the bench moved 500 mm, both leaves cleared every sampled degree of their 115° swing. With the doors fully open, Otis’s standing collision capsule fits at the shelves, at the service bench and at the milling machine. The common disconnect handle now projects toward the operator at both original lever detents. On a 360 kg suspended deck, a 180-tick trolley reversal kept the rider grounded throughout. The rider drifted 187 mm relative to the deck. Horizontal relative displacement was 2.33 mm RMS per tick and peaked at 6.39 mm. The angular contribution at the rider reached 0.313 m/s. These measurements include deck tilt and changing support contact. Otis continues to stand on the deck through collision and may slide or lose contact.

## Scope

Two-leg bridles, independently located pick points and bolt-on eyes are included. Four-leg bridles, swivel eyes, a personnel basket, conversion of authored furniture to movable bodies and other special-purpose chassis remain future work. Existing cabinets, benches and their persistent layout identities are retained. General-purpose pivots, bearings, linear actuators, hydraulics, robotic manipulators, vehicle wiring, powered suspension, vertical travel, robotic body swapping, Aurora driving and logistics routing are outside this milestone.

## Repository baseline

The RD-022 branch starts at RD-021 commit `7f8a8c6946376ae47a201042dedc92258ee1d507`. PRs #20 and #21 target main. #22 stacks on #21, and #23 stacks on #22. The RD-019 integration branch combines #20 and #23. #24 targets that integration, #25 targets #24, and #26 targets #25. RD-022 targets the RD-021 branch from #26. The unmodified RD-021 checkout completed its consolidated regression runner before final validation. The new checkpoint fixture retains the old workshop and its original machinery and equipment.

## Running verification

From the repository root, run `bash tests/validate.sh` with Godot 4.7.2. The suite includes the existing launcher, fastening, fabrication, crane, equipment, room, maintenance and world-recovery regressions. Test evidence and measurements below distinguish deterministic physics inputs, cold-process persistence and rendered gameplay from a human operator session.

### Performance sample

With Godot 4.7.2 headless at fixed 60 Hz, the table shows wall time between physics frames across 720 samples after 90 warm-up frames. Reference vehicles were stationary, with active wheel contact and braking commands. Concurrent test workloads add noise. These values cover the complete headless Facility and do not predict rendered frame rate on the Dell G16.

| Scene | Median | 95th percentile | 99th percentile |
| --- | ---: | ---: | ---: |
| RD-021 workshop | 1.85 ms | 2.56 ms | 5.29 ms |
| RD-022 workshop | 1.45 ms | 2.08 ms | 3.51 ms |
| One reference cart | 2.46 ms | 4.58 ms | 8.74 ms |
| Two reference carts | 2.87 ms | 4.33 ms | 9.52 ms |

Reproduce the RD-022 rows with `RD022_CARTS=2 godot --headless --fixed-fps 60 --script tests/benchmark_vehicle_frames.gd`, selecting 0, 1 or 2 carts.

### Cold-restart demonstration

The five-process acceptance sequence starts from a real RD-021 world with a damaged crane drive, a damaged generator panel, custom hotkeys and a bolted assembly. It builds a second assembly, saves the operator in the seat, drives after Continue, saves a suspended cart, then loads the autosave and backup separately. A rendered run carried an 11.28 kg unsecured block through strafe, rotation, reverse and braking. It moved 82 mm relative to the deck. The rigged cart rose 1.223 m with measured leg tensions of 1,109 and 1,058 N. After recovery the autonomous cart traveled a further 0.646 m to its destination. A separate level-floor trial carried the loaded 1.44 kg service toolbox for 2.66 m. It shifted 1.2 mm on the deck and restored with the original shim pack.

[Measured drive trials and video](drive-measurements.md) · [Dimensioned reference build](reference-build.md) · [Rigging measurements and limits](rigging.md) · [Checkpoint compatibility and recovery](vehicle-persistence.md) · [Independent review and screenshots](review/README.md)
