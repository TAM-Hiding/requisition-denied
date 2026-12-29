# Hands, falling and impact

## Weightless posture

In the unpowered chamber the chassis floats belly down. Opposing hand sweeps, bent elbows, flutter kicks and shoulder roll react to input. Movement of the limbs alone gives no thrust. The eye still has independent look control. Catching the pipe loads the wrists and swings the hips below the hands. The old v02 inspection figures below are comparison data. The v03 swim test also exercises the relocated loose bar and measures palm contact during restoration.

## Try the two routes

Leave the view centered, or turn back to the yellow riser after looking around. Hold **G** until both hands plant. The grip stays on when you release the key. Once the load comes on, hold **Shift + S** to slide, let go of movement to brake, then tap **G** to release. The stock two-hand controls also allow slow upward travel. These are the default bindings. During the weightless interval **Space** pushes off a gripped surface. A mobile article receives the opposite impulse. The nearby loose tube can come down with you.

For the unassisted fall, leave the hands empty. Try holding **A** or **D** through restoration for a different landing. Mouse look remains available. After a hard landing, use normal movement toward the service pad. With both legs offline, Otis braces low until there is enough space to unfold the long prone collider. Move or turn clear of the pipe. **C** switches to the ordinary exterior view for observing the body. An intact frame can leave the ankle alone.

## Scope and forces

Only wake departments attach [motion.gd](../../scripts/awakening/motion.gd) to Otis. The original material, hold gesture, clearance and 0.67 m acquisition tests still run. A vertical collision member tagged by the conduit builder uses a 184 mm palm spacing and a compliant wrist model. Other grips keep their original motion. Gravity acts on the body throughout descent. The capped grip force must decelerate a falling frame before it runs out of wrist travel. There is no catch after leaving reach.

Waving the arms changes pose. The movement controller preserves airborne momentum across that input. The body rotates independently from the eye, with a small damped camera displacement on loading unless reduced motion is enabled. The chassis still owns mass, available lift, travel speed and manipulation force. The service forearm changes the actual rig module, adds 250 N to grip authority and weighs 2 kg more. A disabled arm removes the two-hand grip. Both hands offline prevent precision lifting. A disabled leg removes sprint, jump and ledge traversal. A surviving leg powers an uneven gait. With both legs out, forward speed follows the surviving arm cycle.

## How the first contact is classified

The navigation hull continues to handle movement and sliding. Before that slide, [contact_survey.gd](../../scripts/awakening/contact_survey.gd) casts 19 joint pads from the current 60 Hz skeleton. Each cast includes the root trajectory and relative joint motion. Shoulder, elbow, wrist, palm, knee, ankle, toe and heel are sampled on both sides, with separate crown, chest and pelvis pads. The survey compares the pad velocity to the other body's velocity at the contact point along the surface normal. A moving article contributes its effective mass at that point, including its rotational response.

The trace stores time, region, pad, counterpart, point, normal, approach speed, effective load and outcome. Substep fraction precedes region, pad and counterpart in the ordering. A breaking load starts at 6.25 N·s per supported kilogram. Head and torso impacts transmit a distance-attenuated load to the nearest shoulder or hip. Only a second measured overload within 4 ms can disable another assembly. The incident closes after 12 consecutive supported ticks. Settled checkpoint restoration closes it immediately. The ankle irregularity has its own service condition.

These are swept joint approximations. The hull constrains travel while the lowest airborne pad follows the hull base. Segment velocities are limited to 4.5 m/s relative to the body to prevent an instantaneous pose change from manufacturing a high-speed strike. Mouse yaw is excluded from that derivative. A moving counterpart's point velocity is held constant within a physics tick. Very thin grazing edges, rotational acceleration, high pile density and unusual edited starts warrant further checks.

## Reproducing the measurements

From the imported checkout with an isolated profile, run

```bash
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/contacts.gd
```

This instrumented chamber uses the production character, a measured drop, a static grip and the Builder's triangulated floor. The headless adapter replaces the cursor capture check. The following are fixture observations on Linux with Godot 4.8 and Jolt.

| Trial | Observation |
| --- | --- |
| Full 9.85 m descent | 61 mm sag under load. 7.67 s of slide input, with braking tested separately. No lost drive. |
| Let go halfway | Released at 4.975 m and lost both legs. |
| Delayed catch | Held at 100 ms after restoration. A 567 ms delay overloaded the wrists. |
| Matched drops | Neutral struck both feet. Left roll struck the left foot first. Right roll led with the right wrist, followed by the right foot 2.0 ms later. |
| Small solid fixture at each selected pad | The four limb strikes each disabled the struck limb. The crown and chest trials loaded the left shoulder and hip respectively. |
| Elbow glance | 14 m/s downward and 0.70 m/s into the wall. No failure. |
| Counter-moving article | A 180 kg body hit the left elbow at 11.98 m/s relative speed. The transmitted load was 8.29 N·s/kg. A later staged rebound caused no additional loss. |
| Eleven availability states | All advanced under player movement. Both legs offline covered 0.575 m in the first second in open space. |

The separate authored-plan replay in the evidence uses the initial sight line at tick 1176. The static riser supported an undamaged descent. With no grip, both toe contacts struck the chamber slab at approximately 13.88 and 13.79 m/s. A third run aimed at the loose tube. It moved with the falling body, and both feet struck the slab at approximately 10.98 m/s. These were scripted headless trials. The whole-body plate uses exact exported pose triangles rendered separately in Blender Cycles. Native camera comfort and grip feel remain player checks.
