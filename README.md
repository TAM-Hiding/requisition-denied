# Requisition Denied

[Try the motion stations, relocated holsters and pilot steering](docs/rd030b74/README.md)

[Pilot the Hall N walker and fit a loose angle](docs/rd030b73/README.md) · [Playtest steps](docs/rd030b73/bay.md)

**Development baseline · Godot 4.8 stable** (`6b1d9928d`), Jolt and GL Compatibility. See the [RD-027C handoff](docs/rd027c/handoff.md) for checkout, launcher, rollback and integration instructions.

[Test moving-link pickup, independent standing and head pitch](docs/rd030b1/README.md) · [Compare walking traces](docs/rd030b1/stride.md)

[Build and pilot an articulated machine](docs/rd030b/README.md) · [Fabricate a ski biped](docs/rd030b/skis.md)

[Inspect and service the modular robotics prototypes](docs/rd030a/README.md) · [Component photographs](docs/rd030a/review.md)

[Move the LF-01 cart and weld your first joint](docs/rd029/README.md).

[Build, diagnose and disconnect a machine in the Hall](docs/rd028/README.md) · [Machine architecture](docs/rd028/architecture.md).

[Obtain OP/01 and pilot it through the Engineering Test Hall](docs/rd025/README.md).

[Grab, hang, traverse and test the new steering controls](docs/rd024/README.md) · [Approved development roadmap](docs/ROADMAP.md).

[Release a trapped workpiece, set Aurora’s conversation frequency and audition her offline voices](docs/rd023a/README.md).

[Install Aurora’s optional offline dialogue and voice, or run the Engineering Test Hall playtest](docs/rd023/README.md).

[Park or tow a vehicle, drive at the revised speed, and align angle iron](docs/rd022c/README.md).

[Square a frame, seat a Uni-Bolt, inspect connections, and recover an overturned vehicle](docs/rd022b/README.md).

[Build a vehicle, drive in precision mode, and order loose or skidded stock](docs/rd022a/README.md).

[RD-020 visual benchmark, lighting presets and operator playtest](docs/rd020/README.md).

[Save and restore the Facility, import an equipment checkpoint, or test recovery](docs/rd-019-world-persistence.md).

RD-015A adds the OC-01 bridge crane and handheld remote to the Engineering Test Hall. See the [crane controls and maintenance playtest](docs/crane/README.md).

Linux-first immersive systems game built with GDScript. Follow the [Facility visual standard](docs/VISUAL_STYLE.md).

RD-014C loads the approved shop layout, adds exterior storage cells, and allows layout editing on the mezzanine.
See the [shop layout and playtest route](docs/hall-integration/README.md).

The Engineering Test Hall includes a developer layout editor. Launch a debug build with `GODOT_BIN="$HOME/.local/bin/godot48" ./packaging/linux/launch -- --workshop-layout`, then press **L** inside the hall.
See the [editor controls and JSON layout format](docs/layout-editor/README.md).

RD-014A connects the Systems Test Chamber to a 60 × 80 ft Engineering Test Hall.
See the [hall layout and playtest route](docs/engineering-test-hall/README.md).

RD-013 adds hold-to-sprint, jumping, crouching, belly crawling and validated
ledge climbing. Carried mass modifies jump height and sprint speed while the
existing physical props, Uni-Bolt, machinery and satchel remain available.
See [movement tuning and validation](docs/locomotion/README.md).

RD-001 supplies a playable 12 × 12 × 4 m facility chamber, Otis's first-person
controller, contextual inspection, and actor-owned session knowledge. No AI or
external services are required.

## Run

Open `project.godot` in Godot 4.8 and press **F6** with `facility.tscn` selected,
or **F5** to run the project. From the repository root:

```bash
export GODOT_BIN="$HOME/.local/bin/godot48"
./packaging/linux/launch
```

