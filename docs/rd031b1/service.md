# Wayfarer field service

Find the low green press by the curved wall. Move onto its striped plate with **WASD**. Two failed legs leave an arm crawl. If neither hand works, walk onto the same plate. It responds to a foot or torso, so looking down at a small button is optional.

| Default control | Action |
| --- | --- |
| **E** on the plate | Dock. The panel opens on the first failed drive or the left ankle. |
| **Drag a library card onto its highlighted joint** | Fit the stocked part or manufacture and fit it with the indicated materials. |
| **Click a card** | Compare the specification and recipe, then click **Fit from stock** or **Make + fit**. |
| **Load from pad** | Feed the loose material on the pad or in the precision grip into the press. |
| **Right click** | Cancel a drag. |
| **↑ ↓** | Inspect the five installed drives, their serials and operating states. |
| **← →** | Compare compatible stock for the selected joint. |
| **Enter** | Command one exchange. The ram takes about 1.35 seconds. |
| **Esc** or **E** while docked | Release. During a stroke this cancels the exchange. |
| **Alt** after release | Change posture. Stand up after a crawl when overhead clearance allows. |

The original rough ankle still runs. Replacing it removes the irregular sound and restores 0.35 m/s of rated walking speed. A clean descent also allows keeping it. The left forearm accepts a standard drive or the visibly different service forearm, which adds 250 N of manipulation force and 2 kg of chassis mass.

Six protected rack positions supply all five drives plus the optional power grip. To hand-feed a found spare, aim at a yellow-banded carrier and hold **Shift + G** for precision placement. Bring it close to the press and dock with **E**, or set it on the plate first. Check the selected drive and spare before pressing **Enter**. The empty steel carrier stays in the department.

## Build a lift leg

Pull a medium round tube and medium square tube onto the marked floor. Look for the straight **800 mm round** and **750 mm square** pieces among the settling hardware. Bring them one at a time if convenient. Hold **Shift + G** for precision placement. Step on the pad with the piece or leave it on the stripes. Use **E** and click **Load from pad**. Only loose compatible material within the pad or currently in the precision grip can enter the feed bin. The press takes all eligible pieces indicated in the count. They stay in the bin until spent. You cannot unload a piece in this build.

Choose a left or right lift leg. The card shows which pieces you have and what is missing. Drag it onto the matching shin or choose **Make + fit**. The panel shrinks while the arm works. Forming adds 1.15 seconds to the 1.35-second exchange. **Esc** before the latch cancels without spending the recipe. The protected spares are still available if you cannot gather material.

| Part | Steel feed per part | Effect |
| --- | --- | --- |
| Forearm, either side | Round tube 400 mm + rod 350 mm | Standard hand drive |
| Power grip, left | Square tube 400 mm + rod 350 mm | +250 N grip, +2 kg |
| Shin, either side | Square tube 750 mm + rod 350 mm | Standard walking drive |
| Lift leg, either side | Round tube 800 mm + square tube 750 mm | +18 kg lift with working arms, +4 kg mass, −0.30 m/s walking with both legs online |
| Ankle, left | Flat bar 320 mm + rod 350 mm | Quiet, recovers the original rough drive's speed penalty |

A complete part in reach has priority. Its recipe is shown for reference and uses no stock. Left and right lift legs share a feed bin. Making either one updates both cards. This is a fixed recipe press with internal tooling. It tracks whole pieces and cartridge identities. It does not model cutting waste or loose subcomponents.

## What the press checks

Stock comes from a fixture within 3 m of the cradle or a matching carrier in reach. The aperture and the path to the joint must be clear at both ends of the stroke. If the press reports a blockage, release and shift on the plate or move the obstruction. The fixed casing protects the stock and the return drawer. The ram and clamps are animated with collision queries for clearance. Their moving jaws do not simulate loose fasteners or crushing forces.

A completed stroke changes one serial on Otis, empties one stock position and retains the removed cartridge and condition in a numbered tray position. The tray holds 20 cartridges. Returns stay secured for this playtest. Whole-frame exchange, cross-frame transfer and the broader parts catalog remain separate work.

## Repeat the checks

From the source checkout with Godot 4.8 stable on PATH, run the isolated fixture with `bash tests/validate.sh --only rd031b1/service`. It scripts floor starts and sets the 11 availability states directly. It then uses movement actions, dock and exchange keys, postural changes and the real shutter to walk into the transfer bay. Headless execution substitutes the captured-cursor check. The separate opening replay covers physical injury.

The same fixture challenges mismatched stock, cancellation, early and late obstruction, duplicate serials, hand feeding and the power grip. It reloads a published checkpoint into a newly constructed world in the same process and checks the fitted forearm, derived mass, quiet ankle, emptied stock, tray and live serial ownership. For a manual cold check, wait for an exchange to finish, release, save with **F7**, quit and use **Continue**. Dock again and compare the serials with those recorded before quitting.
