# Aurora's voice

**Piper LJSpeech medium** is the provisional voice. It has one US English speaker, a fixed rate, and a 22,050 Hz mono output. The comparison below includes the same fabrication remark and acknowledgement in all three voices. Play the recordings on headphones, then hear the selected voice behind Otis and across the running Test Hall. Pacing, mechanical pronunciation, audibility over machinery and the delivery of a dry line still need operator listening.

| Recording | Profile | Prototype use |
| --- | --- | --- |
| [Piper LJSpeech medium](voice/piper-ljspeech.ogg) | Single speaker, ID 0 | Recommended optional neural voice |
| [CMU Flite SLT](voice/flite-slt.ogg) | CMU US SLT, fixed native rate | Lightweight alternative selected explicitly |
| [Kokoro-82M INT8](voice/kokoro-heart.ogg) | US English af_heart, ID 3 | Comparison only |

Each recording contains these three original lines, in order.

1. “The crane is moving. The suspended load has other plans.”
2. “Four wheel modules and a battery. I see where this is going.”
3. “I will wait here.”

## Installation and removal

On Linux x86-64, use the same Python 3 as the launcher. The pinned binary wheels cover CPython 3.10 through 3.12, including Ubuntu 22.04's Python 3.10. From the project checkout run:

```sh
python3 tools/aurora_ai/voice_install.py
python3 tools/aurora_ai/voice.py status --voice ljspeech --cache-dir "${XDG_CACHE_HOME:-$HOME/.cache}/rd-voice-test"
```

The installer requires Python's pip module. The first command is the explicit online provisioning step. It checks the model archive size and SHA-256 before extracting it, checks every wheel against the pinned manifest, and publishes only after all files are available. It installs in the user's data directory, outside the checkout. On this Linux/Python 3.12 host the payload was **187,272,927 bytes**. After installation the engine, phonemizer, speaker and audio generation operate offline.

For an offline installation using previously acquired files, provide the pinned model archive with `--archive /path/to/vits-piper-en_US-ljspeech-medium.tar.bz2` and set `PIP_NO_INDEX=1` and `PIP_FIND_LINKS=/path/to/pinned-wheels`. Use the profile check above to verify availability. The package name, version and accepted wheel hashes are in [voice_requirements.txt](../../tools/aurora_ai/voice_requirements.txt). The installer fails closed if upstream replaces the archive or the selected wheel has an unexpected hash.

In Mechanical Settings, enable generated voice and select LJSpeech. Use the existing Dialogue volume control. Voice and subtitles can be selected independently. An unavailable selected voice leaves subtitles available according to the subtitle setting. The compact SLT appearance and accent remain consistent whenever SLT is selected.

For SLT install the distribution's **libflite1** package with its normal signed package manager, then select SLT. The worker loads its system-provided engine, English lexicon and voice through the system linker. They occupied 5,197,952 bytes of selected libraries here. The distro may install additional unselected voices. Choose SLT explicitly if you want this lower-resource profile.

To remove the optional neural installation, disable generated voice and run `python3 tools/aurora_ai/voice_install.py --remove` with the original Python version and data directory. Cache cleanup is a separate control. The installation root normally uses `$XDG_DATA_HOME/requisition-denied/aurora/voice`, defaulting to `~/.local/share/requisition-denied/aurora/voice`. Development runs with isolated game data can set `RD_AURORA_VOICE_HOME` to this directory. Switching Python minor versions requires installing the matching wheel set.

## Synthesis measurements

All three engines ran locally on CPU. The game worker starts a separate, lower-priority process for a cache miss. Piper used Sherpa-ONNX 1.12.31, one model thread, CPU provider and the same speaker for every request. The next table reports measured intervals from this shared host; other builds were active. The recordings include no effects, pitch shift, or audio normalization.

| Engine | Three utterance durations, seconds | Synthesis timing | Peak worker RSS |
| --- | --- | --- | --- |
| Flite 2.2 SLT, 16 kHz | 3.62 / 3.52 / 1.40 | 0.152 / 0.132 / 0.090 s end-to-end, fresh process for each | 18.4 MiB |
| Piper LJSpeech, 22.05 kHz | 3.80 / 4.10 / 1.04 | 1.708 / 3.140 / 3.000 s end-to-end, fresh process for each | 174.6 MiB |
| Kokoro INT8 af_heart, 24 kHz | 3.24 / 3.29 / 1.05 | 3.044 s model initialization, then 7.591 / 6.240 / 2.078 s synthesis, one resident process | 345.5 MiB |

An additional Piper trial in one resident process took 1.383 s to load and 0.297 / 0.283 / 0.074 s to generate. A separate uncached Piper game-worker request rendered PCM with the kernel denying socket creation, connection, send and receive. Its first render took 1,574 ms. Its cache lookup took 0.31 ms inside the worker, excluding process launch. The stored audio matched the first render. The nine audition source clips all contained nonzero signal without clipped samples. Average RMS per line ranged from −24.6 to −22.3 dBFS for Piper, −15.9 to −15.1 dBFS for Flite and −24.4 to −23.9 dBFS for Kokoro. The actual Dialogue bus, spatial attenuation and other audio affect perceived level in the Hall.

