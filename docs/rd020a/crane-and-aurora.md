# Crane power festoon and Aurora presentation

[Watch the trolley extend its festoon](crane-festoon.mp4) · [Watch Aurora inspect the Hall and return](aurora-motion.mp4)

The clips use the running Hall, Jolt physics and the Godot stereo mix. A tracking camera follows the trolley and probe. Both exports apply the same 12 dB gain to make the quiet details easier to hear. The game uses its ordinary category settings.

## Crane

The fixed inlet sits beside the west end truck. Follow the slotted track along the face of the bridge to the tow bracket on the trolley. Seven roller-and-strap assemblies support six runs of flat cable. The intermediate carriers divide the available track evenly. Each run has 3.07 m of cable, modeled as a hanging catenary sampled at equal arc lengths. Its center hangs 1.53 m below the clamps when gathered, 1.25 m at half travel and 0.52 m at full reach. Acceleration and braking displace the interior of each curve by up to 0.13 m while its clamps stay seated.

The rail, clamps, rollers, straps, cable and connection hardware are visual geometry. Five instanced batches cover the repetitive parts, including all 144 cable segments. Updates stop when the trolley and sway settle. The crane's original hook, mass, travel, load limit, rigging and maintenance systems drive the demonstration.

Use the crane remote to travel across the Hall. The bridge drive, trolley drive and hoist motor each emit from their own equipment marker. The hook emits chain sounds as the hoist pays out or takes up cable. Starts and stops follow actual shaft motion. A brake cue engages after a run above 32% of rated speed, so jogs remain comparatively quiet.

## Aurora

The hover loop follows the flying hull and falls silent beyond 8 m. Travel speed and the difference between commanded and actual velocity change its level. A stabilization adjustment can follow a noticeable course change or contact, with at least 2.6 seconds between sounds. The optical gimbal emits a small mechanical sound when its existing post-contact shake begins.

The probe continues to observe environmental events and select authored lines under its existing cooldown, distance and priority rules. Each selected line goes to `AuroraPresentation.present(source, context, line)`. The current subtitle appears immediately. An optional future consumer can subscribe to the deferred `speech_requested(source, context, line)` signal and enqueue its own jobs on the Dialogue bus. The consumer must keep generation off the main thread. A world that unloads before dispatch drops the request. A silent observation emits neither event.

## Verification

The festoon regression samples the rendered cable length, station joins and endpoint attachment at the two travel limits and at center. It sweeps the individual cable segments through bridge travel against the Hall shell, steelwork, lighting and mezzanine. It drives and brakes the axes, exercises the hoist, observes actual positional mixer events, checks the correction and optical cues and checks subtitle and optional speech ordering. Sampled lengths were 3.064, 3.069 and 3.072 m. The shortest rendered polyline differs from the longest by 8 mm.

Run `godot --headless --fixed-fps 60 --script tests/validate_festoon_presentation.gd` from the project root. The existing bridge crane, industrial lift, strap constraint and Aurora regression suites also cover the production gameplay paths.
