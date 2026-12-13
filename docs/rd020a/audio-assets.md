# Original Facility sound assets

All WAV banks in this manifest were synthesized for Requisition Denied during RD-020A. The source and creator for every row is the project’s [offline sound generator](../../tools/audio/build_facility_sounds.py). No field recordings, sample packs, voices, music or third-party audio were used. The project can distribute the resulting audio with the game. There are no external licence terms, notices or attribution requirements for these sounds. This manifest grants no separate public licence.

The filenames below are both the original and distributed names. The generator builds seeded variations from noise, filters, envelopes and resonances, then writes takes consecutively into each mono 22,050 Hz, 16-bit PCM WAV. These synthesis and packing steps are the complete asset modification history. The shipping game reads the WAVs directly through Godot’s PCM importer. The [cue catalog](../../data/audio/catalog.json) records the frame boundaries, attenuation radius, cooldown, gain, loop mode and simultaneous-voice limits.

| Original filename | Mix channel | Synthesis family | Takes | Playback |
| --- | --- | --- | ---: | --- |
| [power_bed.wav](../../data/audio/power_bed.wav) | Ambience | rotor and filtered air | 1 | Continuous |
| [settle.wav](../../data/audio/settle.wav) | Ambience | plate | 3 | One shot |
| [vent_bed.wav](../../data/audio/vent_bed.wav) | Ambience | rotor and filtered air | 1 | Continuous |
| [belt.wav](../../data/audio/belt.wav) | Equipment | cycle | 3 | One shot |
| [bolt_out.wav](../../data/audio/bolt_out.wav) | Equipment | rattle | 3 | One shot |
| [dock_in.wav](../../data/audio/dock_in.wav) | Equipment | latch | 3 | One shot |
| [dock_out.wav](../../data/audio/dock_out.wav) | Equipment | cycle | 3 | One shot |
| [hammer_concrete.wav](../../data/audio/hammer_concrete.wav) | Equipment | thud | 3 | One shot |
| [hammer_sheet.wav](../../data/audio/hammer_sheet.wav) | Equipment | sheet | 3 | One shot |
| [hammer_soft.wav](../../data/audio/hammer_soft.wav) | Equipment | shell | 3 | One shot |
| [hammer_steel.wav](../../data/audio/hammer_steel.wav) | Equipment | plate | 3 | One shot |
| [hinge.wav](../../data/audio/hinge.wav) | Equipment | brush | 3 | One shot |
| [impact_concrete.wav](../../data/audio/impact_concrete.wav) | Equipment | thud | 3 | One shot |
| [impact_container.wav](../../data/audio/impact_container.wav) | Equipment | shell | 3 | One shot |
| [impact_fabric.wav](../../data/audio/impact_fabric.wav) | Equipment | cloth | 3 | One shot |
| [impact_plastic.wav](../../data/audio/impact_plastic.wav) | Equipment | shell | 3 | One shot |
| [impact_steel.wav](../../data/audio/impact_steel.wav) | Equipment | plate | 3 | One shot |
| [impact_stock.wav](../../data/audio/impact_stock.wav) | Equipment | plate | 3 | One shot |
| [latch.wav](../../data/audio/latch.wav) | Equipment | cycle | 3 | One shot |
| [pickup.wav](../../data/audio/pickup.wav) | Equipment | brush | 3 | One shot |
| [place.wav](../../data/audio/place.wav) | Equipment | thud | 3 | One shot |
| [pouch.wav](../../data/audio/pouch.wav) | Equipment | cloth | 3 | One shot |
| [rummage.wav](../../data/audio/rummage.wav) | Equipment | rattle | 3 | One shot |
| [tool_draw.wav](../../data/audio/tool_draw.wav) | Equipment | brush | 3 | One shot |
| [tool_stow.wav](../../data/audio/tool_stow.wav) | Equipment | latch | 3 | One shot |
| [uni_anchor.wav](../../data/audio/uni_anchor.wav) | Equipment | cycle | 3 | One shot |
| [uni_cycle.wav](../../data/audio/uni_cycle.wav) | Equipment | cycle | 3 | One shot |
| [uni_empty.wav](../../data/audio/uni_empty.wav) | Equipment | latch | 3 | One shot |
| [uni_install.wav](../../data/audio/uni_install.wav) | Equipment | cycle | 3 | One shot |
| [uni_reload.wav](../../data/audio/uni_reload.wav) | Equipment | rattle | 3 | One shot |
| [uni_remove.wav](../../data/audio/uni_remove.wav) | Equipment | cycle | 3 | One shot |
| [wrench_creak.wav](../../data/audio/wrench_creak.wav) | Equipment | brush | 3 | One shot |
| [wrench_engage.wav](../../data/audio/wrench_engage.wav) | Equipment | latch | 3 | One shot |
| [wrench_release.wav](../../data/audio/wrench_release.wav) | Equipment | cycle | 3 | One shot |
| [wrench_snap.wav](../../data/audio/wrench_snap.wav) | Equipment | sheet | 3 | One shot |
| [wrench_tick.wav](../../data/audio/wrench_tick.wav) | Equipment | latch | 3 | One shot |
| [denied.wav](../../data/audio/denied.wav) | Interface | shell | 3 | One shot |
| [interface.wav](../../data/audio/interface.wav) | Interface | latch | 3 | One shot |
| [aurora_correct.wav](../../data/audio/aurora_correct.wav) | Machinery | brush | 3 | One shot |
| [aurora_hover.wav](../../data/audio/aurora_hover.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [brake.wav](../../data/audio/brake.wav) | Machinery | thud | 3 | One shot |
| [bridge_motor.wav](../../data/audio/bridge_motor.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [chain.wav](../../data/audio/chain.wav) | Machinery | rattle | 3 | One shot |
| [coolant.wav](../../data/audio/coolant.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [extractor.wav](../../data/audio/extractor.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [generator.wav](../../data/audio/generator.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [generator_start.wav](../../data/audio/generator_start.wav) | Machinery | cycle | 3 | One shot |
| [hoist_motor.wav](../../data/audio/hoist_motor.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [motor_start.wav](../../data/audio/motor_start.wav) | Machinery | brush | 3 | One shot |
| [motor_stop.wav](../../data/audio/motor_stop.wav) | Machinery | brush | 3 | One shot |
| [optic.wav](../../data/audio/optic.wav) | Machinery | brush | 3 | One shot |
| [switch.wav](../../data/audio/switch.wav) | Machinery | latch | 3 | One shot |
| [trolley_motor.wav](../../data/audio/trolley_motor.wav) | Machinery | rotor and filtered air | 1 | Continuous |
| [climb.wav](../../data/audio/climb.wav) | Movement | latch | 3 | One shot |
| [jump.wav](../../data/audio/jump.wav) | Movement | thud | 3 | One shot |
| [land.wav](../../data/audio/land.wav) | Movement | thud | 3 | One shot |
| [servo.wav](../../data/audio/servo.wav) | Movement | brush | 3 | One shot |
| [step_concrete.wav](../../data/audio/step_concrete.wav) | Movement | thud | 3 | One shot |
| [step_grate.wav](../../data/audio/step_grate.wav) | Movement | rattle | 3 | One shot |
| [step_steel.wav](../../data/audio/step_steel.wav) | Movement | plate | 3 | One shot |
| [step_stock.wav](../../data/audio/step_stock.wav) | Movement | plate | 3 | One shot |

## Audio teardown under accelerated headless testing

Godot 4.7.2 intermittently reports outstanding WAV playback references when a headless test frees a playing scene and immediately quits. The RD-020 environment test completed 37 checks without a warning. The first RD-020A trace completed the same 37 checks and reported five WAV resources and five corresponding playback instances.

Six RD-020A runs with ordinary teardown all passed; two reported the warning. A candidate that explicitly stopped every voice, detached its stream and cleared the manager caches also passed all six runs; one still reported the same ten instances. The candidate was discarded.

A separate empty scene with six built-in spatial players, one WAV and no Facility scripts reproduced the warning in five of five runs. Keeping the engine processing for 250 ms of wall time after freeing the scene eliminated it in five of five runs. The production scene transition remains immediate. This investigation identifies a process-exit timing effect and does not establish a retained gameplay node or a long-session memory leak.