Two offline English recognizers transcribed the PCM with no script, hotwords, grammar or per-voice tuning. Whisper tiny.en INT8 reproduced all three Piper sentences, allowing punctuation and numeral normalization. For SLT it rendered part of the fabrication line as “Wheel nodules in the battery”. For Kokoro it rendered “and a battery” as “in a battery”. PocketSphinx 5.0.4 was less reliable across all profiles. Its uncensored transcripts follow.

| Line | Flite | Piper | Kokoro |
| --- | --- | --- | --- |
| Crane | the crane is moving the suspended love has other plans | crane is moving the suspended lopez other plants | the crane is moving suspended load has other plans |
| Modules | for real modules and battery i see where this is going | four wheel modules and the battery they see where this is going | for we have modules and a battery i see where this is going |
| Wait | i will wait here | i'm always here | i will wait here |

These measurements support testing Piper first. They leave character fit and subjective naturalness for operator audition. Kokoro's latency on this CPU made its longer remarks less useful for short-lived observations. GPU inference was outside the measured speech configurations. The recognizers are evaluation tools only.

## Worker and cache

The game launches `voice.py synth --voice PROFILE --cache-dir DIR --text TEXT --response FILE --parent-pid PID` with separate arguments. Results name the generated PCM, selected voice, engine revision, cache hit, latency and managed byte count. There is no network listener or persistent synthesis daemon. A Linux parent-death signal, a strict timeout, one thread for the neural model and a maximum of 220 characters bound each job. The game owns the final selection, subtitles and spatial playback.

The PCM cache holds up to **8 MiB and 96 entries**. A key includes normalized text, speaker, profile revision, fixed synthesis configuration and cache format. Piper pins the model/runtime revision, while SLT fingerprints the loaded voice, engine and phonemization library bytes. Workers serialize publication with a file lock, validate the complete PCM before atomic replacement and discard incomplete files. Clear and eviction operate on managed filenames only. Generated PCM stays outside world saves. `voice_checks.py` passed 27 checks with both profiles installed, including missing assets, repeated and corrupt PCM, bounds, cache cleanup and unrelated-file retention.

## Dependency and voice provenance

| Asset | Origin and terms | Integration |
| --- | --- | --- |
| Piper medium US LJSpeech weights | Bryce Beattie trained this single-speaker model from scratch and labels this specific voice public domain. The LJ Speech corpus comprises public-domain readings drawn from LibriVox. [Author's voice list](https://brycebeattie.com/files/tts/) · [Dataset](https://keithito.com/LJ-Speech-Dataset/) · [Specific model card](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_US/ljspeech/medium/MODEL_CARD) | Optional Sherpa release archive, 67,169,893 bytes, SHA-256 `3dfb4b759d8be032a4903a9538d128b0fda2a06ab1de6cbc2d93a97e2dd83dba`. The game repository includes only rendered audition audio. |
| Sherpa-ONNX and ONNX Runtime | Sherpa-ONNX uses Apache-2.0. ONNX Runtime uses MIT and includes additional third-party notices. [Sherpa](https://github.com/k2-fsa/sherpa-onnx/blob/master/LICENSE) · [ONNX Runtime](https://github.com/microsoft/onnxruntime/blob/main/LICENSE) | Optional separate Python speech process. Preserve notices, third-party terms and applicable source obligations in any binary distribution. |
| Phonemization | The Piper model uses eSpeak NG phonemization and voice data. eSpeak NG uses GPL-3.0-or-later, with additional notices for specific components. [eSpeak NG](https://github.com/espeak-ng/espeak-ng) | User installer obtains compiled upstream packages and data. Redistributing a combined runtime requires reviewing linked components, retaining notices and meeting applicable corresponding-source obligations. |
| NumPy | NumPy 1.26.4 uses BSD-3-Clause and its binary wheels include additional dependency notices. [Wheel and source notices](https://github.com/numpy/numpy/blob/v1.26.4/LICENSE.txt) | Installed into the optional voice directory, isolated from the game interpreter's normal import path. |
| SLT speaker, engine and lexicon | CMU Flite includes the SLT voice built from the CMU ARCTIC US female recordings. The CMU-style permissive terms require attribution and preservation of notices, and prohibit implied endorsement. Specific language-data and library notices appear in the distribution's copyright file. [Flite notices](https://github.com/festvox/flite/blob/master/COPYING) · [CMU ARCTIC](http://www.festvox.org/cmu_arctic/) | Uses the distro-installed 2.2 libraries. The checkout distributes the audition output. |
| Kokoro-82M af_heart | The published model card identifies Apache-2.0 weights and describes open and synthetic training data. The card does not provide an individually attributable recording lineage for every voice. [Model card](https://huggingface.co/hexgrad/Kokoro-82M) · [Voice information](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md) · [Speaker mapping](https://github.com/k2-fsa/sherpa-onnx/blob/master/scripts/kokoro/v1.0/generate_voices_bin.py) | Evaluation-only Sherpa `kokoro-int8-multi-lang-v1_0.tar.bz2`, 132,353,410 bytes, SHA-256 `72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653`. Contains generated audition audio only in this repository. |
