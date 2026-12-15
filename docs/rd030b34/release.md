# RD-030B.3 field removal

Each trial dispenses a fresh powered service biped in the Hall, allows 60 physics ticks of settling and removes a single installed fastener through the ordinary fastening graph. The fixtures cover the VC-1, battery, stub camera, left service arm and left service leg.

On `9f0de30`, replacing a Jolt hinge on every island rebuild accumulated duplicate collision exceptions. The first moving link of each removed limb still ignored the torso. Nine of 61 checks failed. The hinge now releases its own prior exclusion before its endpoints change. The new pair receives one exclusion, leaving other hinges intact.

The specific deep VC-1 trap did **not** reproduce on the standard kit. Baseline controller contact measured 1.14 mm of settling into the crown after one second and the ordinary 25 mm outward withdrawal query cleared it. Both world collision filters and the solver pose were already restored. No forced ejection, body relocation, or balance assistance was added. The regression checks for less than 4 mm of resting overlap and a clear withdrawal for both top-mounted articles. It verifies actual solver contact against the torso for all five parts and checks that removing either power or control disables authority. A lateral impulse after controller removal tips the unpowered machine and the loose controller falls separately. A static unpowered biped can remain upright until disturbed.

Run from the project root with Godot 4.8.

```sh
"$GODOT_BIN" --headless --fixed-fps 60 --script tests/fixtures/rd030b34/release.gd
```

The corrected fixture passed 61 checks. Existing link and Hall kit fixtures passed 86 and 77 checks. During native testing, unbolt the controller while the service biped is idle, lift directly away from the crown and repeat during a fall. If trapping persists, retain the pre-removal checkpoint and record any nearby obstructions or active grips.
