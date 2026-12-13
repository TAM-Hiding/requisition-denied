# RD-017 industrial maintenance

## Playtest the service bay

1. Start **Engineering Test Hall**. Pick up and wear the service belt at the equipment bench. The default belt has the wrench on **3** and hammer on **4**. The Systems Test Chamber wrench also fits the job.
2. Visit the lockers on the west wall near the Hall entrance. Aim at a door and tap **E**. Step out of its swing if it stops. One locker has a toolbox and an empty returns crate. Aim at the toolbox, press **E**, then choose **Open Search**. Lift the shim pack clear of the rim to retrieve it. Close the box with **Esc**. The box can stay on its shelf throughout. Workshop cabinets use the same hinged doors.
3. Walk through the personnel doorway to the Systems Test Chamber. Find the green **AUX / 01** generator and its **SERVICE ACCESS** panel. Work within 1.8 m. The upper-left corner has a visibly folded flange. Aim at the fold and strike three times with the hammer using the left mouse button. The straightened flange retains a crease.
4. Switch to the wrench. Click the exposed upper bolt to remove it. Aim at the lower-right bolt and hold the left mouse button. Use the left and right arrow keys to keep the indicator inside the green band. Travel accumulates inside the band. Stress accumulates outside it. Releasing the mouse pauses the operation with the same travel and stress.
5. When the bolt loosens, click it again to remove it. For the failure path, sustain pressure outside the band until the head shears. The stud stays on the generator when the cover comes off.
6. Aim at the center of the panel and use **E → Remove**. The existing power module is accessible after the last retainer releases.

With the panel mounted, aim at it and press **F8** to reconfigure the fixture. It cycles ordinary service, seizure, bent corner, combined damage, and sampled wear. The initial condition is combined damage. Sampled wear is assigned on configuration and stays stable during inspection. To repeat after removing the panel, reinstall it at its original mount.

## Checkpoints and launch

**T → Save equipment** reports the result. **Continue equipment checkpoint** starts a fresh Facility and restores registered equipment, loaded belt attachments, hotkeys and the held item. The menu shows the previous save time in UTC. New Game and Engineering Test Hall start fresh sessions. Furniture, loose search fixtures and mechanical damage are session-local. Return registered items from a world box before saving. A rejected save gives the reason and preserves the last usable file.

The RD-016B writer accepted a registered item more than 200 m from the origin even though the restore validator rejected that position. The graphical reproduction saved successfully and then returned to the default equipment on Continue. RD-017 validates the equipment plan and world poses before replacing the checkpoint. This reproduces one explanation for the reported symptom. The original playtest sequence is unknown.

Both Linux entry points use the same project path and Godot user directory. The launcher validates Godot 4.7.2, checks the checkout and project-file fingerprint, and refreshes missing or stale import data. A failed import is retried on the next launch. Run `packaging/linux/install` to update a user-local desktop installation. The installed wrapper logs startup failures in `${XDG_STATE_HOME:-~/.local/state}/requisition-denied/launch.log`. The terminal entry point remains `packaging/linux/launch`.

## Implementation and verification

ServiceFastener owns each bolt's condition, travel and stress. The panel resolves physical contact regions and derives retention from its independent bolts. The existing mechanical mount enforces retention for ordinary and impact-driven detachment. The hammer uses a bounded impulse on dynamic bodies, a short recovery and contact-specific panel correction. Locker doors test their swing against the world each physics step. Search uses the existing live container ownership, mass and extraction rules.

Install Godot 4.7.2 and run `bash tests/validate.sh`. The RD-017 suite covers authored conditions, wrench outcomes, retention, mount-side remnants, locker access, fixed search walls and checkpoint preservation. The Linux launcher test covers compatible and incompatible Snap dispatch names, resource updates, cache loss, unchanged launches, and retrying a failed import.

Independent graphical review exercised the closed door, open shelf search, both wrench outcomes, hammer contacts, release of the cover and Continue through the installed desktop wrapper. It caught hinge interference and a search view closing after a loose item crossed the player's line of sight. Both fixes were replayed.

## Playtest images

| Storage | Service bay |
| --- | --- |
| [Open locker](maintenance/open-locker.webp) | [Bent flange](maintenance/bent-flange.webp) |
| [Toolbox on the shelf](maintenance/shelf-toolbox.webp) | [Hammer strike](maintenance/hammer-strike.webp) |
| [Wrench balance](maintenance/wrench-balance.webp) | [Corrected flange](maintenance/corrected-flange.webp) |
| [Loosened bolt](maintenance/bolt-loosened.webp) | [Sheared stud](maintenance/broken-stud.webp) |
| [Wrench under load](maintenance/wrench-progress.webp) | [Released generator panel](maintenance/generator-access.webp) |

Sliding drawers, detached bolt heads, fastener replacement and extraction, machinery quality scoring and world saves are deferred. The representative toolbox has a hinged lid. Other lidded boxes use the existing removable-lid presentation.
