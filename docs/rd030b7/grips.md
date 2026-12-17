# Independent manipulators

## Pilot operations

Pilot a powered VC with a camera. Tab selects working cartridges in serial order. The selected arm shows load and capacity in newtons, the mass of a loose body when available, and an action prompt. Other active arms show their number and load or reach state. The wattage is for the OEM equipment together. A limited supply percentage applies to the active motors.

| Input | Action |
| --- | --- |
| J/L, I/K, U/O | Jog the shoulder, elbow and wrist at up to 55°/s. A jog cancels assisted movement on that arm. |
| F | Switch the selected arm between manual and camera-assisted targeting. |
| G | Acquire at the jaw, start assisted acquisition, cancel a pending action or release one hold. |
| E | Operate a door or latch, inspect an article or fire a correctly gripped Uni-Bolt. See [the bench trial](tool.md). |
| Tab | Select the next arm. Existing holds, reach jobs and joint targets stay with their arms. A held jog key must be pressed again. |
| Shift + jog | Drive the selected arm and all gripping arms together. Hold Shift first. The modifier suppresses walking boost during this command. |
| Shift + K / I | Fold / extend a braced pair. Each held elbow stroke adds opposing shoulder and wrist strokes of 42% and 65%. Jog those axes explicitly to override. |
| Shift + G | Release every hold and cancel pending reaches. Use only with a safe landing. |
| Esc | End the pilot session and release everything. |

For a replant, first support the chassis with wheels, feet or enough remaining grips. Stop the linked stroke, select one jaw, release with G and drive or jog to new contact. With F on, center the desired surface before G. The remaining arms continue to react to movement. Check the new load before releasing another jaw. Linked folding is a joint command tuned for the stock parallel hinges. Different mounting angles, obstructions, mismatched arms and slippery bases can move the chassis sideways or cause a drop. There is no automatic ledge or balance planner for arms.

## Contact and power model

A camera hit starts a reach. A shoulder-relative slab and outer reach bound reject obvious misses. A planar coordinate-descent solver uses measured joint angles, mounts, limits and the tip offset. Servo setpoints approach its solution at up to 75°/s. The job expires after 2.5 s. The wrist needs a clear physical ray across the opening to the target body. A second ray can sample an off-center assisted contact inside the jaw aperture. Reposition the chassis for out-of-plane hits, or switch to manual for precise joint angles.

Each contact stores a jaw-local and a solver-body-local point and tracks the contacted article. The grasp approximates a compliant point constraint. It does not simulate individual fingers, pressure distribution or surface-specific friction. Stock can pivot under load. A passive spring and velocity damper use the reduced mass of the two solver bodies. Heavier supports use a stiffer response. The natural angular frequencies are capped at 30 or 65 rad/s and also limited by the physics step. Force acts at both contact points with opposite signs. A static surface takes the environmental reaction. A loose support can move, tip or fall. Separation above 80 mm warns of slip and above 125 mm breaks the hold. Occlusion between separated anchors, busy articles, loss of the contacted body or a change of its solver root also breaks the hold. Own assemblies and animated doors cannot serve as anchors. Fixed surfaces require at least one clear sample beside the contact, 68 mm away for small jaws and 105 mm for MA-3. This rejects a broad flat wall. The four tangent samples approximate edge access and can miss narrow or oblique openings.

Each working arm requests its catalog watts once from the shared bank. After optical demand, the supply fraction scales motor speeds, shaft torque, jog rates and holding capacity. The force ceiling is rated kg × 9.81 × supply fraction, also capped by allocated watts divided by relative point speed with a 0.1 m/s floor. This second bound limits passive spring energy exchange. The bank charges the active cartridge even at stall. Shoulder, elbow and wrist receive 48%, 36% and 16% of available shaft power at commanded speed, with the original finite stall torques. Hinge impulse limits scale with the timestep. A held Uni-Bolt reserves 10% of that cartridge's watts for an opposing torque pair, also bounded by grip force rating times a 20 mm lever. These are conservative command budgets. They approximate electrical demand without modeling motor efficiency, regeneration or thermal behavior.

The live pilot owns every reach and grip. A failed or disconnected arm drops its own hold. Loss of the control domain or its power clears the session. Saving leaves live holds intact. Restoring rebuilds the physical articles, installed fasteners and equipment state with the pilot inactive. Loose articles are subject to gravity immediately.

## Evidence

The headless Godot 4.8 fixture `tests/fixtures/rd030b7/grips.gd` stages one real 130 mm steel block at each Mantis jaw. Each weighs 11.3 kg. Both moved over 80 mm forward while driving and changing views. At the sample the loads were 125 and 119 N against 245 N per arm and OEM demand was 370 W. With the bench test bank restricted to 5% of one arm after optical demand, the 12 N grip slipped and optics remained live.

All 32 checks passed in each isolated run with `TRIAL` values 37, 67 and 127 paired respectively with `--fixed-fps` 30, 60 and 120. Physics stayed at the project timestep. The checks include independent release, failure and repair, deleted stock, checkpoint validation, occlusion at the jaw, reach and plane rejection, joint limits and a total power cut. The tool fixture checks restoration from a live hold. The climbing fixture tests shared load on a single support and a heavy machine under the same force law.
