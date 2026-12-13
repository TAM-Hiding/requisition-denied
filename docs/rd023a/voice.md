# Aurora speaker auditions

Start with the same six lines at comparable listening levels. Each file is a single speaker in the order below. The fourth file changes only Cori's requested speaking rate. Recordings are mono, 22.05 kHz, with 450 ms between utterances and a common −23 dBFS track RMS. The level adjustment is for the comparison files only.

| Audition | Profile | Delivery |
| --- | --- | --- |
| [LJSpeech](voice/ljspeech.ogg) | US, previous neural default | Native |
| [Cori](voice/cori.ogg) | UK, alternate | Native |
| [Kristin](voice/kristin.ogg) | US, alternate | Native |
| [Cori, slower](voice/cori-slow.ogg) | UK, rate experiment | 94% |

1. I will wait here.
2. The load appears to be shifting.
3. An unusually thorough evaluation of the end stops.
4. That appears to have resolved the fault.
5. I am curious what you intend to do with that assembly.
6. Was that necessary?

Cori delivered the curious line in 2.82 s and the skeptical question in 1.14 s. At 94% these took 3.31 s and 1.30 s. Kristin took 3.09 s and 1.44 s. The stop between lines, punctuation, and text are matched. The synthesizer varies individual takes. A local Whisper tiny.en INT8 transcriber with no prompts reproduced 4/6 lines for LJSpeech, 3/6 for Cori, 4/6 for Kristin and 5/6 for the slower Cori, ignoring case and punctuation. At native rate Cori's “fault” became “fold” and “Was that necessary?” became “was unnecessary.” On the slower take both were transcribed correctly. Each profile reproduced the longer curious observation. This is an intelligibility check on isolated audio. Character, listener preference, and intelligibility alongside machinery still require operator listening.

Keep LJSpeech selected by default while auditioning the two new performances. The production voices use each speaker's native rate, with the existing spatial Dialogue bus. No pitch processing, electronic resonance or gain automation was added. The slower Cori recording provides a second delivery for an operator who prefers the UK voice.

## Local install and playback

Choose a profile and run, for example, `python3 tools/aurora_ai/voice_install.py --voice cori`. Use the same Python interpreter as the game. A one-time install retrieves the pinned packages. Offline gameplay requires only the installed files. Choose the matching voice in Aurora's controls and use **Audition Selected Voice** in the in-world panel, or press **F3** then **F9** near Aurora. Compare beside Aurora and from farther away during crane motion. Repeat at the same positions with LJSpeech and Kristin. Listen for the words “load”, “end stops” and “fault”, and whether the last question sounds curious or accusatory.

Each install prepares four brief command acknowledgements in that speaker's voice. Existing LJSpeech installs can run `python3 tools/aurora_ai/voice_install.py --voice ljspeech --prepare-commands`. Previously installed voices also work without preparing these clips. Ordinary dialogue continues to use local synthesis and the bounded revision-keyed PCM cache. Use `--remove --voice cori` to remove just Cori. Each profile has an isolated runtime. The measured Cori and Kristin installs each occupy about 188 MB. Flite SLT remains available as the small compatibility option.

## Performance and lifecycle

Six fresh game worker launches per profile used unique uncached lines. A separate one-thread resident benchmark ran the same six requests serially. Times use wall clock unless marked CPU. These are shared Linux x86-64 host measurements.

| Profile | Fresh process median | Resident init | Resident synthesis median (CPU) | Resident round trip median | Idle RSS after init | Largest observed request RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LJSpeech | 1.20 s | 1.13 s | 146 ms | 147 ms | 113 MiB | 193 MiB |
| Cori | 1.34 s | 0.93 s | 223 ms | 224 ms | 113 MiB | 192 MiB |
| Kristin | 1.83 s | 1.16 s | 201 ms | 202 ms | 113 MiB | 195 MiB |

The resident prototype kept one model alive between requests and recorded zero user CPU ticks over each half-second idle sample. Its inherited pipes allow one outstanding request; EOF, five seconds idle, a one-minute deadline or parent death ends the worker. An offline lifecycle test observed an idle exit after 5.14 s, clean EOF exit, termination during an outstanding synthesis and child termination after forcibly killing its parent. It is a developer benchmark. The game retains short-lived workers because spontaneous dialogue can be minutes apart. Prepared command audio captures much of the perceived benefit for direct commands without reserving a model between interactions.

In a network-isolated namespace, “I'll wait here.” took 57 / 64 / 60 ms including process launch and the first copy to an empty cache for LJSpeech / Cori / Kristin. The same worker path synthesized a new mechanical observation for each profile in 1.80 / 2.08 / 1.76 s and served its repeat from cache in 79 / 67 / 85 ms. The standalone worker regression passed 57 checks with all four profiles available. These timing measurements exclude game scheduling, loading the sound into Godot, spatial processing and playback. CPU and latency on the operator's Dell remain to be measured.

To reproduce the six-request trial, run `python3 tools/aurora_ai/voice_benchmark.py /tmp/aurora-cori --voice cori --fresh` with the selected profile installed. A second run with `--speed .94` instead of `--fresh` generates the slower comparison.

## Model provenance

Cori and Kristin were trained by Bryce Beattie from English-language LibriVox recordings. Their Piper cards identify the datasets as public domain and the models as medium, single-speaker exports. The trainer lists approximately 24 hours for Cori and 11½ hours for Kristin. [Trainer's catalog](https://brycebeattie.com/files/tts/) · [Cori model card](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_GB/cori/medium/MODEL_CARD) · [Kristin model card](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_US/kristin/medium/MODEL_CARD)

The user installer verifies the archive digest and installs the same hash-pinned Sherpa-ONNX 1.12.31 CPU stack used by the prior LJSpeech profile. Only generated audition audio is distributed here. Upstream archives include model weights and eSpeak NG data. Applicable runtime, phonemizer and existing-speaker notices are documented in [RD-023 voice provenance](../rd023/voice.md). [Sherpa-ONNX TTS model releases](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models)

| Archive | Bytes | SHA-256 |
| --- | ---: | --- |
| vits-piper-en_GB-cori-medium.tar.bz2 | 67,257,412 | 49c9a5361bbdd95d7ca9687c4de11e5908481f65e7c7c368960df79949fdac2b |
| vits-piper-en_US-kristin-medium.tar.bz2 | 67,259,230 | c2206f572df2956c50b1ae3367eebce3853c663e890cba8048cd62b1e4dbe6c7 |
