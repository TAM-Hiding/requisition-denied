# RD-030B articulated hardware

The flange and actuator base form a single service cartridge. Each spar, jaw or foot is an independent rigid body with its own contacts and persistent serial, beginning at `-L0` on the cartridge. The catalog mass is divided among these bodies. An LS-2 weighs 20 kg across the cartridge, thigh, shin and foot, even when the parts belong to different solver bodies.

## Handling and construction

Use the outer cartridge flange to attach a limb to a frame. Bolt or weld stock to the central straight section of a spar or to the moving foot. The end guards protect the pivots. The jaw is reserved for manipulation. Check clearance through the entire stroke before applying power. A bar fixed to the foot travels with the ankle and contributes mass, leverage, collision and rotational inertia. A rigid bridge across a bearing would prevent the joint from turning.

## Drive behavior

The existing mounting dimensions, handedness, pivot frames, artwork and travel ranges define the hinge geometry. Godot's Jolt solver enforces joint travel and applies the motor impulses to both sides. Fastening rebuilds map the hinge frames to the current compound roots. Live pose commands change target angles. Only previews and initialization of legacy poses write transforms directly in the pose routine.

| Model | Hinge count | Nominal per-hinge torque limit |
| --- | ---: | ---: |
| LR-1 | 3 | 86 N·m |
| LS-2 | 3 | 420 N·m |
| LD-3 | 4 | 2,300 N·m |
| MA-2 | 3 | 260 N·m |
| MA-3 | 3 | 1,500 N·m |

The velocity controller requests up to 3 rad/s and scales its speed and impulse limits with available drive authority. At zero authority the mechanical brake captures the current angle, with finite torque and at most 1 rad/s corrective speed. An obstruction can prevent a target from being reached. Adjacent hinge partners have collision exclusions for overlapping bearings. Avoid extending an attachment into the immediately adjoining link. Other contacts, including support at the sole, go through the physics solver.

Legs use approximate reflected gearbox inertias of 0.065, 0.5 and 3.5 kg·m² by stage to stabilize lightweight feet under load. Each added article contributes diagonal moments from its oriented collision bounds and offset. This approximation is most accurate for rectangular stock. Arm links use automatic shape-based inertia. Neither the controller nor the contact solver models a perfectly rigid hold.

## Focused verification

Run from the repository root with Godot 4.8.

```sh
"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b/links.gd
"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b/skis.gd
```

The links bench fixes only the mounting cartridges. It commands all nine variants to 85% positive travel, cuts power while reversing the command and tests a blocked LS-2 at 15% drive. In the 60 Hz run, worst settled free-space error was 0.005° after 180 ticks. The blocked sole had four contacts, approximately 9 mm of solver compliance against the test surface and 34.5° residual joint error. Removing the obstruction restored extension. A separate Hall fixture found the seam and fused a 320 mm flat bar to the sole with an 8 mm weld. The bar moved more than 60 mm under hinge drive while retaining its mounting offset. This uses a test supply and the production weld installation path. The ski trial exercises a complete powered assembly.