| Input | Action |
| --- | --- |
| WASD | Walk |
| Hold Shift + W | Sprint while standing and free of incompatible interactions |
| Space | Jump; attempt a reachable ledge climb, including while airborne |
| Alt tap / hold | Toggle crouch / enter belly crawl after 0.4 s; tap from crawl returns to crouch |
| Mouse | Look |
| Middle mouse + drag | Rotate the object during precision manipulation |
| Mouse wheel | Adjust placement distance during precision manipulation |
| E tap | Use the workstation or open an object context menu within 3 m. Choose Move to start precision manipulation. |
| Left click | Select a menu action; recapture mouse when no menu is open |
| Escape | Close the terminal or context menu and resume. Cancel placement or release a grabbed load. Otherwise, release the mouse. |
| Hold E (0.35 s) | Stow the held item; never also triggers a tap |
| G tap / hold | Hold for 0.2 s to manipulate an equipped item or a targeted movable object. Release the hold to keep manipulating. Tap G to place, or to drop ordinary equipment when idle. |
| 1 | Stow active equipment and use bare hands |
| 2–9 | Retrieve equipment from configured belt attachments |
| T | Open or close personal inventory |
| Q / E in inventory | Rotate the character preview |
| F3 | Toggle developer diagnostics |

Movement is suspended while a menu is open or the mouse is released. The menu
supports keyboard navigation with Tab / arrow keys and Enter. Inspect records
only the displayed name and description; repeated identical observations do not
create duplicate entries. Restarting the session clears knowledge.

## Personal inventory

Choose **E → Store** on eligible world objects, then open **T**. Both views use
shared Equip, Unequip, Drop and Inspect transfers. Provisional limits are 50 L
nominal, 60 L expanded, and 25 kg, with a maximum 68 × 42 × 28 cm physical
packing envelope. Storage retains the same physical item for the running session.

**Bag View** offers LMB physical dragging, wheel-down/up to raise/lower, RMB-click item actions,
RMB-hold-and-move plowing, and MMB orbit/turning. LMB release retains the target
height; click empty space to release. Lift fully through the opening and release
to use the same safe world Drop. Deliberately turning the opening
upside down triggers a collision-safe batch dump into the world. **Grid View**
restores the rotating character preview. Arrangements persist between inspections.

The [physical satchel documentation](docs/satchel/README.md) covers packing,
containment and the isolated simulation.

The [inventory documentation](docs/inventory/README.md) describes ownership,
capacity, serialization, and the future physical-container interface.

## Administrative workstation

Approach the desk under the Facility sign and tap **E** while looking at the CRT.
Use the mouse or **Tab**, arrow keys, and **Enter** to navigate. **Escape** returns
to first person. The camera moves to the display while Otis stays in place and
world physics continues.

- **Messages** shows authored notices and tracks read state.
- **Requisitions** records deterministic decisions for the current session.
  Approvals do not deliver equipment or change access.
- **Inventory** displays equipment, storage capacity, and Otis's chassis diagnostics.
- **Records** displays what Otis has learned through inspection.
- **Settings** provides controls, mechanics, visuals and development preferences.

## Chassis and carrying

Each Facility session generates Otis's physical capabilities within manufacturing
tolerances. See **Inventory → Unit Diagnostics** at the workstation for maximum
lift, walking speed, acceleration, and chassis mass.

Look at the storage crate with empty hands, hold **G** for 0.2 seconds, then
release the key. **E → Move** enters the same mode. Scroll to adjust range, hold
**middle mouse** and drag to rotate. Tap **G** to place or press
**Escape** to release the world object. The same hold activates persistent
placement for equipped items, which return to equipment on Escape. Overweight
objects drag horizontally under gravity. The plate measures suspended weight
through Otis's contact with the floor.

Middle-mouse rotation continues across complete revolutions. Adjust horizontal
and vertical rotation inversion independently in the terminal's **Settings → Controls**. The
`PrecisionPlacement` scene node still exposes rotation sensitivity and initial
inversion defaults. Both inversion flags are shipped off.

## Mechanical assembly

Use **E → Remove** on the generator service panel, move the panel clear, then
remove the power module. Use the precision controls to bring each part to its
mount. Press **E** when **Install** appears and wait for the part to seat.
Inspect the generator to verify Stage 3. Placing the module with **G** leaves it loose and
Stage 3 unavailable. Install the module before closing the service panel.

