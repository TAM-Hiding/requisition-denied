# Independent gameplay persistence review

Two reported refusals reproduced on the untouched RD-020A parent, `2bce1dc`, using Godot 4.7.2 on Linux. The operator's original world was unavailable.

| Baseline reproduction | Observed outcome | Candidate result |
| --- | --- | --- |
| Continue the retained RD-019 game with a worn belt and turn through the normal locomotion controller 1,500 times by 0.0017 rad. Otis remains at the administrative terminal. | The belt's velocity stayed zero. Its inherited X and Z basis lengths reached 1.0000195503. Saving returned `Invalid physical pose or velocity: RD016-BELT`. | Replaying identical controller input produced basis lengths 1, 1, 1 and a published save. The seeded runs also removed and re-equipped the loaded belt before applying the turns. |
| Give the crane its fourth qualifying negative trolley endstop contact and publish its live damage record. | In-memory capture succeeded. After the staged JSON round trip, `side` was float −1.0. Godot's integer-array membership rejected it. The axis passed the old validator both as a live StringName and a decoded String. | Three continuous generations preserved the journal through repair and a second damage episode. Old entries retained their axis, side, speed, fault description and ordered list of components. |
| Request a save during uncommitted equipment placement. | The gameplay transient legitimately blocks capture. | Both manual generations retained their pre-attempt SHA-256 values. The next process used ordinary Continue successfully. The CRT also displayed the refusal and preservation message when the test injected this transient during submission. |

The cold-run test starts seed **2107** by clicking Engineering Test Hall in a new process. It raises the hook, drives the trolley hard into its positive endstop four times through normal control demands, inspects the resulting disabled travel, repairs the affected components, and drives back to the fabrication station. It dispenses seven stock articles, joins a rod and plate with the production fastening operation, rigs the assembly and raises it. Later mixed-history incidents exercise both axis signs through the maintenance contact entry point. [Seeded driver](../../../tests/fixtures/rd021/sequence.gd)

Seeds **2111** and **2137** start from a separate checkpoint produced by the unchanged RD-020A application. That application continued the original RD-019 save, enabled the coolant pump, assigned the thigh socket to key 9, set Aurora to follow and published its own format-v1 file. The driver verifies its SHA-256, `403515ef974b4319bdf07989ab82c7f0e38766c8c855c0a3afeee9651d39b0ab`, before use. The original RD-019 fixture remains available. [RD-020A checkpoint](../../../tests/fixtures/rd021/rd020a-world-v1.json) · [RD-019 checkpoint](../../../tests/fixtures/rd019-world-v1.json)

Each seed runs three independent application processes. The first two shuffle operations and save after each. Both use the actual CRT to publish their final checkpoint. The third uses Continue and verifies the populated world. The graphical seed uses real pointer presses in the rendered main menu and terminal. The other seeds exercise the same buttons headlessly. The shuffle order, witness values and observed facts are recorded per launch.

The batches cover drawing, stowing, dropping and retrieving tools, moving a mounted holster, searching the carried physical toolbox, changing a door and furniture position, operating plant disconnects, changing Aurora's assignment, saving a seized fastener partway through its torque cycle, leaving a broken stud, adding and removing a floor anchor, and repairing and damaging the crane. The floor anchor has its own published checkpoint before removal. Cold reload compares each item and its ownership, the assembly and strap root, the component faults and historical events, the partial impact counter and furniture positions. It measures the suspended assembly's displacement before the operator resumes control.

The historical rod/plate load hangs almost vertically. The separate occupied-save test places Otis on a walkable W12 beam and on a bolted beam/plate assembly, raises the hoist, confirms actual floor contact mid-motion, saves, and restores each into an isolated simulation world. All 13 checks passed. [Occupied checkpoint test](../../../tests/fixtures/rd021/rider_save.gd)

## Run results

| Seed | Checks by process | Incidents retained by process | Maximum suspended root displacement at reload |
| --- | --- | --- | --- |
| 2107 | 92, 574, 519 | 3, 5, 5 | 0.26 mm |
| 2111 | 558, 568, 515 | 2, 4, 4 | 1.33 mm |
| 2137 | 558, 568, 515 | 2, 4, 4 | 1.33 mm |

All nine processes passed. Every negative save left the manual checkpoint and its backup unchanged. Check counts include one assertion per stable field per entity, so the two historical starting worlds have larger first-process counts. [Per-process evidence and action order](gameplay-sequences.json)

[Published CRT checkpoint](checkpoint.webp) · [CRT rejection](rejected-save.webp) · [Main menu after process exit](continue.webp) · [Restored physical service relay](damaged-relay.webp) · [Suspended assembly](suspended-assembly.webp)

## Reproduction

Run from the project root. The first command launches all nine headless processes. The second runs the graphical seed on the active X11 display and keeps its screenshots. The generator fixture and two historical seeds use private XDG profiles.

```sh
godot --headless --editor --import
python3 tests/validate_adversarial_world.py
python3 tests/validate_adversarial_world.py --graphics --seeds 2107 --evidence /tmp/rd021-restart
godot --headless --fixed-fps 60 --script tests/fixtures/rd021/rider_save.gd
```
