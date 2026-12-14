# RD-030B.1 · Articulation and powered stance

## Operator trial

From a clean checkout on Linux, use Godot 4.8 stable and a separate profile. Repeat the same launch command for Continue. A different data directory selects a different world.

```bash
git fetch origin
git switch feature/rd-030b1-articulation-refinement
XDG_DATA_HOME="$HOME/.local/share/rd030b1-trial" GODOT_BIN="$HOME/.local/bin/godot48" ./packaging/linux/launch
```

1. Dispense a loose LD-3. Hold G on the shin, lift, rotate with middle mouse and lower it. Repeat at the foot and the other handed variant. A 69 kg leg needs most of Otis's nominal lift capacity. Try the same motion with a bar bolted to the sole. Check the opposite end against a shelf. [Handling and clearance](pickup.md)
2. At the Hall OEM kiosk choose **JIG / Service biped · articulated head**, then **Assemble prototype in Hall**. Choose **Pilot Machine · Development** on the head or VC-1. Move the mouse vertically and steer horizontally. Try the original **Service biped · two arms** for comparison. Its stub is fixed. Ctrl+1–0 selects assigned views. [Head mechanics](head.md)
3. Walk with W, then press Esc mid-step. Watch from Otis for ten seconds. Inspect Machine Diagnostics for support duty. Dispense a second powered biped nearby, leave both standing and try a gentle bump. Withdraw or disconnect one pack. Keep clear of a falling body. Reconnect only if the frame is supported.
4. Compare the stride biped, powered digitigrade walker and radial crab. Watch hip sweep, knee fold, toe clearance, body movement and slipping. [Matched measurements and trajectory graph](stride.md)
5. Exit the pilot. Save via the administrative checkpoint and wait for **FACILITY STATE SAVED**. Quit completely, launch with the same profile, Continue and verify that Otis has control and the machine stands without walking. [Cold Continue and independent review](cold.md)

## What holds the machine up

The VC-1 identifies one live stance controller per eligible machine. The handoff copies recent foot contacts and mount order only. The walking controller releases its tread overrides and movement input. The stance controller requests a stationary neutral pose and the same bounded, contact-dependent corrective forces and moments used for walking. There is no transform lock. A moving foot can contribute to the projected support polygon for up to 350 ms after leaving the floor. At least half the feet must currently support the machine. Only current contacts contribute load capacity.

The power pass samples the existing battery bank before applying assistance. Stance requests 8% of leg rating plus 24% times the ratio of machine mass to rated support. Angular and linear movement and joint tracking error raise the request up to full motor rating. Available output limits the response after controller and optical demand. Below 5% of requested actuator output, stance disengages. Sampling can run more than once to price the request. The existing VehicleDrive pass debits each bank once. Support costs charge even when Otis walks away.

A loose leg, non-neutral bench pose, frozen or floor-dragged island, crane attachment, invalid controller, insufficient support, excessive tilt or overload inhibits standing. To service a machine, support it and isolate the pack or use the crane. Restoring power allows standing only while the support geometry still permits it. No self-righting routine runs. A limp machine can stay upright on its mechanical brakes or fall.

## Evidence and limits

- Two independent bipeds maintained active support for 300 of 300 ticks following a lateral impulse on the service frame. Their banks averaged 102.46 W and 276.32 W. Adding 60 kg to the service carrier increased its settled support duty from 19.7% to 24.8%. Overload, rigging, drag, battery depletion, controller failure and battery separation were tested independently.
- Four biped jigs each released at four points in the walk, including single and double contact. All 16 stopped upright. The heavy walker briefly lost assistance during two releases and had active support for as few as 118 of 160 ticks. These are level-floor trials.
- The load, drag-state and rigging-state probes in the balance fixture modify solver mass and handling flags to isolate specific conditions. Separate pickup tests use real precision handling. The head clearance checks measure transformed mesh vertices. Native visual feel, tightly packaged custom builds, uneven ground and long unattended operation still need operator evaluation.

Run `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh` from the repository root. The last seven commands cover pickup, simultaneous balance, head pitch, gait, mid-stride exits and the two-process checkpoint.

## Regression record

On Linux with Godot 4.8 stable `6b1d9928d`, editor import and 166 validation commands passed. Independent jobs ran in parallel with separate data directories. Cold writer and reader pairs shared their directory. The suite reported 14,917 checks, including 699 in the seven new commands. Six existing commands emitted intermittent ObjectDB leak warnings at shutdown. No engine or script errors were reported in the consolidated results.

| Focus | Checks |
| --- | ---: |
| Pickup, movement, swept clearance and load limits | 424 |
| Independent standing and power interruption | 21 |
| Optical housing and view behavior | 82 |
| Matched walking trials | 47 |
| Pilot release phases | 68 |
| Checkpoint writer and cold reader | 14 + 43 |

Independent review found that removing the active controller could leave reduced tread friction and stale joint targets on a disconnected machine. The handoff now checks for a remaining gait even after its owner has been freed. The cold reader exercises this teardown after re-saving.