The independent battery fixture uses the same mounting system. Remove the
yellow cartridge and approach the dark socket with its silver terminal first
and raised ridge facing the top slot. The HUD can ask you to move closer,
align the insertion axis, or rotate the key. If the path is blocked, back out
and clear the approach. Press **E** to seat the cartridge or **Esc** to
interrupt seating and release it. A new obstruction during seating returns
control of the same part to precision manipulation.

Mount definitions carry the mating pose, compatibility tags, keying, access
dependencies, joint metadata, and optional failure strength. The snap path
checks a short alignment turn followed by a direct insertion sweep. Both
stages are checked again during seating. A fixed connection takes effect
when the original body reaches its exact mating pose. Revolute and prismatic
connections are available as definition data.

### Mechanical Interaction settings

Press **E** at the administrative CRT and open **Settings**. Controls lists
bindings and live sensitivity and rotation options. Mechanics holds the
installation settings below. Visuals includes CRT text brightness and
**Fastener Visual Scale (%)**, from 75% to 250% in 5% steps, defaulting to 100%.
It applies immediately to the diameter of installed heads, shanks, and remnants, and to their selection
targets. Shaft length follows the measured material stack. Development contains diagnostics and JSON controls. **Save** persists
the profile in `user://mechanical_interaction_settings.json`. **Reset Defaults**
restores live defaults. Save afterward to keep the reset on restart.

| Field | Default | Range |
| --- | ---: | ---: |
| Acquisition distance | 0.30 m | 0.10–0.60 m |
| Snap distance | 0.20 m | 0.01–0.30 m |
| Insertion-axis tolerance | 30° | 1–60° |
| Key rotation tolerance | 35° | 1–75° |
| Snap duration | 0.20 s | 0.05–1.00 s |

Acquisition must be at least as wide as snap distance. The generator retains
its authored front approach allowance. Clearance checks still apply to all
mounts. **F3** displays the candidate, distance, axis and key errors, path
status, and installation eligibility. When enabled under Development, pickup diagnostics
also log the original pose, contacts, candidate extraction paths, and
clearance failure stage to the Godot console.

**Export JSON** writes `mechanical_interaction_<timestamp>_<ticks>.json`
in the project user-data directory and displays its absolute path. On Linux
the directory defaults to
`~/.local/share/godot/app_userdata/Requisition Denied/`, subject to
`XDG_DATA_HOME`. To import, choose **Browse** or enter the absolute or
`user://` snapshot path and choose **Import JSON**. Save separately to make
it the launch profile.

The snapshot uses schema version 1. Older files default missing scale and
sensitivity fields. Out-of-range scale is rejected and in-range values round
to the nearest 5%.

```json
{
  "schema_version": 1,
  "fastener_visual_scale_percent": 100,
  "controls": {
    "mouse_sensitivity": 0.0025,
    "precision_rotation_sensitivity": 0.009,
    "ads_sensitivity_multiplier": 0.75
  },
  "installation": {
    "acquisition_distance_m": 0.3,
    "snap_distance_m": 0.2,
    "axis_tolerance_degrees": 30.0,
    "key_rotation_tolerance_degrees": 35.0,
    "snap_duration_seconds": 0.2
  },
  "pickup": { "show_clearance_diagnostics": true },
  "rotation": { "invert_horizontal": false, "invert_vertical": false },
  "debug": { "show_alignment_diagnostics": true }
}
```

## Uni-Bolt™ fastening and structural tests

The installation tool is on the floor ahead and left of Otis's spawn. Use the southwest scrap dispenser for plates, angles, bars and gussets; obsolete
authored test stock has been removed. The
orange-faced structural test ram is west of the storage crate. Approach the
yellow-trimmed hydraulic pillar beside it and press **E** for **Force −**,
**Force +**, **Extend**, **Retract**, **Stop**, and **Reset**. The slider jumps
between force presets from 60 to 24,000. The readout shows actual load, force
limit, stroke and status. Stop holds the current stroke. Reset retracts the
ram and preserves damage. F5–F7 remain available as development shortcuts.

