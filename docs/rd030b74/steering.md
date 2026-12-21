# Head steering on a pilot link

Press **Z** to cycle **Independent → Follow → Locked → Independent**. The top-right readout shows the current binding and mode. The change notice lasts two seconds. In **Settings → Controls → Pilot · cycle head steering**, choose the physical Z, semicolon or backslash key. Save the settings to retain that mapping. These keys were free in the current action map and pilot controls. The action name is `pilot_steering`. H remains available for strap mode.

* **Independent** leaves the gimbal free. Wheels and stationary rigs start here. Use this for precision work.
* **Follow** is the default on an unparked walking build with a free frame, sufficient rated capacity, at least two healthy downward legs and no wheels. Try Hall N, stand still, look 25° to one side, then turn the view further. Steering starts at 30° and winds down inside 8°. The feet can still be settling after the head stops.
* **Locked** requests chassis rotation on even a small horizontal look. Vertical aiming stays independent. The readout reports signed remaining heading error in degrees. A positive value asks for a right turn. Wheels must leave Park by an ordinary drive command before the head can steer.

**Y** still changes the frame used for movement. **C** and **Shift+C** provide free chase and shoulder orbit. **Ctrl+number** selects an optic. **M** retains diagnostics. For the Hall N bracket procedure press Z twice from Follow, check for Independent and use the ordinary pilot controls. Verify that the angle remains held while looking across to the bolt mark.

## Ownership and limits

A VC-1 stores the last explicit selection. An absent field, including a B.7.3 save, chooses the default for the current build. A replacement VC brings its own preference. No pending movement is saved. Selection, changing instruments, leaving chase or releasing a constraint requires fresh horizontal mouse input to turn. A rear or sideways camera uses its existing view as neutral, so selecting it does not pivot the chassis. The controller subtracts the measured change of the machine's configured forward heading, respecting VC quarter-turns. The shortest angular difference crosses ±180°. While turning and for 0.6 seconds of braking, the gimbal reprojects a world-space sight direction through the live mount. Mechanical pan speed and the ±82° elevation stops still apply.

Manual turn, diagnostics, inventory use, grip acquisition, either hand holding a grip, socket reach, climbing and tool aiming take priority. After work inside the free arc, looking back across the optical centre counts as a glance. A larger interrupted angle cannot queue a turn on release. The gimbal stays available when there is no drive or the pan axis is more than 60° from either vertical direction. The HUD gives a reason when a turn is requested. A sustained stall shows a warning after 0.45 seconds and cancels after 1.25 seconds.

Only the pilot motion intent receives a turn request, limited to ±0.85 and slewed at 3 normalized units per second. Existing wheel and foot controllers own the forces. An explicit takeover or loss of authority clears the request immediately. Available power, floor contact, angular momentum and traction determine actual rotation.

## Headless measurements

Godot 4.8 stable, Jolt, 60 Hz physics, Hall N at 133.65 kg. On the initial optic, look 27° right at 77° pitch, alternate between 27° and 29° ten times at two-tick intervals, then add 38° right for 65° total. Sample heading change from before the first glance. The same input trace ran on parent `10ed6c651696d0a39489ce36ef46c8fa4ca696a0` and candidate. The 30 and 120 Hz runs use fixed headless process rates. They do not measure GPU performance.

| Build and process rate | 0.5 s | 1 s | 2 s | 3 s | Maximum sight drift, ticks 18–109 |
|---|---:|---:|---:|---:|---:|
| Parent 60 Hz | 0.001° | 0.001° | 0.001° | 0.001° | 0° |
| Follow 30 Hz | 8.63° | 28.52° | 58.10° | 58.70° | <0.001° |
| Follow 60 Hz | 8.63° | 28.52° | 58.10° | 58.70° | <0.001° |
| Follow 120 Hz | 8.63° | 28.52° | 58.10° | 58.70° | <0.001° |

In Locked the 17° left request produced 15.53° of travel by tick 148. A continuous 54° mouse sweep over 45 ticks changed the world sightline by 54.00°. The two-eye cart with a transverse VC and rear camera turned 48.03° for a 48° request after driving out of Park. For a reproducible obstruction, the fixture temporarily locks yaw on its test body, observes the reported 54° residual, releases the lock and verifies the request remains cancelled. This tests a stalled axis. Contact with irregular walls and human input feel remain native checks.

Run `tests/fixtures/rd030b74/steering.gd` with the Godot 4.8 executable using `--headless --fixed-fps 60 --script`. The test also covers movement reversal, orbit in every mode, UI and engineering cancellation, controller reload, key reassignment and missing drive.
