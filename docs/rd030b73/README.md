# RD-030B.7.3 · Walking work bay

2026-12-20 · Draft stacked on [#51](https://github.com/TAM-Hiding/requisition-denied/pull/51) at `c134217806e0ce4f9a2d0a5733a9ef8ff6c1a629`. Godot 4.8 stable, Jolt, 60 Hz.

## First playtest

[Fit the loose angle in Hall N](bay.md). Try the delivered machine first. Then build the same walker from catalog parts, start across the hall, turn into the bay and swap tool hands. Verify the bolt joins the angle and panel, release any remaining grip, back away and recover the same round. Leave M for the wheeled comparison. Record the stance, approach, grip load, gap and exact failure cue if the round will not seat.

Two headless routes reached installation and removal. Both start within a metre of working distance. The rebuilt left-tool run uses scripted component placement and real fasteners. Full-distance traversal, human assembly, native framing and operator acceptance remain open. The ledge supports the loose angle, so visual retention alone cannot prove a connection. The test inspects both endpoints and checks separation on removal.

## Controls and decisions

Use ordinary movement, boost, crouch and jump. C toggles centered chase, Shift+C selects the shoulder and Y changes heading mode. Use E to inspect or equip, G to grip or release, Shift+G for precision, J to mate and Tab to change hands. RMB aims, LMB uses the tool and R/V/B retain the tool functions. Use 1 to stow, 2–6 to draw, X to drop and T for installed storage.

For diagnostics press M and cycle legs with P. J/L pitch the hip, I/K fold the knee and U/O pitch the ankle. Use 7/8 for hip roll, 9/0 for yaw and minus/equal for ankle roll. Moving or leaving engineering mode clears the manual targets. The additional angles are optional in older saves. Continue checks the installed parts, saved pose, bolt graph and tool identity.

* [Walking controller and comparisons](gait.md) traces the common intent and phase logic. Rigid legs carry their own collision and motor limits. The balance controller still applies limited frame torque and launch uses a support-gated impulse. Slip, reduced crouch depth on LD-3 and slower LS-2 starts need further work.
* [Hardware and measurements](legs.md) distinguishes part ratings from measured motion. [LD-3 contact audit](ld3.md) and [traces](ld3.csv) separate shoe interference from settling on clear plates. Keep the operator's rocking report open.
* [Arms and tool frames](arms.md) and [chase geometry](chase.md) cover the two handed mounts and sightline checks. Precision alignment uses the live grasp offset and panel plane. The selected jaw is excluded from the plane search. The stock remains in physical contact and can slip.
* [Follow-up work](backlog.md) records the next passes.

## Verification

Run `bash tests/validate.sh` with GODOT_BIN set to the stable 4.8 executable. The runner isolates user data, repeats the bay with OPPOSITE=1 and includes the stock and stair audit cases. Run the separate long audit for footwear comparisons. Use the draft PR for the exact tested revision, integrated suite status and shutdown diagnostics. Offline renders use sampled simulation transforms and exported geometry. Native game lighting, HUD, real-time input and perceived smoothness require operator review.
