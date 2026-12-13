# Recovering an overturned chassis with OC-01

In the reproduced Stage II build, an overturned vehicle lifted through its original eyes in both RD-022A and RD-022B. The rear battery remained bolted upside down beneath the deck and the replaced wheel lay separately on the floor. A fixed obstruction produced the reported symptom: the hoist wound in, the slings tightened, and the chassis stopped. RD-022B identifies that contact and stops winding before the sling extends beyond checkpoint reach. The operator’s original jammed world was unavailable, so its particular cause remains open.

| Grounded after overturning | Raised on the same two eyes |
| --- | --- |
| ![Fabricated cart resting on its overturned seat and edge in the Engineering Test Hall.](crane/overturned.webp) | ![The same cart hanging clear of the floor with the wheels, under-deck battery and seat still attached.](crane/after-lift.webp) |

The fixed-camera gameplay captures show the same lift. The 21 retaining bolts remained installed. At the end of the rendered run the load origin had risen **1.484 m** and the two legs carried **3.34 and 0.86 kN**. The chassis rotated freely around its suspension throughout the lift.

## What an apparent stall means

- **Structurally anchored to a named surface.** An actual retaining path leads from the workpiece to the support. Consult the assembly inspector, locate the anchor bolt and decide whether to remove it. Both single- and two-leg trials rejected a chassis bolted directly to the hall slab.
- **Assembly under manipulation.** Release or cancel the precision grab before attaching the crane. The fixture uses a lightened four-wheel subassembly that Otis can drag. Cancelling returned the same physical root to the world, after which both rig arrangements worked. A separately frozen physical root has its own invalid-state message.
- **Load obstructed by a named body.** The load made little upward progress while its sling continued to stretch, and a short Jolt sweep found a surface opposing upward travel. Pay out, then move the obstruction or reposition the load before raising again. The sling and bolts stay connected. The same fault and obstruction name appear in the pendant, strap mode and assembly inspector.
- A **slack leg**, an out-of-reach attachment, a weight over the selected capacity and an out-of-service hoist retain their respective status or refusal messages. Sleeping is a normal physical state. A free deck resting on the floor woke and lifted with either rig.

## Matched measurements

The obstruction fixture places rigid service stops over the two ends of the chassis, with clear space for the hook. Ordinary points on the deck avoid mixing the LE-15 eye rating with the obstruction measurement. Each run requests 1.600 m of upward drum motion. The load rises 0.565 m before it bears against the stops.

| Measurement after four simulated seconds | RD-022A single / double | RD-022B single / double |
| --- | --- | --- |
| Drum take-up | 1.600 / 1.600 m | 0.866 / 0.866 m |
| Greatest excess of endpoint separation over paid sling length | 0.952 / 0.936 m | 0.217 / 0.211 m |
| Crane checkpoint capture | Refused both overstretched rigs | Available for both rigs |
| Repeated raise input at obstruction | Continued winding | Held the stopped drum position |

The load-side brake requires more than 65 mm of sling extension, upward demand, appreciable tension and at least 160 ms with little vertical or angular motion. It then sweeps the actual compound 25 mm upward and requires a contact normal opposing that movement. It caps repeated collision checks at one per 150 ms. Unobstructed motion pays no shape-query cost. Paying out or repositioning clears the stopped condition, and a new raise command rechecks the obstacle. A separate edge case caught the chassis around a narrow support. An upward sweep confirmed the underside contact. Forcing the solver awake or switching off continuous collision detection did not remove the snag.

| Free chassis state | RD-022B rise with one leg | RD-022B rise with two legs |
| --- | ---: | ---: |
| Upright | 1.334 m | 1.619 m |
| Overturned | 1.361 m | 1.485 m |
| Resting on an edge | 1.577 m | 1.587 m |
| Resting on its exposed deck | 1.580 m | 1.565 m |
| Initial 9 mm floor intersection | 1.334 m | 1.481 m |
| Overturned amid loose parts | 1.316 m | 1.484 m |
| After interrupted supported drag | 1.392 m | 1.567 m |

Each height is the change in the same compound root position. Recorded heights vary slightly with the initial contact pose. The comparable RD-022A inverted fixture rose 1.346 m and 1.481 m respectively. Ordinary gravity, contact and sling impulses recovered the shallow floor intersection. The investigation did not justify changing global collision tolerances, assigning upward velocity, removing bolts or forcing a preferred orientation.

Run from the project root using Godot 4.7.2. Set the environment variables only for the optional rendered repeat.

```sh
godot --headless --fixed-fps 60 --script tests/validate_crane_recovery.gd
mkdir -p /tmp/rd022b-crane
RD_CRANE_CASE=overturned RD_CRANE_PHOTOS=/tmp/rd022b-crane \
  godot --fixed-fps 60 --rendering-method gl_compatibility --resolution 960x540 \
  --script tests/validate_crane_recovery.gd
```
