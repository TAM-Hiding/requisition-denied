# Aurora voice and Grab V1 follow-up

## Aurora’s canonical voice

New settings select **Sarah · US (Kokoro)**. Speech remains optional. Existing explicit voice selections, other profiles, subtitles and the spatial audio bus remain available. To install on Linux x86-64 with Python 3.10–3.12, run the command below and enable voice in Aurora's settings. Use F9 near Aurora to audition it. The game synthesizes locally after installation. The model and Python runtime are downloaded only by the user-invoked installer.

```sh
python3 tools/aurora_ai/voice_install.py --voice af_sarah
```

The installer verifies the Sherpa-ONNX int8 Kokoro v1.0 archive (132,353,410 bytes, SHA-256 `72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653`) and uses pinned wheels. It prepares four command acknowledgements. Speaker index **9** maps to **af_sarah** in both directions in the ONNX metadata. Its 522,240-byte embedding also matched the original Hexgrad tensor byte for byte. The model weights use Apache 2.0. The release retains its upstream license and includes eSpeak NG phonemizer data. eSpeak NG is licensed GPL-3.0-or-later. No model or third-party runtime is bundled in the game repository. [Sherpa model release and speaker mapping](https://k2-fsa.github.io/sherpa/onnx/tts/pretrained_models/kokoro.html) · [Hexgrad model card](https://huggingface.co/hexgrad/Kokoro-82M) · [Original published embedding](https://huggingface.co/hexgrad/Kokoro-82M/blob/f3ff3571791e39611d31c381e3a41a3af07b4987/voices/af_sarah.pt) · [eSpeak NG licensing](https://github.com/espeak-ng/espeak-ng/blob/master/COPYING)

The installed profile occupied 295,940,723 bytes. With one CPU thread, initialization took 2.10 s. Six utterances took 1.99–4.19 s each after initialization. In the production worker a new workshop line took 5.06 s including loading the engine, then 0.59 ms from its PCM cache. A prepared acknowledgement took 1.23 ms inside the worker. These figures exclude the game's process-launch and scheduling latency. The in-engine mixer measured a 3.07 dB left advantage and a 3.43 dB right advantage with the probe on the respective side. The audio source followed Aurora and both takes displayed “I'll wait here.”

## Hands, swing and screenshots

A grip temporarily sets full shoulder, forearm and hand orientations. The normal animation now restores its saved joint bases before advancing its hinge tracks. In the standing release trial, residual third-person joint twist dropped from 140.1° to 0°. Palms now face the struck surface. The crane pendant supplies a grip for the existing first-person hand and forearm. The graphical check counted 17 visible mesh centers in the camera frustum.

With the same 160 kg crane beam and alternating forward/back effort, Otis’s excursion increased from 0.074 to 0.231 m and beam excursion from 0.035 to 0.181 m. Only intentional effort while suspended under gravity was tripled. The arms retain their 1,450 N cap and equal/opposite force. Waist, hips and knees now follow effort. Hip/knee excursions increased from 2.32°/3.03° to 31.18°/18.95°. Release preserved instantaneous velocity in both builds. The matched grounded 28 kg workpiece push/pull and zero-gravity trials retained their prior measurements.

A mid-jump catch at 0.448 m foot rise passed. The large reported gap did not reproduce there. The largest pre-draw marker error in the 120-frame moving-workpiece comparison was 0.0023 mm. Marker alignment alone cannot establish how the actual palms look on every custom assembly. The operator’s visible-gap report remains open.

Print Screen and capturing the rendered viewport preserved the grip. Giving a separate X11 overlay actual window focus released it through the existing application focus-loss path. The operator’s specific screenshot utility still needs confirmation. G and Esc continue to release immediately. [Rolling operator backlog](https://github.com/TAM-Hiding/requisition-denied/issues/30)

[Independent before/after trials and pendant image](grip-review.md)
