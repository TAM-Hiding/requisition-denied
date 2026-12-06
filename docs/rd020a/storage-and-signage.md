# Storage, signs and surface depth

The service toolbox and returns crate below are the original bodies from the retained RD-019 workshop, opened through the live search UI. The driver places each saved item at the same point on a fabrication table for the exterior comparison. It uses the pre-overhaul save in both runs and leaves the file untouched.

| Service toolbox | Reinforced returns crate |
| --- | --- |
| [Closed and searched, before and after](storage-review/toolbox.webp) | [Closed and searched, before and after](storage-review/crate.webp) |

The open toolbox now shows its latch pair, pressed lid, rolled hinge, identification strip and original three packed items. The original gauge, fittings and rotated shim remain at their saved positions. The empty returns crate has its own dimensions, side handles, corner guards and marking. Both the exterior and the search viewport reference the same mesh resources. The rigid maintenance box, small parts box and open bin use this path too. Wearable pouches reuse their own canvas finish and webbing mesh on the moving front pleat. Their flexible search walls and the personal satchel retain their plow response.

Rigid search geometry uses the original five fixed interior boundaries and the transparent extraction gate. Case bodies, stored items, capacities, and contact shapes keep their existing IDs and dimensions. Moving the search camera up and back frames the open lid. The front and lid identification strips are mesh lettering, so the same artwork travels through held-item projection.

## Sign density

The two principal doorway signs and two storage-cell entrance plates survive. Across those doorway signs and the industrial wall bays, the large environmental signs and compartment stencils fell from **15 to 7**. The west equipment bay keeps one department identifier. The chamber terminal carries the QA instruction **RECORD EVERY INTERVENTION**, and the mezzanine disconnect carries **LOG ISOLATION BEFORE ENTRY**. Small equipment plates and the delivery floor marking remain near the equipment they identify. [Matched wall views](storage-review/signage.webp)

The removable-sign investigation used the extractor plate as the candidate. Its enamel and rivets belong to static wall batches, while the generator cover's studs belong to a mechanical mount with persistent occupants. Detaching this sign would require a separate world body, fastening host and way to reconstruct the new authored object when loading an existing v1 world. Physical sign removal is deferred. The plate rivets are decorative and the extractor's disconnect is operable.

## Surface corrections

| Surface reviewed | Geometry and correction |
| --- | --- |
| Locker shelves and divider | The divider and shelf fronts overlapped on the same plane at each crossing. The divider's render spans now end at each shelf and its front edge sits behind the shelf nose. The original continuous collision strip remains. |
| Stamped cabinet door | Border strips formerly crossed at their ends. Each horizontal strip now ends between the side strips. |
| Portable case seams | The old carry-case walls overlapped along all four corners. The front and rear walls now fit between the end walls. The folded rim follows the same joints. |
| Bandsaw bed | Machined rests and the bed casting had the same visible top plane. The render casting sits 2 mm below its original work plane. The contact faces retain their original heights. |
| Sign face and mounting | Enamel stands on the wall datum. The applied tab and lettering step out by 1.2 mm each. Printed type respects depth. |
| Wall trim and electrical housings | Hall formwork seams already stood proud of their concrete faces. Enclosure lids already had a stepped face with a graphite reveal. These received no blanket offsets. |

The graphical run used a front locker view and a seven-step camera sweep to an oblique view with the saved door open. It also viewed the two-sided doorway plate obliquely. Shift, overcast and economy lighting preserved a continuous shelf nose, clean door edges and occluding sign type at the sampled angles. [Three-preset review](storage-review/surface-pass.webp)

The maintenance suite passed 55 checks, including shared render resources for all five rigid case types, open hinge pose, printed identity, floor alignment, and six fixed boundaries. The equipment refinement suite passed 54 checks, including ray occlusion, physical lift and extraction, re-storage, and searching a carried case.

The repeatable capture driver is [rd020a_storage_review.gd](../../tests/fixtures/rd020a_storage_review.gd). Set up a graphical Godot session and run from the project root.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1152x648 \
  --fixed-fps 60 --script tests/fixtures/rd020a_storage_review.gd -- \
  "$PWD/tests/fixtures/rd019-world-v1.json" /tmp/rd020a-storage-review
```
