# RD-030B.7 · Embodied control

Start in Development with the Engineering Test Hall delivery pad clear. Use the scrap terminal **Hall Jigs** tab. Order one setup at a time. With Otis, aim at the controller or optic, tap **E** and choose **Pilot Machine · Development**. You need a charged battery, one working VC, an installed optical module and an idle machine. The first nine jig slots retain their original assignments.

## Controls

| Input | In a pilot session |
|---|---|
| W A S D, Q / R | Request translation and turn. Wheel steering, stance and traction depend on the build. |
| Shift, Alt, Space | Boost, crouch, request jump. Unsupported motions may do nothing. |
| C, wheel | Toggle onboard / chase. Zoom in chase. |
| Mouse | Steer onboard. Orbit in chase, or pan the aim with assisted reach on. |
| V in chase | Toggle view-relative travel. Default is body-relative. Release and press a direction to take a new heading. Orbit and view changes leave a held command alone. |
| Ctrl+1…0, Ctrl+Tab | Select installed optic or return to primary. Bare digits leave pilot control for Otis' belt. |
| Tab | Next working arm. The previous arm keeps its hold and reach job. |
| F | Toggle assisted reach for the selected arm. Aim at a visible point, then move or turn the chassis until the real jaw can reach it. |
| J / L, I / K, U / O | Jog shoulder, elbow and wrist. Planar hinges limit approach direction. |
| G, Shift+G | Grip or release the selected jaw. Shift+G releases every jaw, including any supporting the machine. Lower first. |
| Shift + joint key | Coordinate held arms with the selected arm. Elbow motion also adjusts the shoulder and wrist. |
| E | Operate a door, latch or held Uni-Bolt at the jaw. |
| Esc | Release all grips, stop remote commands and return to Otis. Focus loss or lost authority also ends the session. |

See [arm operation](grips.md) and [pull-up measurements](climb.md). Watch the upper right for the active arm, other grips, measured load, OEM power allocation and stance. Chase requires the same installed optics and does not confer UV inspection. A save captures physical articles, charge, joints, fasteners and tool ammunition. Remote inputs, camera, holds and aim are live session state. Capturing leaves the live session intact. Continue starts without those holds, so lower suspended loads before saving.

## Operator acceptance

1. **J · Loaded LD-3**. Try the [357.75 kg plated build](traces.md) and your own machine. Stand still, nudge sideways and fore/aft, extend an arm and repeat with stock in hand. Walk, brake, reverse, strafe, turn and crouch. Observe for 15 s after each stop. Compare with the pack disconnected from a safely supported machine. Note the surface, feet in contact, payload and any repeating motion. The 960 kg leg rating is a support limit.
2. **Otis**. Compare starts, sidesteps, reverse, idle, handheld tools, jumps and ledge grabs in third person. Check knee motion, stance, toe clearance and sliding on ramps. See [Otis measurements](otis.md) and [machine gait](gait.md).
3. **F · Mantis**. Pick up stock with G, Tab to the other arm, take a second hold and drive. Cycle C, zoom near walls, switch optics and release one load. Try bracing at a low rail. Both MA-2s together are below the machine's weight. Expect contact and limited assistance.
4. **K · Pull-up frame**. Pilot the VC-1 on the BP-II powered sled. Let it settle, leave F off, then tap **G, Tab, G, Tab**. Verify two loads. Hold **Shift+K** about 0.6 s, pause, then **Shift+I** about 0.6 s and wait for touchdown. Release one jaw, tap I briefly and regrip with G. Shift+G clears both. This demonstrates a short pull and a supported replant after touchdown. The steel frame can move.
5. **L · Service bench**. Bring a loaded Uni-Bolt. Follow the [guide alignment instructions](tool.md) and use **G, E, G** to grip, install and release. Retrieve the same tool. Check the ammunition and both plates after Save and Continue.
6. **Fabrication**. Bolt stock to a fabrication table. Save, Continue, remove and reinstall the fastener. Check inventory, attached footplates, hinges and any crane suspension. Revisit Hall A–I as needed.

## Reproduction

The combined parent is `3ed6a2eac60275fbc63a40fcde2abf50a6a494fe`. For automated checks set GODOT_BIN to the absolute path of the **4.8 stable** executable selected by the installed launcher. Run from the project root. Validation uses an isolated data directory and rejects Godot errors even on exit code zero.

```bash
export GODOT_BIN
"${GODOT_BIN:?Set GODOT_BIN to the Godot 4.8 executable}" --version
bash tests/validate.sh
```

[Compact traces](balance.csv) and the [comparison procedure](traces.md) distinguish ordinary bumps from braking. Automated results are headless. The custom machine's reported sustained rocking did not reproduce on the parent. Native motion feel, readability, alignment and grip usability still need operator review. No damage system or multi-line crane changes are included.
