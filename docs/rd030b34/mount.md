# RD-030B.3 field replacement

![OH-III mill head and relocated control cluster on the service torso](head.webp)

Godot 4.8 Compatibility capture with an inspection camera after crane release. The two new brass bolt heads are visible at the back of the mill flange and the front of the VC flange.

## What failed

At 9f0de30 the 290 mm OH-III flange and its 219 mm radius swept head interfere with the VC-1 at its original location. Moving the stub alone leaves too little room. Even after removing the controller, a visible corner pad viewed at 61.38° from normal returned INVALID APPROACH DIRECTION. The common approach test rejected every sight line beyond 60° before checking the backing. A steeper side view of the same pad worked. An overhead ray hits the head envelope.

I could acquire the bare RF-II crown with J from an elevated eye position on the baseline. I found no independent torso ownership failure in that case. The placement solver correctly rejected the occupied space. The torso's 360 × 300 mm top plate has finite edges and its standing height can hide the top face from a floor-level view.

## Change

Mark physical optical, limb, deck centre and vehicle mounting plates with the same pad metadata as the frame and adapters. The existing compound probe copies carry this metadata. Allow sight lines up to 72° from normal only on the broad faces of marked box pads. Drilling still follows the actual surface normal. Ordinary material, narrow rims, housings and curved deck leaves retain 60°. No changes to clearance, visibility, strength, drilling depth or backing rules.

## Native trial

1. Support the service torso with the crane before removing power or control. Remove the stub and VC-1. Hoist, lower and leave both feet beneath the frame.
2. Work from an elevated position. J the OH-III onto the front of the crown, pointing forward. The tested flange centre was 135 mm forward of the torso centre, about 15 mm inside the front edge. Sight across the flange from the side toward a **rear** corner land under the overhang and fit an ordinary Uni-Bolt II.
3. Place the VC-1 behind the head. The tested centre was 185 mm aft, with its front flange overlapping the crown. Use free placement for this overhang. Bolt through the exposed front side of the flange into the crown. Ensure the head can sweep clear.
4. Release the strap, pilot through the mill camera, tilt and walk. Release W and let the machine settle before leaving the pilot view. Save, exit, Continue and verify the optics and balance.

## Automated evidence

Run tests/fixtures/rd030b34/mount.gd headless at 60 fixed fps, then repeat with `-- --restore` in the same disposable user directory. The first process stages the hook, loose parts and camera, uses physical hoist travel, real placement clearance and J goal, and calls the normal probe, installation and removal paths. It does not automate mouse handling of the parts. A separate post-save jig checks 48 pad owners on 28 OEM, battery and controller articles, including broad faces and narrow rims. OH-I, II and III each attach to tilted fabricated plate. The fixture rejects grazing sight lines and the obstructed overhead shot.

The local trial passed 164 checks followed by 44 in a fresh process. The unpowered torso rose 363 mm. The modified biped walked 1.065 m, then stood supported for 180/180 samples after exiting and again after Continue. Drift measured 0.1 mm and 4.2 mm respectively. The second process restored 12 moving links, checked the OH-III and battery, re-saved and compared all seven bolts.

A separate abrupt pilot exit while striding tipped the top-heavy test build. During that fall the checkpoint validator rejected a 75.76° hip angle. Repeating the trial with six additional seconds to settle allowed the checkpoint to publish. This trial does not establish recovery from a fall or checkpoint validity during a violent transient. Existing stance, hinge validation and power rules remain in force.
