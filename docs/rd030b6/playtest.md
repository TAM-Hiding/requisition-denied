# RD-030B.6 — functional mobility candidate

Stacked on RD-030B.5 at 31725031fdc3f224c3a9d671ee3a3dcb3511806c. No damage, repair or identity-transfer changes. The experimental shop creations remain on their own branch.

## Native playtest

Start a fresh Engineering Test Hall. At the robotics kiosk select a powered walker or the mixed wheeled manipulator reference kit. Existing fabrication and assembly rules remain.

- **Otis:** C switches to the existing third-person view. Walk, jog, sidestep, stop, turn and climb. Compare the widened hip mounting (250 mm centre distance, previously 200 mm), nearly vertical idle thighs, phase-shifted knee flex, trunk counter-motion and arm swing. The collision capsule, movement tuning, equipment ownership and climbing mechanics are unchanged.
- **Remote machine:** enter Pilot from a healthy powered machine with optics. C toggles chase/onboard, mouse orbits in chase, Q/R turns the machine, WASD drives, Shift boosts, Alt crouches, Space jumps where supported. Ctrl+digit or Ctrl+Tab selects an onboard camera; Esc returns to Otis. The chase view has no UV detection or extra power/control authority.
- **Arms:** Tab selects an arm. Manual J/L, I/K, U/O joints are unchanged. F enables/disables aim assist. In chase aim mode the mouse pans the view rather than orbiting. Aim the crosshair at reachable stock, a rail or a service target, then G to grip or E to use. The solver commands the existing planar hinges and waits for physical jaw contact. G releases. Manual jogging cancels a pending reach. Targets outside the physical plane, range or behind obstacles are refused. E retains the existing door/latch/inspection actions. No automatic equip/use of handheld tools or general climbing yet. A fixed surface can now be gripped under the existing jaw force/power/slip limits; no teleport, fixed weld or artificial lift. Only the selected arm can currently grip.
- **Standing stability:** bolt ordinary plates to the LD-3 feet, bump the assembly, watch for sustained rocking. Also test with a battery placed aft and with power off. The solver now credits attached low stock only near an actual ground contact; a soft, damped quiet-stance mode preserves the original recovery authority when moving or stumbling. If the metronome persists, save that exact machine and capture a short video; the stock fixture did not reproduce it.
- **Fabrication tables:** place a brace or stock on the steel fabrication table, install a bolt, detach and reinstall, then save/continue. Layout editing refuses moving/deleting/replacing attached tables. Other workbenches, decorative furniture and machines remain excluded. Direct bolting across an articulated bearing remains prohibited.

## Headless evidence (Godot 4.8)

- Existing OEM pilot: 94 checks, gait stride: 53, independent idle support: 21, mid-step exit: 68. The initial broad damping tune failed four exit-phase checks; the quiet-only correction rerun passed all 68.
- Existing player movement: 56, equipment poses: 38, Android chassis: 83 checks.
- B.6 settle fixture: 8 checks, both stock LS-2 and plated LD-3 stayed upright after a physical bump. Same fixture against old stance code also passed, so the reported bespoke metronome is **not** proven resolved. Last-window pitch/roll RMS was 0.000011 and 0.000017 rad/s in the candidate, versus 0.000032 and 0.000025 rad/s with the old solver.
- Sampled stock LS-2 stride: 514 mm, 103 mm clearance, 0.761 m/s. LD-3: 414 mm, 189 mm clearance, 0.623 m/s. Both maintained contact during all sample ticks. The loaded LD-3 trial retained 440 mm excursion at 0.423 m/s. No new gait stops or actuator travel reductions.
- B.6 mobility fixture exercises chase view, steering separation, real fixed surface grip, assisted reach, steel table bolting and save/restore.

Native animation quality and feel remain acceptance items; all measurements are headless. The full regression suite is configured in CI. Arbitrary multi-body/multi-line crane rigging remains deferred, as does multi-arm grip persistence, full tool-equipping interaction and climbing with arbitrary self-built machines.
