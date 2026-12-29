# Wayfarer field service

Find the low green press by the curved wall. Move onto its striped plate with **WASD**. Two failed legs leave an arm crawl. If neither hand works, walk onto the same plate. It responds to a foot or torso, so looking down at a small button is optional.

| Default control | Action |
| --- | --- |
| **E** on the plate | Dock. The panel opens on the first failed drive or the left ankle. |
| **↑ ↓** | Inspect the five installed drives, their serials and operating states. |
| **← →** | Compare compatible stock for the selected joint. |
| **Enter** | Command one exchange. The ram takes about 1.35 seconds. |
| **Esc** or **E** while docked | Release. During a stroke this cancels the exchange. |
| **Alt** after release | Change posture. Stand up after a crawl when overhead clearance allows. |

The original rough ankle still runs. Replacing it removes the irregular sound and restores 0.35 m/s of rated walking speed. A clean descent also allows keeping it. The left forearm accepts a standard drive or the visibly different service forearm, which adds 250 N of manipulation force and 2 kg of chassis mass.

Six protected rack positions supply all five drives plus the optional power grip. To hand-feed a found spare, aim at a yellow-banded carrier and hold **Shift + G** for precision placement. Bring it close to the press and dock with **E**, or set it on the plate first. Check the selected drive and spare before pressing **Enter**. The empty steel carrier stays in the department.

## What the press checks

Stock comes from a fixture within 3 m of the cradle or a matching carrier in reach. The aperture and the path to the joint must be clear at both ends of the stroke. If the press reports a blockage, release and shift on the plate or move the obstruction. The fixed casing protects the stock and the return drawer. The ram and clamps are animated with collision queries for clearance. Their moving jaws do not simulate loose fasteners or crushing forces.

A completed stroke changes one serial on Otis, empties one stock position and retains the removed cartridge and condition in a numbered tray position. The tray holds 20 cartridges. Returns stay secured for this playtest. Whole-frame exchange, cross-frame transfer and the broader parts catalog remain separate work.

## Repeat the checks

From the source checkout with Godot 4.8 stable on PATH, run the isolated fixture with `bash tests/validate.sh --only rd031b1/service`. It scripts floor starts and sets the 11 availability states directly. It then uses movement actions, dock and exchange keys, postural changes and the real shutter to walk into the transfer bay. Headless execution substitutes the captured-cursor check. The separate opening replay covers physical injury.

The same fixture challenges mismatched stock, cancellation, early and late obstruction, duplicate serials, hand feeding and the power grip. It reloads a published checkpoint into a newly constructed world in the same process and checks the fitted forearm, derived mass, quiet ankle, emptied stock, tray and live serial ownership. For a manual cold check, wait for an exchange to finish, release, save with **F7**, quit and use **Continue**. Dock again and compare the serials with those recorded before quitting.
