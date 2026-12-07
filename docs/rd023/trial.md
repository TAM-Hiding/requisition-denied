# Aurora in the Engineering Test Hall

These trials use the actual Godot 4.7.2 Facility, Jolt bodies, fastener graph, wheel contacts, save publisher, restoration code and stereo mixer. A scripted operator and a separate observation camera make the sequence repeatable.

## Recordings

- [Fresh reinforcement joint, stereo](media/offline-joint.mp4). Qwen3 0.6B and the LJSpeech voice produce a new response to an actual seated Uni-Bolt, with the entire game and both workers in a network namespace that has only loopback and no routes.
- [Test Hall operator trial, 32 seconds, stereo](media/test-hall.mp4). An uncut development take shows the initial inspection, fabrication, occupied and autonomous travel, repeated failures, hoist, five seconds of silence and Continue. It retains an imperfect generated line at about 15 seconds. The final guard rejects that inference.
- [Spatial voice, 8 seconds, stereo](media/spatial-voice.mp4). Aurora acknowledges **Wait** with the same neural voice on opposite sides of the listener. Both takes contain the game's mixed audio and subtitles. Headphones make the change easier to hear.

## Matched workload

The camera first follows Aurora inspecting the equipment bench. The fixture requests one left-hand Mecanum wheel from the real dispenser, builds the ordinary thirteen-part carrier with its reference jig, and secures a reinforcement to its installed seat using a Uni-Bolt. The operator mounts the seat, drives with W, brakes and dismounts. The unoccupied cart receives a separate destination. Applied loads shear the reinforcement bolt on three successive installations. The bridge and hoist then move, and Aurora receives a Wait command. A fresh Facility reconstructs the published checkpoint with the assignment and memories. Direct manipulation and seat placement use fixture setup. The cart physics, fasteners, camera, engine audio and dialogue decisions run normally.

The trial requests a 10-second minimum interval, a 100% *opportunity* probability and an eligible speech window at the repeated joint load. These are exhibition settings. Model silence, topic cooldown, stale results, visibility and repetition checks still apply. A normal installation uses the longer default cooldown. The no-model RD-022C baseline performed the same mechanical sequence.

Run the fixture in a disposable Linux user-data directory. Use a distinct test data directory for each profile. Set `RD_AURORA_AI_HOME` and `RD_AURORA_VOICE_HOME` to the optional installations when they live outside that directory.

```sh
XDG_DATA_HOME="$(mktemp -d)" RD023_MODE=both RD023_METRICS=/tmp/aurora-gameplay.json \
  godot --path . --rendering-method gl_compatibility --fixed-fps 24 \
  --script res://tests/rd023_gameplay_trial.gd
```

The other modes are `off`, `voice` and `language`. Set `RD023_PROFILE` to `small` or `medium` and `RD023_VOICE` to `ljspeech` or `slt`. For the short spatial trial, use `--script res://tests/rd023_spatial_trial.gd --write-movie /tmp/aurora-spatial.avi`. For a narrated scene capture use the gameplay script with `--write-movie /tmp/aurora-hall.avi -- --film`. The speech track comes directly from Godot. The optional camera cue moves to Aurora during a generated remark.

## Stereo verification

A second fixture put Aurora left of the camera, then on its right, and issued the same Wait command in each take. It sampled the real Dialogue bus while the spatial player was actively reproducing the local LJSpeech clip. The source stayed on the moving probe within the precision of the recorded world transforms. The subtitle in both takes was “I'll wait here.”

| Neural voice take | Speaker distance as speech started | Audio frames sampled | Dominant channel power advantage |
| --- | ---: | ---: | ---: |
| Left | 1.70 m | 55,808 | Left +3.20 dB |
| Right | 2.14 m | 56,320 | Right +1.56 dB |

A separate run with lightweight Flite SLT gave +3.20 dB left and +2.07 dB right. The observation camera and physical probe were at different distances and orientations between takes. These figures demonstrate directionality in this setup. Human acceptance of delivery, humor and spatial quality belongs with the operator.

## Frame times and game-state results

