# Hall M · Service carrier

Clear the striped delivery pad at the Engineering Test Hall. Order **Hall Jigs → M · Service carrier**. All earlier orders keep their positions. This order supplies one separate cherry-red Uni-Bolt II with 20 standard rounds. Otis's original Uni-Bolt stays wherever he left it. On a fresh save it starts in the chamber. Use **Equipment → Uni-Bolt II** for another loose gun.

1. Stand beside the VC-1 on the right as you face the targets. Aim at the controller, press **E** and select **Pilot Machine**. Pan back to Otis, then look forward again. Open **T** and verify an empty socket and loaded rack. **Esc** closes the inventory.
2. The red gun rests on a steel block ahead and to your left. You're already close enough. To try a moving approach, ease forward with a short **W** tap. Release and press **Space** to park. Aim at the red housing and press **E**. **G** is for carrying cargo. Use **E** to equip before firing.
3. Hold **RMB**, point at the high center ring, wait for **Ready to install** and press **LMB**. Press **B** to take a replacement round. Test the lower ring on the left and the right-hand ring farther back. **C** switches between onboard and chase. If Otis blocks the right-hand ring, release RMB, orbit the chase camera around him and hold RMB again to aim.
4. Use **R** for removal and **LMB** over the bolt. Hold R if configured for Hold. Timed mode expires automatically. A full magazine sends recovered rounds to reserve. **V** changes grade. The MR-3 starts with 20 rounds of each grade.
5. Press **1** to secure the gun on the right rail. Use chase to see it in the socket. Press **2** to draw. Extra assigned slots use **3–6**. With no free compatible socket the gun stays in the jaw. **X** drops it into the world. Use the arrow keys to turn while operating the tool.

## Building from loose parts

Use the stock recipes below. The dimensions describe the delivered build in millimetres. Coordinates are relative to the center of the front deck, with right, up and rear positive. Support each assembly while drilling. Use ordinary fasteners, checking the backing before each shot. The operator can build in stages using precision handling or the crane.

- Start with a 750 × 430 × 18 plate centered 399 above the floor. Mount four MW-I wheels below it at ±245 across and ±190 along, axles 219 below the deck center. Use left-hand modules where the two signs agree. Fit the BP-I at (−228, 17, 40), VC-1 at (237, 17, 40), and OC-3 stalk at (0, 9, 134).
- Bolt a right MA-2 at (0, 9, −110) with 158° of yaw. Place a 1,250 flat bar lengthwise underneath at (48, −18, −110). Bolt a second identical plate on top of the bar at (0, 0, 430) for counterweight.
- Bolt the ER-6 lengthwise on the bar at (60, 0, −605). Fit the empty UD-1 at (209, 19, −500) facing forward. Drill its left land 74 left and 137 rear of socket center into the rail. Mount the MR-3 at (−68, 34, −615) with the feed face up. A custom socket may also bolt onto the rear plate. Leave clearance for the secured tool.
- Stand three pairs of 750 plates on end, broad faces touching, 1,780 ahead on center, 2,650 ahead and 468 left, and 3,220 ahead and 468 right. Bolt a 220 solid block to the base of each sheet, on the outside of the pair. Aim at 660 above the floor on center, 405 high and 125 left of the left plate centerline, and 510 high and 125 right of the right plate centerline. The delivered paint marks have no collision or targeting behavior.
- Stand a seventh 220 block on end 255 left and 900 ahead. Place the loose gun upright on it with the barrel pointing slightly left. Any clear, reachable location works. The block, gun and targets remain separate from the carrier.

## Test scope

The service fixture starts a fresh facility and orders the 28 articles through the terminal buttons. Like the earlier carrier test it positions only Otis by the VC, using the normal interaction dispatcher on headless systems without mouse capture. The pilot receives key and mouse events through the viewport. A test driver reads camera error to move the mouse toward each paint mark. No hand, gun, chassis or target transform is written during this run.

The updated B.7.1 carrier fixture also verifies a stored save in a new facility. To test a hardware transfer on the same pad it assembles a shorter second cart with a 166° mounting angle, positions the detached loaded rear socket on that deck, and installs it with the recovered bolt. This is fixture setup. The test does not demonstrate manual fabrication of the second cart or transport of the socket by hand.

The Godot 4.8 headless run at fixed 60 FPS passed 29 service checks and 55 carrier checks. The approach covered 65 mm before parking. The installed heads landed 2.11 mm from the left mark, 1.46 mm from the center mark and 1.04 mm from the right mark. The chase camera initially had Otis between it and the right mark, so the test orbits before sighting. Reverse and braking covered 360 mm with a 10.26° turn. Peak error relative to the moving grip measured 0.09 mm and 0.056°. These are simulated input and solver measurements. The socket check verifies its contents and preview node. Native visual inspection remains open.
