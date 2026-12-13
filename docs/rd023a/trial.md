# Aurora in the Engineering Test Hall

## Matched normal sessions

A scripted operator completed three separate activities on each build. Both used Qwen3 0.6B and the LJSpeech neural voice, with enhanced dialogue, subtitles and speech switched on. All other dialogue settings kept the build's defaults, including a 43-second minimum interval, a 55% opportunity slider and a 120-second topic cooldown. No direct command acknowledgements contributed to these counts.

| Activity | Seconds per build | RD-023 played | RD-023A played | RD-023 per minute | RD-023A per minute |
| --- | ---: | ---: | ---: | ---: | ---: |
| Service and crane operation | 200 | 0 | 1 | 0.00 | 0.30 |
| Fabrication and vehicle work | 185 | 1 | 1 | 0.32 | 0.32 |
| Workshop exploration | 240 | 0 | 1 | 0.00 | 0.25 |
| **All sessions** | **625** | **1** | **3** | **0.10** | **0.29** |

The service session used three actual relay repairs and periods of crane travel. The revised build acknowledged the second repair with “The service work is a welcome change.” It rejected similar wording on the third. The fabrication workload included two dispensed wheels, two seated Uni-Bolts and assembly and autonomous movement of a thirteen-part cart. Aurora’s revised remark was the authored fallback “One more bolt in place.” The four-minute exploration involved five changes of position around the equipment bench while Aurora chose her own flight targets. She spoke once in the revised session.

Across these three independent worlds, default cadence increased. The exploration result falls at the quiet end of the operator's two-to-four-minute reference range. The fabrication session averaged one audible remark per 185 seconds, outside the requested 45–90-second range. Between the first wheel order at 20 seconds and completion of the thirteen-part cart at 100 seconds, each build produced one audible remark in 80 seconds. The full shop workload also includes autonomous travel and quiet observation. Each activity has one run per build. The small counts, seeded operator and shared CPU limit extrapolation to longer human-operated sessions.

| Pipeline stage | RD-023 | RD-023A |
| --- | ---: | ---: |
| Sensor samples / optical / auditory / contact | 65 / 42 / 0 / 0 | 65 / 30 / 0 / 0 |
| Recorded / opportunities / habituated | 38 / 36 / 6 | 30 / 28 / 2 |
| Relevant / attention suppressed / cooldown suppressed | 33 / 4 / 23 | 26 / 4 / 12 |
| Out of range / busy / preempted | 3 / 0 / 0 | 2 / 0 / 0 |
| Inference jobs / model chose silence / invalid output | 6 / 2 / 0 | 10 / 0 / 0 |
| Unsupported / repetitive / stale | 2 / 0 / 1 | 6 / 1 / 1 |
| Worker unavailable / timeout / synthesis failure | 0 / 0 / 0 | 0 / 0 / 0 |
| Generated accepted / authored accepted / played | 1 / 0 / 1 | 2 / 1 / 3 |

Some source samples concern the same entity. A sensor can reject a sightline, qualify an audible disturbance or retain a memory without offering a remark. Relevance is measured near Otis, before attention and timing filters. A late worker error can coexist with stale evidence. The complete per-activity counters, settings, requests, actual job times and transcriptions are available in the [session record](trial/sessions.json).

## Reproduction and timing

Each cold Facility used seed 23 for the probe and crane, fresh user data, a 60 Hz physics clock and 10 render frames per simulated second. The fixture staged actor and probe viewpoints before specified interactions. Physical movement, sensor samples, recall, scheduling, language, validation and playback then ran normally. The three workloads ran sequentially. Quiet headless intervals advanced as fast as the engine allowed. During language, synthesis and playback, each 100 ms of simulated time had at least 100 ms of wall time. The captures used software-rendered Movie Maker and therefore ran slower than real time. A private Linux network namespace had loopback and an empty route table. Models were installed before the trial.

An earlier stress run alongside simultaneous software rendering and regression jobs produced stale responses and an inference timeout. The measured baseline maintenance job in the matched rerun took 4.09 seconds, compared with 25.32 seconds in the contended repair run. We paused an initial regression run during the comparisons. The final low-priority regression run overlapped part of the last workshop trial. They do not establish latency on the operator's machine.

With the optional small model and LJSpeech installed, repeat each of `repair`, `shop` and `explore` in a separate disposable user-data directory. The baseline is commit `1490965` plus the [measurement-only counter patch](../../tests/fixtures/rd023a/baseline-counters.patch.gz) (apply with `gzip -dc /path/to/baseline-counters.patch.gz | git apply -`). Use the same [session fixture](../../tests/fixtures/rd023a/operator_session.gd) in both checkouts. Import the project with `godot --headless --editor --import` once in a new checkout.

```sh
RD_AURORA_AI_HOME="$HOME/.local/share/requisition-denied/aurora-ai" \
RD_AURORA_VOICE_HOME="$HOME/.local/share/requisition-denied/aurora/voice" \
XDG_DATA_HOME="$(mktemp -d)" RD023A_SCENE=repair RD023A_METRICS=/tmp/repair.json \
godot --headless --path . --fixed-fps 10 --script tests/fixtures/rd023a/operator_session.gd
```

## Recorded play

- [A remembered repair, 12 seconds, stereo](trial/remembered-repair.mp4). After one witnessed service with dialogue attention set to zero, Otis repairs the relay again with attention at 100%. The local model returns “The service work is a welcome change.” The camera shows ordinary crane operation during 22 sampled render frames of inference. The model used 6.82 seconds of wall time, spanning 3.3 simulated seconds in the renderer. The LJSpeech voice and subtitle start together. This recording captures the same wording observed independently at normal settings.
- [Two repairs, 27 seconds, stereo](trial/repairs.mp4). Two excerpts from an 84-second take show real inspections, repairs and crane travel. Aurora says “That service panel has earned a second look” and “That adjustment seems worth remembering.” Both are authored fallback lines synthesized in the game. One worker timed out and two proposed lines failed grounding across the full three-repair take. The crane travelled during 123 sampled render frames of inference.
- [Silent cart investigation, 18 seconds, stereo](trial/cart.mp4). A physical vehicle receives a destination at five seconds. The probe and operator were staged near the cart, with the final probe pose placed at six seconds to provide a clear sightline. At 6.07 seconds the optical sample reports motion, and at 6.13 the flight controller independently selects the cart. Peak sampled speed was 1.84 m/s. After the cart stopped, Aurora remained about 1.72 m from its cluster through the end of the capture. No dialogue or direct probe command occurred. The stationary portion shows silent observation of the fabricated assembly after its movement.

All three videos retain the original Godot stereo mixer output. The two repair exhibits used a 10-second minimum interval, 30-second topic cooldown and explicit speech windows. The normal frequency table excludes every exhibit. Render them with `RD023A_FILM=1`, the scenes `repair_recall`, `repair_capture` or `cart_capture`, and `--write-movie /tmp/take.avi --fixed-fps 10` on a graphical display. The shared camera tracks the probe during repair audio and keeps the cart and probe in view during the driving take.
