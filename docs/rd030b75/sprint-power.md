# BP-II S Sprint supply

Choose **Vehicle Parts → BP-II S · Sprint battery**, the fourteenth row. The new recipe `battery_sprint` occupies index 13. The first thirteen recipes keep their original indices. The Sprint uses a teal case with silver cooling fins, three diagonal yellow markings on each end and separate 7 kW and 720 Wh labels.

| Pack | Body X × Y × Z, mm | Mass | Energy | Continuous | Ideal full-load duration |
|---|---|---:|---:|---:|---:|
| BP-II | 391.5 × 256.5 × 337.5 | 24 kg | 720 Wh | 1,200 W | 36 min |
| BP-II S | 391.5 × 256.5 × 337.5 | 24 kg | 720 Wh | 7,000 W | 6 min 10 s |

The table uses the catalog envelope and electrical ratings. The Sprint inherits the BP-II mounting plate, shell collision, mass distribution and BS-II tray key. Its casing details stay inside the listed envelope. It supplies any connected load through the normal bank, including high-demand Wayfarer legs, without checking the machine name. The current model has no peak timer or thermal derating. A 1,200 W total load would last 36 minutes with either pack. Full-rated Sprint draw costs about 1.944 Wh per second. The higher output changes the available motor budget. It contributes no extra energy.

Direct bolt mounting and the legacy latch are both supported. Saved charge remains on the battery. The latch validator accepts the additional recipe only in a BS-II tray. Old recipes and capacities are unchanged.

## Development checks

Run `tests/fixtures/rd030b75/sprint_power.gd` with the project’s Godot 4.8 executable in headless mode, 60 Hz, isolated user data. The fixture passed 34 checks on the development checkout.

1. Insert the Sprint pack into an inclined BS-II tray and verify its physical seat and 7,000 W supply. The saved latch pose validated on BS-II and failed with a BS-III definition. Sixty 1/60 s bank draws at 7,000 W left 718.05556 Wh. Withdrawal disconnected the source without a charge reset.
2. Assemble an RF-II, two LW-2H legs, two AW-2 arms, BP-II S, VC-1 and survey head with ordinary fasteners through the scripted Sprint plan. Account for prior use with 180 one-second bank debits at 7 kW. Place a loose legacy BP-II and LW-2 as controls. Serialize and validate the world. A deliberately corrupted copy at 721 Wh produced the expected charge validation message.
3. Destroy the first world and restore the JSON checkpoint in a fresh Facility through the Continue path. All ten modules retained their serials and recipes. The powered frame had exactly one source at 369.54722 Wh. The loose pack remained full at 720 Wh and rated at 1,200 W. After re-entering Pilot, settling for 90 ticks and holding forward for 60 ticks, the machine advanced 2.474 m upright and the Sprint held 365.37360 Wh. This is an operational check. See the separate drive trial for speed comparisons.

The bank debits simulate prior use. No full runtime discharge or human-operated load was measured.

The first Hall O replay ordered the spare BP-II onto the delivery pad, 0.55 m in front of the walker. It pushed the pack about 0.91 m and pitched to an up component of 0.844, failing the upright check. The clear-lane replay creates both loose controls beside the aisle before saving, away from the feet. The same upright threshold applies. Clear the pad before sprinting. Running into a loose battery can still trip the frame.
