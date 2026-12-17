# Walking and the footplate investigation

## What to try

Start with J in the Engineering Test Hall. Check clearance between the soles from underneath and the side. Two 500 mm plates centered on LD-3 feet spaced 360 mm apart intersect by 140 mm. The 430 mm dimension also exceeds this spacing if rotated. For a 500 mm pair, shifting each center **105 mm outward** leaves a 70 mm gap. The standard 280 mm pair leaves 80 mm centered. Keep both plates flat against the soles. On a custom rig allow clearance through a full stride and turn.

When the two physical feet touch, the pilot reports **Feet touching** and stops requesting a step. Correct the fabrication before continuing. This check reads actual collision manifolds, so staggered plates that clear one another can still move. A build already in trouble can still fall. There is no self-righting force.

Walk, brake, change direction, turn and release control. Leave the machine powered for 15 seconds. Repeat supported with the pack disconnected. Compare the first motion after landing and look at knee movement in M joint mode. The exact operator save was unavailable. **If a powered build with clear plates keeps rocking**, preserve the save and note which surface, pack, stance, viewing mode and last movement produced it. The powered, clear-foot cases here all settled on the parent too.

## Results from Godot 4.8 headless

The [216 window records](shoes.csv) use the same seed and 60 Hz physics. Values below are angular RMS in rad/s except the indicated walking distance. Powered columns are 5–10 s after the forward command ends. Empty-pack columns are 10–15 s after disconnecting and nudging the body. Jitter near zero varies with contact ordering.

| Pair | Powered B.7 → B.7.1 | Empty pack B.7 → B.7.1 | B.7.1 travel in 3 s |
|---|---:|---:|---:|
| Bare | .000023 → .000049 | .092561 → .000625 | 1.690 m |
| Loose | .000054 → .000007 | .092111 → .000350 | 1.579 m |
| J flush | .000032 → .000036 | .088937 → .000001 | 1.746 m |
| 500 mm offset | .000043 → .000136 | .062518 → <.000001 | 1.773 m |
| Double thickness | .000104 → .000035 | .087485 → <.000001 | 1.044 m |
| Asymmetric | .000049 → .000031 | .091020 → .000001 | 1.748 m |
| Equal mass on pack | .000032 → .000024 | .092918 → .000764 | 1.684 m |
| Remove and rebolt | .000023 → .000018 | .089933 → <.000001 | 1.744 m |
| 500 mm centered, interlocked | .040356 → .000017 | Fallen on B.7 | Refused |

- **Powered interference.** The deliberately incompatible centered shoes passed an idle bump on B.7. During walking they struck one another. B.7 tipped over after braking, with peak pitch/roll 77.02° / 7.77° at 5–10 s. The corrected configuration with the same material offset outward stayed upright. On B.7.1 the interlocked case refused forward movement, with peak pitch/roll .087° / .043° after the request. This is a geometry refusal. It does not demonstrate improved walking on interlocked stock. Existing B.6 static testing covers a similar plate overlap without the step.
- **Brake oscillation.** On the flush J rig, B.7 empty-pack RMS grew from .05034 in the first 5 s to .08894 in the last 5 s. The braked servo was continually driving back to the angle captured at power loss. In separate B.7 trials from quiet idle with the same lateral nudge, removing the static floor preconditioner left late RMS unchanged at .0870004. Changing the braked hinge velocity target to zero yielded .0000006. The final change applies only to leg brakes. The rated torque ceiling and hinge constraints remain, while the brake resists relative motion without actively chasing a stored angle. The grasper brake keeps its previous behavior.
- **Mass distribution.** The engine's automatic center followed collision volume. A 17.01 kg plate under an 11.04 kg LD-3 pad shifted the predicted combined center by 20.3 mm less than the material masses imply. A 30.38 kg offset plate gave a 50.5 mm vector error. The solver now receives the mass centroid used in the parallel-axis correction. Error in both cases was under .001 mm. The 3.5 kg·m² reflected inertia per axis remains, plus diagonal attachment moments from oriented bounds. Off-diagonal products and detailed internal gearing remain approximations.
- **Contact.** Each rigid sole retained one active pad plus one active shape per plate. Probes and disabled followers did not double the contacts. Clear pairs showed zero self-contact samples during advance. The loose pair moved 41 and 519 mm from the starting positions in the candidate, and stayed separate from the body mass. The idle shoe keeps its stock material, with lower metered tread friction while stepping. Normal and support-hull filtering still exclude own contacts and require real external support. No general damping increase was used.