The same scene ran on Linux x86-64 with a 60 Hz physics simulation and fixed 24 Hz render stepping. The OpenGL compatibility renderer used Mesa llvmpipe on the host CPU. Each row covers 676 rendered frame intervals, including the vehicle, loose article, crane, fastening and reconstructed world. Times are observed wall milliseconds between frames and Godot’s reported physics-process milliseconds. Fixed stepping made mechanics comparable even when this shared machine rendered slower than real time. Other work on the development host varied between runs. These measurements cannot predict frame rate on the Dell or establish a portable percentage overhead. Both optional systems default off.

| Build and options | Frame median / p95 | Physics median / p95 | Save at end of run | Rendered frames with inference pending |
| --- | ---: | ---: | ---: | ---: |
| RD-022C | 108.4 / 202.9 ms | 7.5 / 26.9 ms | 125 ms | 0 |
| off | 110.7 / 184.0 ms | 7.1 / 35.5 ms | 127 ms | 0 |
| language | 117.7 / 188.9 ms | 8.9 / 39.9 ms | 164 ms | 56 |
| voice | 117.4 / 285.1 ms | 8.8 / 41.8 ms | 345 ms | 0 |
| both | 116.9 / 202.2 ms | 8.0 / 41.2 ms | 290 ms | 49 |

[Per-phase measurements](trial-timings.csv) retain the median and p95 for each fixture phase. The checkpoint restored into a fresh Facility scene uses 64 entity records. Each RD-023 mode passed 19 checks, including restoration of 14 distinct witnessed facts, independent flight, travel, actual fastening and the Wait assignment. The original baseline passed the 18 applicable checks. All measured modes drove 1.21 m under W input, moved 1.48 m on the autonomous assignment and displaced the crane hook 2.66 m.

The language and combined timing passes each invoked Qwen3 0.6B locally on a sheared joint. Both rejected the model's unsupported construction-ending implication and used the authored fastener line. The decision took 6.83 s and 6.19 s, respectively. Each game also published a second checkpoint *while inference was active*, in 124 ms and 130 ms. In a separate earlier congested run, the same scene hit the 25-second worker limit and used the authored line. The 1–4 second dialogue target was missed in these passes. One successful command synthesis took 2.61 s on a cold voice-only run. Audio already in the cache was available sooner.

The uncut recording predates the final output guard. Across three real breaks, Aurora made one remark that acknowledged the sheared fastener but inferred that construction had ended. Her original line, **“The fastener sheared, a quiet but decisive change, marked the end of a potential construction phase,”** is included in the recording so the limitation can be judged directly. The shipped guard rejects that wording. A finite filter still cannot establish that every short sentence is grounded.


A separate graphical run used `-- --driving-workers` to install the reinforcement and immediately drive, then recall Aurora while the unoccupied cart was underway. Chassis speed exceeded 0.08 m/s on 60 rendered samples during real language inference and on 17 during real neural synthesis. The recall preempted the pending thought and took effect immediately. All 20 checks passed.

For the focused offline clip, add `--fresh-joint` after `--film`. The joint gets its own speech window just as Otis secures a reinforcement to the seated cart. The observed wheel-module delivery, fastening and chassis stayed in memory, and the worker received their activity summary. The model independently returned **“At least the bolt sits where it should, but I’d like to see how the wheel fits into the assembly.”** It mentions the correctly seated bolt and a witnessed wheel. Its curiosity is wordier than the intended dry style. The entire Linux process tree ran with only the loopback interface and an empty IP routing table. Loopback provided the local X11 display. The models and cold audio cache used ordinary local files. In the published recording, generation took 10.16 seconds, synthesis took 3.03 seconds, and a 5.46-second synthesized line played through to its end. The checkpoint completed in 98 ms during inference.

The focused trial was repeated after the sensor-vocabulary change with a fresh cache and no external network route. The final game presented the same bolt-and-wheel sentence in the same speaker. Generation took 6.72 s, voice synthesis took 1.84 s and the checkpoint during inference took 79 ms. The original recording remains representative of the spoken line and its physical source.
