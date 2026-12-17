# Grounded balance and stride

## Support and recovery

Each physics tick uses the mass-weighted world COM of the current rigid islands. The chassis up reference comes from the leg mounts. Each distinct working foot contributes a contact patch on its first load-bearing external body (upward normal component at least 0.75). The solver averages the patch position and surface velocity to avoid switching reaction points between manifold corners. Only contacting legs contribute rated support. Assistance requires at least half the legs in contact, two working legs, a powered free machine within the combined rating, and a projected COM inside the planning hull.

The hull contains contact samples, floor-checked projections of stock sole corners and grounded compound box corners within 35 mm of the contact plane. When a grounded riser holds the entire stock sole over 35 mm above the plane after allowing one tick of upward motion, the stock corners are excluded through the next swing. After lift-off the solver permits stock projections over detected floor for 0.35–0.55 seconds according to reach. This approximates the support available by rocking a foot flat or completing a swing. A fixed takeoff footprint stranded the COM behind the moving machine during development. Swinging soles contribute no force. Removing a plate changes the live compound geometry. The convex hull can bridge gaps between supporting patches.

A short ray per foot checks ahead by 32% of reach (130–450 mm). If fewer than half find floor within 60 mm above or below the reference contact height, translation brakes and the status reads **No safe landing**. The probe is local. Partial ledges, changes of grade, obstacles between samples and stopping distance can still cause a fall. No route search, autonomous rescue step or snap upright occurs. The edge fixture starts on a raised 420 mm shelf, holds forward for one second and removes the shelf. The machine refused the step with under 0.1 mm chassis displacement, lost contact torque and fell.

The controller biases the rest attitude slightly toward the footprint centre and gradually blends from low stiffness and high damping to stronger recovery with tilt, speed and angular rate. Filtering pitch and roll rate at rest with a 1/24 second time constant avoids amplifying alternating tick impulses. There is no integral accumulator. On the plated reversal trial, the intermediate unfiltered controller produced about 0.066 rad/s over seconds 2–5 after braking. Filtering brought that to 0.00135 against 0.01436 on B.6. The original impulse trials already settled. Sustained rocking on the operator's custom machine still needs native reproduction.

## Movement and limits

The same motion intent drives wheels and legs. Legs alternate by mount azimuth and project translation and turn onto their local pitch planes. Translation, steering, stride and crouch ramp independently. Available power and mass limit cadence, with measured ground-relative progress slowing the cycle at low speed. Phase stops at rest. Joint targets use the existing mechanical limits. LR-1 clears with hip motion, LS-2 shortens its sweep in turns and crouch, and LD-3 leads with the hock and counter-rotates the ankle. Weight transfers through the alternating contacts. The controller does not prescribe the chassis trajectory.

The existing stance assist supplies bounded horizontal traction and moments, with reactions on dynamic supports. Combined positive chassis work per second is limited by scaled leg watts, further limited to metered balance duty when unpiloted. This is an approximation, without a per-joint electrical loss model. Jump retains the all-feet and spare-capacity checks. Reduced stepping friction permits lateral slip on planar hinges. Biped tread friction increases for fore-aft motion and the original material returns on stopping. Sideways travel and yaw still rely on tread assistance.

## Historical stride fixture

Run from the project root with `GODOT48` set to the Godot 4.8 executable path, for example `"$GODOT48" --headless --fixed-fps 60 --script tests/fixtures/rd030b1/stride.gd`. The same command accepts `tests/fixtures/rd030b7/edge.gd` or `tests/fixtures/rd030b7/trace.gd`. The table compares B.6 → B.7. Each row recorded support for 180/180 ticks in both builds.

| Trial | Fore-aft mm | Clearance mm | Heave mm | Speed m/s | Stance marker slip m/s |
|---|---:|---:|---:|---:|---:|
| LS-2 | 514 → 504 | 103 → 104 | 68 → 63 | 0.761 → 0.778 | 0.360 → 0.320 |
| LD-3 | 414 → 417 | 189 → 194 | 95 → 106 | 0.623 → 0.657 | 0.324 → 0.296 |
| LD-3 with 320 kg test mass | 440 → 473 | 194 → 210 | 105 → 135 | 0.423 → 0.491 | 0.239 → 0.236 |

The historical measure tracks fore-aft marker displacement during stance. Independent contact-relative slip increased slightly on LS-2 (0.271 → 0.276 m/s) and decreased on LD-3 (0.266 → 0.251) and the plated machine (0.279 → 0.253). The heavier LD-3 also has more vertical heave. Check feel and camera comfort in the Hall.
