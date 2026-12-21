# Hall N • Look behind the dot

The yellow center dot is painted on the **loose 320 mm angle**, not on the upper backing sheet. The apparent square section below it is 220 × 85 × 130 mm solid stock already fastened to the sheet. The order places the back face of the angle 40 mm in front of the panel. The maximum permissible air gap is 25 mm. A 152.4 mm round can span the distance but the contact check correctly refuses to pull loose work across that much air.

## Measured diagnosis

The [parent trace](pedestal-parent.log) stages Otis beside the work for diagnosis and uses unmodified game code from `08e93c342f98c149b1d4bff04134f3f930108908` at 60 Hz with a separate test script. The angle and support were tested independently on fresh orders. Each operator rejected the untouched angle and installed and recovered the support round. Stock Otis then used J and could fasten the angle. We could not reproduce an Otis-only ability to fasten the *unmated* angle.

| Parent operator | Front to backing at dot | Air behind 12 mm web | Muzzle miss relative to reticle | Support depth |
|---|---:|---:|---:|---:|
| Otis | 51.992 mm | 39.992 mm | stock eye ray | 130.000 mm |
| Right gun | 51.992 mm | 39.992 mm | 0.012 mm | 130.000 mm |
| Left gun | 52.022 mm | 40.022 mm | 0.025 mm | 130.000 mm |

The physical muzzle and camera identified the same parts. The selected face and its material stay authoritative. The reticle query uses the installed optic and layer 1+2 obstruction checks. The material query excludes the tool, excludes aggregated solver roots in favor of their member proxies on layer 8 and resolves the real member identities. It measures thickness along the **face normal**. The active jaw targets the sight ray using the barrel's transverse offset from the wrist. Installation still runs from the actual muzzle. The camera cannot drill through a blocked barrel. Removal requires sight of the real fastener head.

Both operators now see the measured gap and limit when the reverse ray actually resolves the exit of the first material. A missing secondary hit or obstructed reverse ray cannot synthesize a gap. A barrel that hits another face or a different member near the intended point reports a blocked or misaligned shot. The support, 10 mm sight tolerance, normal drilling rule, approach limits, maximum length and contact tolerance are unchanged. No target lookup or per-jig tolerance is used by gameplay.

## Native route

1. Order Hall N and enter Pilot. Keep **Locked**. Select precision walking with **Shift+Y**. Select the hand nearest the gun with **Tab** and approach to about one metre from the panel.
2. With the jaw empty, hold **middle mouse** while looking at the gun to avoid turning the feet. Release, press **E**, sight the dot with **RMB** and check the gap notice. A trigger pull here must leave all 20 rounds. Aim at the block just below the angle to test its separate contact. If you install there, use R to remove that round, then return to install mode.
3. Stow with **1**. Select the free hand with **Tab**, choose body-relative walking with **Y**, then approach to about 0.70 m. Hold middle mouse to look at the green patch, hold **Shift+G** to take the angle and release middle mouse before lifting. Lift clear, switch to the empty hand to look at the upper panel, switch back and press **J**. Check that the measured face gap closes.
4. Switch to the tool hand, draw with **2** and use **RMB** on the yellow center. In shoulder view use **Shift+C** and orbit high enough to see past the arm before sighting. Fire when ready. Release the work, reverse, sight the bolt, select removal with **R** and recover it.

## Replay boundaries

The [headless diagnostic](../../tests/fixtures/rd030b75/pedestal.gd) starts stock Otis at his authored Systems Chamber spawn (0, 0.001, 4) and overrides only the locomotion pointer-capture gate. It equips the original gun using the equipment function, sends a mouse turn to face the Hall, walks through the door with W, turns another 90° by mouse, strafes and stops. One run ended at (−0.129, 0.001, 16.340), a net displacement of 12.34 m. The stock shot uses normal grip and placement functions and routes tool input through the UI. It tests three negative transaction rays in isolation afterwards. The pilot menu harness stages Otis beside the VC. The right-gun walker comes from the actual order, the reversed example from the existing scripted loose-part assembly. Neither edits live workpiece transforms. Scripted aiming corrects with live angular error. This compares the actual material transactions and separate operator paths. It does not demonstrate identical continuous inputs from a common starting line, native gameplay or a manual build.

Run from an imported project with the Godot 4.8 binary set as GODOT_BIN. The default gun is on the right. Use OPPOSITE=1 for the left. The first argument is the legacy route correction and stays zero here.

```bash
fixture=tests/fixtures/rd030b75/pedestal.gd
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 -s "$fixture" -- 0 stock
for hand in 0 1
do
  for mode in first follow ind
  do
    for view in onboard chase
    do
      for task in dry mate
      do
        XDG_DATA_HOME="$(mktemp -d)" OPPOSITE=$hand "$GODOT_BIN" --headless --fixed-fps 60 -s "$fixture" -- 0 "$mode" "$view" "$task"
      done
    done
  done
done
```

The unmated trials check reticle center, mark and physical bore identity, gap refusal, support installation and same-round recovery. The mated route retains the original Hall N endpoint, blocked fire, reversal and removal assertions. The pre-existing Hall M fixture covers the wheeled carrier, offset sight, blocked muzzle and operator, and three plate pairs. A low shoulder camera can catch the shoulder itself. Aiming off to the gun in Locked without holding middle mouse can turn the chassis far enough to miss the second grip.

## Development replay results

[The comparison table](pedestal.csv) pairs the dry/support and mated trials for each hand, steering selection and view during B.7.5 integration. All 12 dry/support and 12 mated runs passed. The largest transverse reticle-to-bore miss on the dry or support shot was 0.025 mm rounded up. This metric measures the intended hit relative to the barrel line. It is distinct from camera error relative to the painted dot. Mated gaps were 13.46 mm onboard and 13.18 mm in shoulder view with the right gun, and 9.90 and 10.07 mm with the left. Each real mated installation joined the angle to the backing plate and returned Standard #134. Middle mouse, gripping and sighting suspend body steering where required, which explains the similar results across modes. A high right-side view initially failed all three mated left-gun runs because the loaded right arm obscured the reticle. Orbiting over the other side resolved them without changing collision filters.

The walking stock replay passed 27 checks. A 39.99 mm gap prevented the dry shot, and J brought the measured gap to 0.51 mm. Three isolated transaction controls for air, one material and a too-thick part retained every serialized round. Hall M's 96-check aim regression also passed with a maximum 2.259 mm robot shot offset in that run. These were headless tests during integration. Final SHA verification and native feel are tracked separately.
