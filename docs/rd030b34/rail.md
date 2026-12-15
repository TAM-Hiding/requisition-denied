# RD-030B.4 open guards

The long mezzanine run, short return and both sloped stair guards all used the same builder. Each had accurate post and bar shapes **plus** a continuous 70 mm deep box across the openings. Removing that box leaves the existing 65 mm square posts and 80 × 60 mm bars in place. Each run keeps its fixed body, local coordinate frame and save identifier.

The same fixture on Godot 4.8 at 60 Hz produced 38 failures in 121 checks on `9f0de30` and zero on the revised guards. Across 18 bays the 75 mm OP/01 sphere cleared all 36 opening sweeps, up from zero. All 54 bar sweeps still hit steel. All 22 post positions had collision, including shared corners. The west bay was sampled clear of its real service pipework. Otis still hit the guard in the same bay used for both physical flights.

OP/01 flew out of the mezzanine using the ordinary precision flight command. Aurora flew in through the 470 mm clear upper opening. After 95 ticks of the same command her center was 514 mm beyond the rail plane, compared with 230 mm short on the parent. The test commands velocity with autonomous steering paused, retaining the production thrust budget, gravity, hover controller and 390 mm collision hull. Ordinary autonomous steering uses a wider 720 mm clearance check and may choose another route.

![Aurora crossing between the actual middle and upper rails](aurora.webp)

Run with `"$GODOT_BIN" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/rail.gd`. For an in-engine capture omit `--headless` and set `RD_CAPTURE=1`. To verify manually, fly OP/01 slowly through a central deck bay, return through the lower opening and approach a post and midrail head-on. Both members should stop the probe.
