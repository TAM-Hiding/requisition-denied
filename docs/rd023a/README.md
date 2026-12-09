# RD-023A playtest

Use the existing `feature/rd-023-aurora-cognition` branch. From a clean checkout on that branch, run `git pull --ff-only` and launch the Facility as usual. Continue a saved workshop or enter the Engineering Test Hall.

## Release a trapped part

Hold **G** to grab a component. Try placing a wheel under a low crossmember. **G** confirms a clear placement. If clearance fails, press **Esc** once. Move away, select a tool and make a checkpoint. A wheel can remain wedged after Otis lets go. Remove the obstruction or reposition it through an ordinary grab or crane operation. [Watch the wheel trial](grab-cancel.mp4).

## Listen to Aurora

1. Open **Settings → Aurora**. Choose **Normal**, **Quiet** or **Talkative**. Keep your existing voice or install an alternate once from the checkout. For the UK voice run `python3 tools/aurora_ai/voice_install.py --voice cori`. Substitute `kristin` for the US alternate. Install the small language model with `python3 tools/aurora_ai/llm_install.py small` if needed. Subsequent gameplay runs offline. [Installation and removal](../rd023/README.md).
2. Enable **Generate contextual remarks** and **Speak Aurora’s remarks** for the full trial. Select the installed voice and save settings. Stand near Aurora. In a development build press **F3** then **F9** to audition the selected voice. Each audition uses the same line. The in-world Aurora settings panel has the same action. It works even with spontaneous speech off.
3. Repair a fault while she can see it, then repair a similar fault later. Send a cart past her and leave an unchanging assembly nearby. Watch which she investigates, what she can actually see, and how long she stays quiet afterward. F3 shows observations, model decisions and audio playback separately. Try the **Dialogue** volume slider next to operating machinery.
4. Give a direct **Wait** or **Follow** command while she is thinking. Save during workshop activity, quit, then **Continue**. Check her assignment and remembered events. Start a separate world to check that those memories stay with the original save.

![Aurora settings](settings.webp)

The [matched voice auditions](voice.md) include all three neural speakers reading identical lines and a slower UK take. LJSpeech remains selected by default. Choose by ear, especially for “end stops” and “fault” alongside the working crane.

## Evidence from this build

- [Escape and collision recovery](grab.md) records the original softlock, a moving crossmember and trials under both a bolted chassis and a two-point crane load.
- [Attention, observation and cooldowns](cadence.md) explains the separate decisions shown in F3. [Language results](language.md) compare the same local model before and after the change. [Independent review](review.md) includes unseen prompts, obstruction reproduction and cold saves from the two preceding builds.
- [Watch an actual Qwen repair remark during crane travel](trial/remembered-repair.mp4), [compare two authored repair acknowledgements](trial/repairs.mp4), or [watch Aurora silently investigate a cart](trial/cart.mp4). All spoken clips use actual neural playback. The cart recording uses the running physics and flight controllers.
- The registered in-game audition regression checks the F3/F9 control and cancellation of duplicate requests. The installed-voice variant also verifies matching subtitle timing, movement of the playing source, and the Dialogue gain. To repeat it after installing LJSpeech, run `godot --headless --path . --script tests/validate_aurora_audition.gd -- --expect-audio`.
- Graphics in these captures used Mesa llvmpipe. Qwen and Sherpa-ONNX used the Intel Xeon Platinum 8573C CPU. This host exposed no NVIDIA or other render device. Latency, masking by machinery, and character preference on the operator’s Dell G16 remain open.

Across 625 matched simulated seconds per build, the speaker played once on RD-023 and three times on RD-023A. The candidate produced one generated repair comment, one authored fabrication line and one generated exploration comment. Both versions spoke once during the 185-second shop session. The provisional fabrication cadence still needs operator confirmation. [Sessions, timings and recordings](trial.md).
