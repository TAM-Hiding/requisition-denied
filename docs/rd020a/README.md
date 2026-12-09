# RD-020A · Operating the Facility

Continue an existing RD-019 or RD-020 world from the main menu. The plant switches, crane and tool contacts can all be tried in that world. To update an existing Linux checkout, close the game and run the following inside the repository.

```sh
git fetch origin
git switch feature/rd-020-visual-identity
git pull --ff-only
packaging/linux/launch
```

## Listening and operation

| Try this | Listen or look for |
| --- | --- |
| Walk the concrete Hall floor, climb the grated stairs, then cross the steel mezzanine. Crouch, sprint, jump and land. | Each surface changes the foot contact. Cadence follows travel and landing strength follows impact. [Walking and equipment recording](review/operator.flac) |
| Draw and dock a tool at Otis’s belt. Open a toolbox, lift the lid and move a tool between it and the hand. | A successful transfer makes a short sound at the item or equipment mount. The open case retains its exterior hardware and visible contents. [Container and cabinet comparisons](storage-and-signage.md) |
| Strike the Hall floor, steel deck and a sheet panel with the hammer. Operate a wrench on an installed bolt and try the Uni-Bolt with an invalid target. | Hammer contact changes with the struck material. Listen for the difference between wrench loading, release and damage, and between fastening and denial. [Original and revised hammer comparison](review/hammer-comparison.flac) |
| Press E at the extractor, pump and generator disconnects. Step away while each motor runs, then switch it off. | Watch the moving part and listen for spin-up, operation and coast-down. Remove the generator module to test the interlock. [Control locations and operating instructions](machinery.md) · [Plant recording](review/plant.flac) |
| Operate trolley, bridge and hoist separately with the existing crane remote. Follow the cable from the bridge feed to the trolley. Approach Aurora, let her move, and step away. | The cable gathers and extends through the trolley travel. Motor noise follows the moving hardware. Aurora’s rotor and occasional corrections follow her chassis. [Crane with sound](crane-festoon.mp4) · [Aurora with sound](aurora-motion.mp4) |
| Place an angle flush across the upper flange of a free beam, slide it sideways, release, then re-grab. | Flush contact permits the slide. Deliberately pushing into the flange still blocks release. [Reproduction and measured limits](fabrication.md) |
| Save at the administrative terminal with the Hall motors running and generator isolated. Quit and Continue. | The two local motors resume, the generator stays quiet and inventory and assemblies retain their identities. [Restart and mixer evidence](review/audio-and-restart.md) |

## Audio settings and implementation

Open **Settings → Audio** from the menu or terminal. Master controls final output. Ambience controls the distant vent, electrical bed and occasional settling. Machinery controls motors and Aurora propulsion. Movement covers Otis’s chassis and foot contacts. Equipment covers tool and physical interactions. Interface carries feedback. Dialogue reserves a separate mix for future speech. Each control runs from 0 to 100 and updates immediately. Select **Save Audio Settings** to retain the levels through a restart. Older settings load with all audio levels at 100.

The Facility owns one mixer. Sources request a named one-shot at a world position or set the target level of a loop attached to a moving part. The mixer creates spatial voices, follows running loops and releases finished voices. At most 32 voices can sound together, including up to 20 one-shots. Per-cue caps and per-source cooldowns limit repeated contacts. One-shots choose among three takes without repeating the previous take and add small pitch and gain variations. Room boundaries reduce the level by 9 dB in addition to normal distance attenuation. This models the two authored spaces at room scale. Individual walls and door openings have no acoustic simulation.

Impact classification uses the two materials, effective mass and measured motion. Sampling only after significant momentum changes avoids making a resting assembly chatter or changing its physics contact reporting. The two ambient beds originate at fixed plant locations. Sparse structural settling occurs at irregular intervals. Machine loops follow actual operation and switch state. Saved worlds retain the operating state needed to reconstruct the sound. Audio players and random take choices are transient.

[Crane cable model and Aurora dialogue interface](crane-and-aurora.md) · [Original sound bank manifest and provenance](audio-assets.md) · [Asset construction conventions](../rd020-industrial-kit.md)

## Operator listening pass

Use familiar headphones or speakers at your normal game volume. Start with the hammer comparison, then play the combined walking and equipment excerpt. The remaining aesthetic decisions are whether steel still sounds squeaky, whether grating reads distinctly at a walk, how prominent the docking clack should be and whether Aurora and the steady machinery leave enough room for quiet. The recordings and level measurements establish what the engine outputs. Listening on the operator’s hardware is still open.
