# Sole contact investigation · 2026-12-20

## Predeclared comparison protocol

Use the B.7.3 parent at `10ed6c651696d0a39489ce36ef46c8fa4ca696a0` first. Sample every 60 Hz physics tick, including transitions. A violation is a downward depth **over 3 mm** along the measured surface normal. A sustained violation is **at least six consecutive ticks** on the same foot (100 ms). The 3 mm threshold is a visual engineering budget, not a claim about solver tolerances. Keep the worst individual tick even if the burst is short. Use the same limits on both revisions, including bolted stock. Never add a compensating offset to the world or move a rigid body to pass the check.

Measure the outer corners of the active boxes and visible tread vertices separately. Count complete-shoe clearance above 3 mm while reporting support separately from penetration. A lifted toe alone does not indicate hover. Check the local slab or fixture top at the sampled location. Contact point displacement on consecutive support ticks defines planted slip. Settling is the last time pitch/roll speed exceeded 0.03 rad/s in a specified window. Process-frame samples are scene transforms prior to rasterization. Human visual acceptance needs an in-game view.

## Hall N delayed turn and inverted contacts

The first draft [failed the long approach on GitHub](https://github.com/TAM-Hiding/requisition-denied/actions/runs/50703267447). The walker fell before reaching the gun. The same inputs completed locally. Inserting a further 45 physics ticks at rest after the turn reproduced a physical fall locally on both the unchanged parent and the first draft. This is a second failure mode. The CI job did not record its contact normals, so its precise cause is uncertain.

At W tick 129 the right-turn replay reported four upward contacts with the slab at Y=0 (normal Y +0.999987). One tick later all four contacts referenced the **underside** at Y=−0.300 m (normal Y −0.999996). The link origin went from about +83 to −173 mm despite vertical speed of only −0.142 m/s. Within three ticks the sole was 316 mm below the deck. This discontinuity was present in the solver before visual interpolation. Rubber compression cannot repair it.

The hall keeps one finite box and the same walking datum. Its lower face extends to −0.90 m, giving the convex margin more room than the original thin box. The observed normal inversion disappeared in the replay. This changes the underside and perimeter contact geometry. No other deck, terrain, solver setting, foot pose, support force or save datum changes with this correction. An unsplit triangle shell caused falls, smaller box tiles changed approach alignment, and reducing sole margins also produced falls. This is an empirical mitigation specific to the hall slab.

Run the bay fixture with `-- 23 delayed-contact`. In 240 ticks after the longer pause, 1,809 slab contacts yielded zero downward normals. Peak unloaded tread projection was 15.12 mm and loaded projection 1.24 mm, with zero ticks over the 3 mm visual threshold. The diagnostic uses the insert corners and actual compression. The broader study below uses mesh samples. Continuing the delayed trial separately on the 0.80 m prototype reached the panel upright but missed the physical bolt. The standard complete 23-tick job remains mandatory in addition to this contact regression.

The 0.80 m prototype failed the centered crane lift limit of 0.03 rad/s at 0.04471 rad/s. The 0.90 m slab produced 0.02262 rad/s, close to the original 0.02256 rad/s. Several other depths failed. The selected dimension is empirical and contact sensitivity remains a risk. The full terrain matrix below records the 0.80 m pass. The final targeted reruns include the centered lift, both short jobs, standard long job, delayed turn and level impact suite.

## Reproduction and diagnosis

Both the Hall N LW-2 and the loaded bare LD-3 sank visibly into the flat hall slab on the untouched parent. The image alone does not establish the operator's exact machine, power or surface. The flat-floor reproduction is one confirmed cause. The contact investigation remains open on other assemblies.

The hall slab collider and concrete share the same top datum. Expansion joint graphics can sit 4 mm lower. The LW-2 parent had a 5.87 mm idle box intrusion and 5.82 mm visible intrusion. Peak braking values were 15.99 and 15.75 mm. The close agreement excludes a constant boot mesh offset as the main cause. The rig's target, physical boot and mesh transforms are distinct. The motor requests bounded joint angles, and the Jolt links settle under gravity and applied motor torques. The pose target is never used to draw the boot. In the level runs measured pitch remained within its stops. The same error appeared during stationary idle before movement, after exit and without power. The predictive rays only admit or reject a stance or future step. They do not assign the boot's height.

Jolt allows 20 mm penetration slop in this project. In isolated builds reducing slop to 1 mm alone reduced the LW-2 peak visible depth to 2.8 mm, but the opposite-hand fabrication replay lost the grip. Four experimental global settings from 0.2 to 1 mm all failed that replay. The candidate retains the existing world solver settings. No extra force, angle correction, hidden collision or floor snapping was added.

The existing gait applies force on grounded feet, a load-limited balance couple on the frame and an explicit supported jump impulse. With power off, RoboticsService also preconditions the frame against measured static penetrations deeper than 3 mm. Its normal impulse budget is 95% of frame weight integrated over a tick, shared across contacts. Those paths remain in place. The collision box can still enter the solver tolerance.

## Contact response

The replaceable rubber insert compresses against the actual static contact plane. The upper mating face stays fixed to the rigid boot. The selected Jolt contact identifies the box face when available. Deck extents reject corners outside that box. The deepest loaded corner sets axial compression for the strip, capped at 80% of its thickness. This is a bounded presentation model, not a finite element material simulation. It does not bend rigid steel, move the sole marker, alter save coordinates or change the traction calculation. When the contact disappears the insert unloads. The actuator and stance controller see only rigid geometry.

On the level floor the longest visible violation fell from 305 ticks to zero for Hall N, and from 170 to zero for bare LD-3. Maximum remaining visible depth was below 0.02 mm for both. Physical overlap remained 15.99 and 17.45 mm respectively. W contact slip measured 207 and 201 mm/s, with stops settling in 0.62 and 0.55 s. A manifold can still report contact while a departing foot clears the ground. The longest reported clearances above 3 mm were 16 and 10 ticks respectively, also seen in the parent. Neither showed sustained idle hovering.

On clear bolted plates the rigid surface still penetrated by up to 8.61 mm for a longest violation of 105 ticks. Bolt heads extend another 8.4 mm outside the collision envelope and reached 15.77 mm below the slab. Real overlap shoes still collide with each other, blocking forward movement. Do not claim resolution for plated builds, edge cases or moving supports.

## Sampling and controls

[Matrix of measured cases](floor.csv). Each case starts with a fresh world at seed 0. The same Hall N order or B.7.1 loaded fixture supplies both revisions. The seam uses adjacent 12 mm raised decks with a 5 mm gap, the grate has 66 mm bars on 100 mm centers, the step is 45 mm and the ramp is 4.5°. All sit over the original slab. In each trial take 90 idle ticks, enter piloting for 30 ticks, walk 90 ticks for N or 155 for LD-3, stop for 70, turn for 34, brake for 60 and give crouch, rise, jump and exit 90 ticks each. Apply the existing light bump of 0.055 N·s/kg and 0.008 N·m·s/kg for a 120-tick observation, then remove battery charge and observe 120 ticks. The separate gun run drops the tool 830 mm ahead, crouches and aims down. The survey head blocked the attempted E acquisition in both revisions. Candidate visible tread penetration stayed below tolerance in that attempt.

The matrix gives maximum consecutive ticks across phase boundaries. The bolt hardware column tracks exposed fasteners separately. “Tread” means the measured vertices of the outer rubber or a rigid plate when installed. Sampling the lowest 23 mm of the initial assembly scans the material facing the floor. It does not test sidewall penetration during a fall. The fixture's geometric top-plane depth at a step lip can be large even when the foot collides sideways with the riser. It is not a minimum shape separation distance. Fixture contact samples count the first upward support per foot per tick on a non-slab collider. Zero samples indicate that support was not established there. A blocked machine receiving W did not traverse the test terrain.

## Recovery trial

A longitudinal disturbance above about 0.62 m/s after a quiet interval can request one LW-2 step. The initial pair must have two unmodified feet down, enough rating to support the entire load on one leg, a reachable landing and sufficient power. Manual input, working arms, climbing, crouch, jumping, pilot transfer and loss of the supporting leg cancel the request. The gait unloads one knee and requests a bounded hip sweep with the normal joint servo. It does not add chassis torque, modify tread friction or force the foot into contact. Other leg families, sideways impulses and plated builds retain their original stance response. Automatic physical arm bracing remains unsupported because no unclaimed surface has a certified grip and load path.

A rearward 93.55 N·s impulse at the 133.65 kg Hall N frame produced 10 ticks of single support, a 42.5 mm sole-center rise and 135.3 mm displacement. Peak lean decreased from 2.68° to 2.51°. The parent stayed up without a step and settled sooner, in 0.62 s versus 1.68 s. The new step demonstrates articulation and recovery, not a larger proven stability envelope. A 160.38 N·s impulse broke the support condition after five ticks. Both revisions fell to approximately 81°.

## Surface exceptions and sample rate

The seam and grating trials still exceeded the visible tolerance. Hall N recorded 9.53 mm on the raised seam and 15.15 mm on the bars, lasting up to 95 and 99 ticks. The step edge blocked the approach. The deepest corner measurement against its top was 41.91 mm over a longest violation of 34 ticks. No upward contact on that step was recorded. The candidate fell on both the grating and the slope during the power loss sequence. The bare LD-3 crossed onto all four raised surfaces, but still exceeded tolerance on the seam, bars and step edge. The overlap assembly could not reach them. The physical outcomes are sensitive to contact order, in particular near an edge. The matrix measures one deterministic input schedule per assembly and surface on each revision. Repeated runs can vary in timing and attitude.

Using the same level LW-2 trace and 60 Hz physics, the 30, 60 and 120 Hz headless process runs sampled 487, 973 and 1,946 process frames. For all three the stock visible peak was 15.75 mm and the new peak was below 0.02 mm. No displacement between the last sampled physical foot origin and the process-frame scene node was measurable. This rules out process-rate aliasing for the reproduced flat case. It does not establish native presentation timing or GPU interpolation. The standalone parent bare seam test emitted one ObjectDB shutdown warning about eight instances. The candidate flush slope and separate moderate impact tests each logged one eight-instance shutdown warning. No crashes or script errors were reported in the final comparisons.

## Repeat

Import each project once. Set FLOOR to the candidate's absolute path for `tests/fixtures/rd030b74/floor.gd`. Run from the root of each checkout with the same Godot 4.8 binary. Use a separate launch for each matrix entry.

```bash
for kit in bay bare flush overlap
do
  for surface in level seam grate step slope
  do
    XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --script "$FLOOR" -- "$kit-$surface"
  done
done
for trial in bay-drop bay-kick70 bay-kick120
do
  XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --script "$FLOOR" -- "$trial"
done
for rate in 30 60 120
do
  FLOOR_TRACE="/tmp/floor-$rate.jsonl" XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps "$rate" --script "$FLOOR" -- bay-level
done
```

The optional JSONL stream includes individual corners and depths, global solver and mesh poses, pitch and off-axis targets, a reconstructed commanded transform when available, support normals, gait state and assist torque. The CI subset tests the Hall N floor, recovery and fall. For the native fault, select **F11** before the approach, leave the pilot and record the event promptly using **F12**. Keep the floor-level view together with the [motion export](hall.md). Identify the specific plate and mounting direction as well as battery state.
