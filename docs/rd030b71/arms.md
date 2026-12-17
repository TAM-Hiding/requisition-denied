# Using a fabricated arm

Aim at a visible object with an installed optic. Tap **E** for inspection. Hold **G** for 200 ms to request the selected jaw. The arm approaches on its own and the jaw can close on actual contact. If the lens has no target, an object already touching the fingertips can still be grasped. Tap **G** to drop a held load. To cancel a reach in progress, hold **G** again. **Tab** leaves each grip on its own arm. **Ctrl+G** clears all grips, including supports.

Move the mouse to carry loose stock while looking. Use the wheel onboard to change depth. In chase the wheel controls camera distance. Only the part of the movement in the physical hinge plane is available. A horizontal arm can sweep across a workbench but cannot lift vertically. Turn or reposition the chassis, change the mounting orientation, or use **M** for engineering controls. The machine braces when two arms share a load or a load exceeds one arm’s rating. Looking around leaves that support alone.

For precision, start with **Shift+G**. Middle-drag turns the real wrist. **B** requests a square correction within 12° and **J** requests a small mounting-face approach. Both use the existing placement geometry. The jaw can correct angles only about its hinge axis. Commands remain subject to joint stops and contact forces. Check the result before releasing. The controller cannot snap a plate through other parts or hold an arbitrary orientation on a single point. A tool with its own **B** action retains that binding.

## How it works

- The active viewport uses the same hold timer and sight test as Otis. E uses ordinary inspection and door/switch transactions. The jaw checks Otis' physical-grip eligibility on the indicated loose stock. A wide face can be sampled again where it intersects the arm plane, on the same collider and shape.
- Both stock arm sizes have three parallel hinges. For acquisition the planner samples jaw angles at 2° intervals, solves the two spars analytically, checks travel and ranks solutions by tip error and alignment with the face. The servos receive rate-limited targets. Center and off-center rays span the actual jaw opening. No grasp is created from a camera ray alone. Obstacles can block the approach or displace stock. A lost target, a departure from the plane or a 2.5 s timeout ends the attempt.
- Carried loads use the existing articulated joint solver and B.7 two-sided compliant point grip. Mouse and wheel goals use the stock placement load response, with up to 180 mm of target lead. Precision shares the player's rotation preferences, square solver and mounting-face selection. Tool and precision stabilization reserve 10% of cartridge power and apply opposing torques to the wrist and item. Arms have no free spatial rotation or kinematic placement preview.

## Headless test

The fixture orders the MA-2 wheeled cart from kit 14 and a freestanding 22.04 kg, 750 mm square tube centered 870 mm ahead of the deck datum. Once gravity settles, the ordinary pilot action and viewport events perform all actions. There are no manual jogs, camera pose writes, scripted grasps or post-delivery stock positioning. The test uses both G and Shift+G, inspects the tube, checks short-tap rejection, moves the load with the mouse, exercises wrist and alignment controls, then drops the same article. The alignment checks cover feedback and grip retention. Mating fit still requires visual verification.

With Godot 4.8 and 60 Hz physics, the jaw moved about 93 mm before closing. The tube shifted about 79 mm laterally with G and 56 mm with Shift+G. In development a 30 mm closer placement let the jaw sweep the tall tube over before closing. The solver has no obstacle path planner. Approach tall loose stock slowly and reposition if a tip or collision takes the contact outside the plane.

```bash
TRIAL=60 XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --path . -s tests/fixtures/rd030b71/arms.gd
```
