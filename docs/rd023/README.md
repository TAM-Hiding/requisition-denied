# Aurora in the Engineering Test Hall

RD-023 adds locally generated remarks, a spatial voice and memories tied to the current Facility save. Follow, Wait, Return and Resume still act through Aurora’s existing flight controller. On first launch the game uses authored subtitles. You can enable voice alone, enhanced dialogue alone, or both. Turning off enhanced dialogue stops model jobs. The lightweight observation system can still remember events in this world.

## Install and enable

The playtest branch is `feature/rd-023-aurora-cognition` in [draft PR #28](https://github.com/TAM-Hiding/requisition-denied/pull/28). In an existing clean project checkout, select it with:

```sh
git fetch origin
git switch feature/rd-023-aurora-cognition
```

From that checkout on Linux x86-64, run the following once with internet access. Use the same Python 3 interpreter as the desktop launcher’s PATH. The pinned neural voice installer supports Python 3.10 through 3.12 and requires pip. Both installers verify downloaded assets. The small model, CPU runtime and neural voice together occupy about 685 MB on the development machine. Ordinary game launches do not download assets.

```sh
python3 tools/aurora_ai/llm_install.py small
python3 tools/aurora_ai/voice_install.py
python3 tools/aurora_ai/llm.py --probe --profile small
packaging/linux/launch
```

1. Open **Settings → Aurora**. Enable **Generate contextual remarks** and **Speak Aurora’s remarks**. Select the model you installed and **LJSpeech · neural**. Keep subtitles on for the first trial. Choose **Save settings** (or **Save Aurora Settings** at the in-world terminal).
2. Enter **Engineering Test Hall** or **Continue** a working save. Use the audio settings’ **Dialogue** slider for volume. The low-cost **SLT · compact** voice is an explicit alternative on systems with the CMU Flite SLT shared libraries.
3. Toggle **F3** in the Facility to inspect the current observation, scheduler decision, model status and latency. The first inference follows a qualifying observation. Waiting silently can be the expected result. A missing model leaves authored dialogue available, and a missing voice can still display the subtitle.

For the larger profile, install `medium` in place of `small` and select it under Aurora. Each installation is optional. CPU inference works independently of the GPU used to render the game.

## Five-minute operator trial

- Let Aurora inspect the shop on her own while you bring out wheel modules and stock. Make the first Uni-Bolt connection within sight, then complete several more. Compare her response to the first change with her response to repetition.
- Let her see a moving or overturned cart, then a separate crane operation. Compare what she says about a visible event with what she can know about noise behind a wall. Her recent observation and the outcome appear in F3.
- Ask her to follow, then wait. Walk around her during an acknowledgement and listen for the direction of the voice. Switch subtitles off and on. Check how soon the steering, crane and menus respond while she considers a remark.
- Save near a recently observed assembly, quit, and **Continue**. Look for the remembered topic and ongoing assignment. Open a separate new world and check that it starts with its own memories.

## Disable or remove

Turn off enhanced remarks and voice and save settings to return to the authored presentation. **Clear Generated Voice Cache** is available on the in-world settings panel. From the checkout, remove the optional downloads with:

```sh
python3 tools/aurora_ai/llm_install.py small --remove
python3 tools/aurora_ai/voice_install.py --remove
```

Use `medium --remove` if you installed the larger model. World saves and checkpoints are independent of the model files.

## Development baseline and consolidation

The baseline is verified RD-022C at `856d868a0fdc3bf1aab37b669e5750e2e8c6362b` on draft PR #27. At the start of this work, PRs #20 through #27 were open. This branch targets the head branch of #27. For eventual integration, accept each dependency in order, beginning with #20. After each merge, verify the next PR’s base and diff, rerun its regression suite, and keep a backup of a representative world for Continue tests. A squashed or rebased predecessor may require restacking the next branch to keep the diff reviewable.

[Architecture](architecture.md) · [Perception events and memory budgets](perception.md) · [Dialogue scheduling and output validation](dialogue.md) · [Local model installation and licensing](models.md) · [Model comparison](models-results.md) · [Voice auditions and licensing](voice.md) · [Graphical gameplay trials](trial.md) · [Independent review](review.md)

[Watch Aurora comment on a newly installed joint offline](media/offline-joint.mp4) · [Watch the full workshop sequence](media/test-hall.mp4) · [Hear the same acknowledgement on opposite sides of the listener](media/spatial-voice.mp4). The eight-second stereo recording uses the game’s actual audio mix. Headphones make the directional change easier to hear.

In a network namespace with no external route, the installed 0.6B worker produced “At least, this bolt sits where it was supposed to.” in 5.70 seconds. A fresh LJSpeech worker rendered its first WAV in 2.10 seconds. These shared-host figures include cold startup and exclude the time Aurora deliberately waits before considering an event.
