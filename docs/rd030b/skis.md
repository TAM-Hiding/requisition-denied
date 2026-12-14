# Two legs, two runners and a plate

This Engineering Test Hall trial uses two LS-2 legs, two 650 × 75 × 18 mm flat bars, a 750 × 430 × 18 mm plate, a Stage II traction battery, a VC-1 and a stalk camera. The plate serves as both hip bridge and torso. Leave an open lane at least four metres long.

## Operator trial

1. With each leg sole up, centre a bar lengthwise on the sole. Fire a Grade 8 Uni-Bolt through the bar into the sole about 70 mm from the centre along the runner. Keep clear of the ankle.
2. Hold **G** on the mounting cartridge and use middle mouse to turn the whole leg through 180°. Leave room for the runner to swing. Lower it to the floor and release. Repeat beside it with both runners parallel and the cartridge centres about 380 mm apart.
3. Let the runners settle. Use **J** against the higher flange to lay the plate across both cartridges, long edge across the legs. Bolt through the plate into one corner of each mounting flange. Crouch and run a short LF-01 fillet along the exposed front lip of each flange under the plate.
4. Bolt the battery just left of centre. Put the camera on the right front corner and the VC-1 behind it with the arrow forward. Keep the battery close to the centre so both skis carry weight.
5. Choose **Pilot Machine · Development** on the camera or controller. Hold **W** for four seconds on the open floor. Release, then press **Esc**. Verify both runners follow the feet. Support the chassis before removing temporary hardware.

## Reproduction and evidence

Run from the repository root with Godot 4.8 stable.

```sh
"${GODOT_BIN:-godot48}" --headless --fixed-fps 60 --script tests/fixtures/rd030b/skis.gd
```

The headless fixture stages individual catalog parts at measured mating faces, supplies camera positions and places the LF-01 cart and handpiece within reach. It uses the game's bolt rays, precision grab and mouse rotation, LF-01 nozzle casts and trigger, pilot action, W input and physics ticks. It skips manual requisition, walking Otis around the job and mouse capture. No delivery jig holds the machine.

A 40-check run on the 130.08 kg build deposited two 15.5 mm fillets and drove 2.46 m forward in four simulated seconds with 0.11 m lateral drift. At least one support was reported on all 240 ticks. The battery supplied 0.542 Wh. Both runners retained their foot-relative poses within 2 mm. The fixture validated an in-memory world snapshot after releasing control, then removed one runner and checked membership and mass. Cold Continue is covered separately in [the checkpoint trial](checkpoint.md). This run measures one deck, load distribution and floor. Wider attachments, other balances and manual assembly still need operator playtesting.

## Independent technical review

The construction reviewer checked the integrated fastening, handling, piloting and save paths independently of their implementers. Three final runs passed 40 checks each, one at fixed frame rate and two at ordinary headless timing. Forward travel ranged from 2.464 to 2.466 m and cross-track drift from 0.068 to 0.112 m. These are repeated measurements of the same build.

- **Stability.** Auto-seating previously considered unbolted actuator parts free to move in isolation. The revised seating guard excludes hinged links and cartridges. The fixture mates the deck to the higher flange because the two runners settle at slightly different angles. Forcing the plate level caused a reproducible seating rejection.
- **Ownership.** The graph counts each rigid island once while the moving foot retains its ski and mass. The trial checked whole-chain lift load, exclusive remote ownership, battery draw, return to Idle and the split after removing a runner. The optics exit path clears held controls and grip.
- **Persistence.** The review checked generated identities and pose validation against the hinge recipes. The save validator also rejects competing roots and rigid loops across bearings. The ski trial checks capture and validation after motion. The separate cold trial uses a fabricated arm machine. Cold restoration of this exact ski build remains untested.
