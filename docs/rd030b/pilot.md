# Development machine pilot

Fit a charged pack, one working VC and an optical module on the same physical machine. Stop any route and dismount. Open the interaction menu on the VC or an onboard camera and choose **Pilot Machine · Development**. Otis stays in the Hall. The designated primary view opens, falling back to a healthy onboard eye. **Esc** returns to Otis and requests parking on wheels. Switching the selected camera never changes machine forward.

| Input | Intent |
| --- | --- |
| W/S and A/D | Forward, reverse and lateral movement in the configured chassis frame |
| Mouse horizontal or Q/R | Steer left and right |
| Shift, Alt, Space | Higher effort, lower stance and jump on supporting hardware |
| Ctrl+1 through Ctrl+0, Ctrl+Tab | Camera slots 1 through 10 and primary view |
| Tab | Cycle working arm by component serial, releasing the current load |
| J/L, I/K, U/O | Jog shoulder, elbow and wrist within joint limits |
| E with a free jaw | Operate a cabinet door, release a service latch or inspect the touched article and solver mass |
| G | Grip a free physical target, then press again to release |

Use **Rotate Forward 90°** at an idle VC to change the chassis datum. Release the keys before changing operators. A bare equipment digit returns to Otis for belt input. Loss of focus, control, active camera or camera power also ends piloting. Commands, grip and ownership are transient. A disconnected or broken working arm drops its load and selection advances to available hardware.

## Hall trials

- On the three-arm plate, select arm 1 with Tab if necessary. Use Ctrl+1 to see its fingertips. Bring a small block to the open jaw and look for **At jaw**. Press G, jog the shoulder briefly and press G to let go. Repeat with arms and optics 2 and 3. Switching views is independent of arm selection.
- On the wheeled arm machine, grip a block and ease forward, then reverse. Allow for braking travel. Watch the jaw force and the motion of the carried article. On the standard biped, bring a small rod to the jaw and hold K briefly to lift it.
- Try E away from a door, then with a fingertip at the door. Only the second approach can operate the hinge. A normal unpiloted onboard view still uses E to return.

## Physical limits

The workspace test uses the first surface along the actual jaw centerline, out to 8 mm beyond the pads. Off-axis surfaces can miss. The grip is a compliant point connection, so loads can swing. The wrist and load receive opposite forces. The MA-2 ceiling is 245 N and the MA-3 ceiling is 1,079 N before power derating. Speed, available electrical power, joint torque and support limit actual payload. Separation above 125 mm, rigging or a change in assembly topology interrupts the grip. Only one arm grips at a time.

Run `"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b/pilot.gd` with Godot 4.8 after import. The fixture stages workpieces at the real jaw to isolate manipulation from operator aiming. It checks camera and arm selection, ownership, control and pack withdrawal, hinge reach, lifting and mixed wheel travel. Physical travel is measured in the Hall, with reverse displacement measured from the actual turnaround point.