| Input | Action |
| --- | --- |
| Left mouse | Install or remove an individual fastener with the tool equipped |
| Right mouse (hold) | Aim down sights and pin a suspended workpiece at its current world pose |
| R | Activate the configured removal behavior |
| G (hold / tap) | Acquire a loose workpiece / place the grabbed workpiece while carrying the Uni-Bolt |
| 1 | Stow the equipped Uni-Bolt, including during a supported world grab |
| 2 by default | Retrieve the Uni-Bolt from its assigned belt holster |
| X | Drop the equipped Uni-Bolt using the ordinary collision-safe drop check |
| F5 | Extend or retract the ram |
| F6 / Shift+F6 | Increase or decrease the ram force limit |
| F7 | Reset and retract the ram |
| V / B | Cycle test grades / refill the selected grade while equipped |

To fasten while holding a part, equip the tool and hold **G** on a loose
plate or angle. You can also stow the tool with **1**, start manipulating a
workpiece, then press **1** to retrieve the tool and keep adjusting the part.
With empty storage, look at a loose tool in reach and press **1** during a
world grab to equip it. Holding **RMB** pins the workpiece and aligns the
sights with the center ray. Releasing **RMB** smoothly resumes camera-relative
positioning. Use the wheel and middle mouse to adjust the workpiece outside ADS.
Aim through the part into its backing and click. The first successful bolt
transfers control to the assembly immediately. Additional clicks at separate
locations reinforce that body pair. Press **R** and aim at each bolt head to
remove it. Removing the last bolt on an edge restores ordinary interaction
where the resulting island is free.

The installation ray follows the center sight. A short second ray along the
surface normal identifies the backing material and a reverse ray checks that
the entry body is close to it. A bolt is 152.4 mm long. The tool allows a 25 mm
maximum gap at the interface and reserves 6 mm of engagement. The crate can be
anchored through its exposed lower skids by aiming down at them from the side.
The full crate body is too thick for a through-fastener.

| Grade | Strength units | Finish |
| --- | ---: | --- |
| Standard | 100 | Satin steel |
| Grade 8 | 300 | Polished champagne brass |
| MegaBolt | 9,999 | Dark bronze with a faint violet identification ring |

The 20-round magazine holds one grade. Intact rounds recover with their
original IDs and grades. Full or mismatched recoveries go to reserve. The
development grade selector loads matching reserves before topping up with
test rounds. Failed bolts leave a visible remnant.

The ram applies a capped impulse to a free specimen and stalls under a fixed
reaction. Force presets range from 60 to 24,000 units. For a sideways load
test, put an angle against the narrow reaction web near the end of the ram
stroke. Leave the free leg projecting into the ram's path. F3 shows body pair,
depth, group, individual loads and strengths, and recent failures. The ram
readout includes configured and estimated force, travel, displacement and
the last failed group. The piston sleeves follow the actual swept pushing
plate, including at stalls. Reset retracts the ram while preserving damage.
F3 labels applied load and rated strength separately. A zero applied load
is the expected reading for a newly installed fastener.

Freeform groups retain original bodies, local attachment transforms and
individual bolt records. Each connected island uses one simulated compound
collider. When a group splits, the detached bodies recover their original
collision and inherit the island's velocity. The load estimate shares direct
force and adds a moment based on application point, direction and bolt
spacing. The most overloaded bolt fails first and the surviving bolts are
evaluated again. Anchored islands use the shortest available path to a fixed
support. After that path breaks, a new support must exist to carry the same
reaction. On later ram contacts, a free island transmits acceleration loads
based on downstream mass and its lever arm. Redundant loops have no inferred
free-island branch load. This is a gameplay approximation for ram and explicit
test loads. A committed bolt that overloads reports its failure in the HUD.
Ordinary collisions do not accumulate fastener damage. Compound islands can
be pushed physically. To precision-grab an individual member, detach it
first. Fastening data and ammunition remain session-local.

