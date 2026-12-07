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