## Motion

Both bodies use MotionIntent.approach for per-axis acceleration and advance_step for distance phase. Otis supplies measured travel and character velocity. The machine advances an actuator phase using projected travel relative to the support, with a motor cadence for startup and turning. It shortens the LD-3 extension during loaded stance to limit vertical acceleration. The controller still applies bounded traction and stance torque through its rigid-body backend. Crouch target speed now ramps at both ends of travel. There is no machine crawl.

| Existing stride fixture | Fore-aft mm | Clearance mm | Body heave mm | Speed m/s | Stance marker slip m/s |
|---|---:|---:|---:|---:|---:|
| LS-2 | 504 → 494 | 104 → 114 | 63 → 66 | .778 → .741 | .320 → .299 |
| LD-3 | 417 → 407 | 194 → 155 | 106 → 73 | .657 → .650 | .296 → .233 |
| LD-3 + 320 kg | 473 → 462 | 210 → 156 | 135 → 79 | .491 → .550 | .236 → .228 |

The trade is lower digitigrade clearance and a little more LS-2 heave. The two-layer plate walking distance also fell from 1.491 to 1.044 m. In the separate player-mode test, 1.5 s forward / reverse / right inputs moved Otis 5.59 / 5.59 / 5.59 m, LS-2 .68 / .82 / .69 m and LD-3 .74 / .82 / .74 m from rest. First .10 m forward took .10 / .47 / .43 s. A held Alt lowered LS-2 by 59 mm and LD-3 by 209 mm.

Space gathers the feet for .25 s with 85% of the available leg wattage reserved from stance assistance. Ground loss cancels preparation. The takeoff approximation converts that energy to a mass-distributed impulse with a spare-support cap, accounting for vertical recoil mass on moving supports. It omits detailed spring losses, deck rotation and electrical transients. Each test produced one takeoff even after another Space request in air. LS-2 rose 48 mm and LD-3 69 mm. These remain short hops. Headless checks cannot judge animation feel.

## Reproduction and data

Use the Godot 4.8 executable configured by the launcher. Run each variant in its own process after import. The script uses the shared B.7 J builder and the same Hall, physical joints and stock. For parent comparison, use a separate imported worktree at `2e877cf81a59e105318fd989a51ce70e08eec89c` with MEASURE_PARENT=1, keeping the absolute candidate fixture path. That option permits recording known parent mass, interference and empty-pack failures. Leave it unset for normal validation.

```bash
script="$PWD/tests/fixtures/rd030b71/shoes.gd"
for case in bare loose flush wide double asym ballast rebolt overlap; do
  TRIAL=0 XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --path . -s "$script" -- "$case"
done
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 -s tests/fixtures/rd030b71/motion.gd
```

The ordinary suite runs rebolt and overlap together and tests the player-mode controls separately. The same checks passed at TRIAL/render FPS 103/30, 0/60 and 193/120 with 60 Hz physics. The controlled matrix uses [J geometry and disturbances](../rd030b7/traces.md), 360 mm hip spacing, 720 mm shoulder spacing, the BP-III 40 mm right of center and 14 limb hinges. All joints counted in the CSV are physical bolt connections, with no welds. Double uses two 18 mm layers on each foot. Asymmetric moves the left plate 67 mm outward and 82 mm along the foot. Ballast bolts the same two plates onto the back of the pack. Rebolt releases the left shoe after 120 ticks, waits 12 ticks and installs from above, then waits 60 ticks.

After idle and 30 ticks of L shoulder motion in engineering mode, the test applies the J nudge series. It observes three 5 s windows, advances for 180 ticks, observes three more windows, then exits pilot, drains the pack and applies .07 N·s/kg along X. The final three windows observe passive motion. Pitch and roll are absolute peaks at the VC. Mean squared angular speed is an oscillation proxy, not energy in joules. Contact samples and target/actual angles refer to the left leg. The rate-limit column counts ticks with powered tracking error at the 3 rad/s command limit or beyond, not measured motor torque saturation. Torque columns are peak requested and limited chassis assistance, not measured hinge loads. Position columns are metres relative to the frame's initial world origin, except window displacement, local foot COM and absolute plate travel from spawn. Clearance is computed from the lower face corners. The parent and candidate recordings use isolated cases. Separate multi-case runs may vary slightly with contact order.
