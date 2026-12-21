# LW-2H Wayfarer Sprint transmissions

The Shop leg already owns LW-3. Its identity, ratings and larger footprint remain unchanged. Two new OEM articles follow the existing Wayfarer entries. Select **LW-2H-L** (`oem_leg_lw2h_left`) and **LW-2H-R** (`oem_leg_lw2h_right`) under Legs. Look for the yellow outboard reduction rings, twin coolant rails, slotted heat sinks and high-visibility ankle cuffs. The trim is attached to the actual three rotating links. It adds no independent support geometry.

The Sprint unit reuses the 160 mm square mounting face and 16 mm land, 410 mm links, 154 × 260 mm pad and bearing stops of the standard LW-2. Keep the outboard gear covers facing away from each other. A pair requires up to 6 kW for the two cartridges alone, plus the frame, optics, arms and accessories. Reserve enough output for simultaneous operation. The existing network computes the available supply fraction.

| Per side | LW-2 | LW-2H | Existing LW-3 Shop |
| --- | ---: | ---: | ---: |
| Mass, kg | 22 | 24 | 32 |
| Rated support, kg | 165 | 180 | 245 |
| Rated power, W | 360 | 3000 | 540 |
| Torque ceiling, Nm | 510 | 720 | 810 |
| Motor speed ceiling, rad/s | 3.4 | 24 | 2.5 |

High range uses a 24 per second angular response on both the hinge and spatial bearings. The hip, knee and ankle share 41%, 39% and 20% of cartridge power. Swing torque reserves are 36, 32 and 20 Nm. A planted foot reserves up to 600 Nm in exchange for speed. Energy and torque are finite. At the knee, the full 1170 W share allows 48.75 Nm at 24 rad/s. The 720 Nm stall rating and 24 rad/s ceiling cannot be reached simultaneously.

Use **Shift+Y** before close fitting. Precision walk lowers response to 6 per second, ceiling to 3.4 rad/s and the per-leg command budget to 360 W and 510 Nm. Swing and planted torque reserves revert to 52 and 350 Nm. This change retains the installed mass, support rating, collision geometry and network supply calculation. Early high-range fitting trials overshot the target or tipped during the approach.

## Bench evidence

Godot 4.8 stable with Jolt at 60 Hz. These are headless tests using bolted-frame geometry on a fixture with the cartridge flange fixed in space. The physical links move under gravity. Motor commands are read from Jolt and actual knee travel rates use relative angular velocities. Reported power is the maximum summed motor command over the stroke. The electrical network is outside this isolated test.

| LW-2H knee trial | Peak command, rad/s | Measured peak, rad/s | Peak cartridge command, W | Maximum knee torque limit, Nm |
| --- | ---: | ---: | ---: | ---: |
| High, full supply | 24.00 | 8.18 | 3000 | 720 |
| Precision, full supply | 2.70 | 2.74 | 157 | 510 |
| High, 25% supply | 6.00 | 6.02 | 319 | 180 |

Both hands gave the same rounded results. A 72° knee reversal reached 34.1% of the high speed limit, short of an exploratory 35% estimate. The short sweep ends before the knee reaches the no-load ceiling. The regression compares measured response across the three conditions, validates each speed command, checks the watt and impulse limits and verifies that disconnecting power leaves the passive brake.

The earlier leg bench now checks both new articles as well. The measured full lateral sole sweep remained 600.43 mm on both LW-2 and LW-2H. The ±11° roll and ±14° yaw reversal raised peak physical hip rate from 2.18 to 5.50 rad/s. Peak commanded power rose from 224 to 1847 W. The longest settling window dropped from 0.48 to 0.20 s. These bench figures do not establish speed, grip or balance on a moving chassis.

```bash
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 -s tests/fixtures/rd030b73/legs.gd
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 -s tests/fixtures/rd030b75/sprint_legs.gd
```