## Development scrap rack

Press **E** at the rack on the southwest wall. Choose a stock profile and
press **Dispense One**. Remove the part from the marked pad before dispensing
another. The rack offers 27 rigid steel variants with dimensions, calculated
mass and profile icons. Round tubing uses 12 convex wall segments. Use
**Settings → Development → Clear Loose Scrap** twice to clear loose dispensed
stock while preserving held pieces, bolted assemblies and permanent equipment.

In **Settings → Controls**, choose Toggle, Timed or Hold for **R**. Timed is
the default at five seconds. A successful removal restarts the timer and an
open terminal pauses it. Save to keep the setting across sessions. **V**
cycles the grade and **B** refills test ammunition.

## Structure

- `scenes/facility.tscn`: project entry point, Otis and interaction UI.
- `scenes/otis.tscn`: reusable `CharacterBody3D`, capsule collider, camera.
- `scripts/world/`: authoritative object Resources, interactable body, primitive room builder.
- `data/objects/`: crate, generator, terminal and wrench definitions and their action lists.
- `scripts/actions/interaction_service.gd`: action permission and execution gate.
- `scripts/knowledge/player_knowledge.gd`: per-actor learned snapshots, independent of world Resources.
- `scripts/player/`: chassis, locomotion, equipment, shared precision manipulation, supported drag,
  and the NORMAL/LOWERED presentation poses for handheld items.
- `scripts/ui/`: contextual HUD, terminal camera and input ownership, and the in-world terminal display.
- `scripts/fastening/`: physical attachment graph, grade and bolt records, installation tool and ram.
- `scripts/administration/`: Facility-owned messages, requisition records and administrative events.
- `tests/`: engine-level validation and startup smoke test.

World state does not contain an `inspected` flag: inspection state belongs to
Otis's `PlayerKnowledge`, queried by object ID. No other actor automatically
receives those records. Changed observations can produce additional snapshots
for the same object without increasing the inspected-object count.

To add an interactable, create an `ObjectDefinition` Resource with a stable,
unique ID, attach it to an `InteractableObject` body, and supply collision and
visual children. `properties` permits future world attributes. Resource action
IDs drive the shared menu. `inspect`, `pick_up` and `move` execute through the
service. The workstation's `use_terminal` action transfers camera and input
ownership after the same range and sight check. Manipulation actions are
derived from current instance mobility and state.

The chassis supplies walking speed and acceleration. Otis's scene exposes mouse
sensitivity, FOV, gravity, interaction reach, and the E hold threshold. Rendering uses Compatibility mode for a modest
hardware baseline; lighting is deliberately simple.

## Validation

```bash
export GODOT_BIN="$HOME/.local/bin/godot48"
bash tests/validate.sh
```

The wrapper imports a fresh checkout, runs the GDScript integration suite, and
launches the main scene for 120 physics frames. It fails on script/runtime error
diagnostics even when the engine returns zero. No third-party test addon is needed.

For graphical validation, run the suite without `--headless`:

```bash
"$GODOT_BIN" --path . --script tests/validate_facility.gd
"$GODOT_BIN" --path . --script tests/validate_mobility.gd
"$GODOT_BIN" --path . --script tests/validate_manipulation_followup.gd
"$GODOT_BIN" --path . --script tests/validate_terminal.gd
```

Graphical validation additionally checks captured mouse state, movement and
mouse-look. Set `RD_SCREENSHOT=/absolute/path.png` to capture the inspection UI
at the end. Headless display servers cannot capture a real pointer, so those
pointer assertions are deferred to graphical validation.

See [final pose/configuration validation](docs/rd-002-final-polish.md),
[RD-002 architecture, manual testing and limitations](docs/rd-002-testing.md)
and the [RD-001 regression walkthrough](docs/rd-001-testing.md).

### Linux application and equipment

Install the development checkout in your applications menu with
`./packaging/linux/install`. See the [RD-016 guide](docs/rd-016-equipment.md)
for the main menu, modular belt, hotkeys, checkpoints, and Engineering Test Hall playtesting.
