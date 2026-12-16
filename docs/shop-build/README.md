# The Unsolicited Supervisor

An unofficial shop project: if a robot welder could make something for its own
workbench, it might start with another set of eyes. This one is a stationary
powered inspection stand and shelf, not a new kind of NPC.

**Order:** Engineering Test Hall → robotics station or scrap rack → Hall Jigs →
**E · Unsolicited Supervisor** → Deliver Hall Jig. Clear the delivery pad first.

- Halfway up the twin steel posts is a cantilevered shelf for small loose stock.
- Fit an object on the shelf. Use the head or VC-1 interaction menu to select
  **Pilot Machine · Development**. Look down with the vertical mouse movement
  and inspect through the real OH-I pupil. Escape returns to Otis.
- Use the head's **Cycle pose** interaction to change its powered pan position
  before entering the view. Horizontal pilot input steers drive hardware;
  this fixture deliberately has no drive, arms, or autonomous behavior.
- The assembly weighs about 150 kg. Try supported dragging instead of lifting
  it freehand. Remove the BP-I's bolt to make the camera go offline; reinstall
  it and restore power. Avoid knocking the tall stand over.
- Checkpoint normally. It is ordinary catalog equipment, not a bespoke save
  entity; the order menu does not need to exist for existing articles to load.

## Build record

| Item | Quantity |
| --- | ---: |
| 750 × 430 × 18 mm steel base plate | 1 |
| 1,250 × 75 × 18 mm vertical flat bars | 2 |
| 500 × 430 × 18 mm plates (crown and shelf) | 2 |
| BP-I battery | 1 |
| VC-1 controller | 1 |
| OH-I survey head | 1 |

Six structural connections, twelve 60 mm fillets, 720 mm deposited length,
three removable service fasteners. The normal weld API validates each short
segment against the two physical surfaces. The delivery fixture stages parts
and deposits beads deterministically; it does not replay handheld LF-01 input.
No new stock definitions, geometry assets, persistence format, or power rules.

## Verification

Run `godot --headless --fixed-fps 60 --script tests/fixtures/shop_build/supervisor.gd`
after project import. Checks cover partial-delivery rollback, real menu ordering,
weld length and connectivity, same-frame duplicate prevention, gravity settling,
shelf support, pilot entry, pitch and pan, checkpoint save and reconstruction,
and removal of the battery. This is a simulated fabrication, not a structural
rating or a substitute for a native graphical playtest. The view-frustum test
does not verify visual occlusion or readability.
