# RD-030A • Onboard optics

## Bench setup

Bolt the flat underside to stock carrying a single healthy control cluster and sufficient battery output. The square base is 12 mm thick. Aim down through any of the four bright pads, each 16 mm in from both edges. The arrow points forward at zero pan. The housing follows the flange even when installed sideways or inverted. A head is optional.

| Model | Package | Mass | Draw | Base / pad pitch | Pupil height | Vertical field | Pan |
|---|---|---:|---:|---:|---:|---:|---:|
| OC-1 stub | Visible | 0.72 kg | 3 W | 120 / 88 mm | 89 mm | 65° | Fixed |
| OC-3 stalk | Visible, raised | 1.23 kg | 4 W | 120 / 88 mm | 373 mm | 73° | Fixed |
| OH-I survey | Wide | 3.5 kg | 6 W | 155 / 123 mm | 123 mm | 86° | ±70° |
| OH-II service | Visible, UV receiver and lamp | 9 kg | 11 W | 216 / 184 mm | 171 mm | 65° | ±85° |
| OH-III mill | Telephoto | 21 kg | 18 W | 290 / 258 mm | 228 mm | 38° | ±55° |

During placement or inspection the cyan frustum projects the active viewport aspect at 450 mm, with the centre ray along local −Z. Cycle the powered head pose to check clearance and framing. The pan bearing turns the cassette and pupil together. A fixed cylindrical collision envelope reserves the swept housing volume. This prototype does not simulate motor reaction torques or change the rigid assembly's inertia while panning.

## Checking the feeds

Use E on an optic to edit its label, preferred slot and primary designation, or enter its onboard view.

- Ctrl+1 through Ctrl+0 select slots one through ten within the current physical assembly. Ctrl+Tab returns to the primary. E or Escape exits. Bare digits return to Otis and pass through to equipment. Shift+digits remain reserved.
- The lowest serial settles conflicting assignments after a merge. Explicit slots take precedence. Remaining cameras fill gaps by serial. Broken sensors keep their slots unavailable. Beyond ten slots, enter the sensor directly or mark it primary.
- Primary defaults to the first healthy head, then a healthy standalone camera. Loss of the active sensor, its control connection or electrical supply returns to Otis. Viewing leaves ownership and chassis axes alone. The active video session is transient.
- For a UV check, face the OH-II towards the **back** of a second camera about one metre away. Look for “UV / 17” beneath the model number. The fluorescent ink is revealed within 3 m and about 30° of the service axis. Normal depth testing keeps opaque objects in front of the text. Switch to ordinary visible light to conceal it.

## Cassette standard

Keep the base datum, bearing and mounting fasteners independent of the lens cartridge. Place the entrance pupil immediately beyond the front retainer inside the rotating assembly and define its vertical field in degrees. Preserve the stock serial and preferred slot when extending an assembly. Include the power draw of each fitted receiver and emitter. Model the receiver aperture separately from any light source.

Visible, wide and telephoto use ordinary perspective projection. The service variant couples the receiver and lamp for a controlled ink demonstration. Near-infrared inspection and thermal sensing are future package definitions for compatible reflective markings and equipment heat signatures respectively. No spectral simulation, general-purpose hidden-object detection or field-swapping UI is included.

Run `godot48 --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/optics.gd` from the project root. The fixture uses the real assembly graph and two bolted feeds. Confirm surface readability, occlusion and frustum alignment visually in a graphical session.
