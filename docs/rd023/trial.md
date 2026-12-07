# Aurora in the Engineering Test Hall

These trials use the actual Godot 4.7.2 Facility, Jolt bodies, fastener graph, wheel contacts, save publisher, restoration code and stereo mixer. A scripted operator and a separate observation camera make the sequence repeatable.

## Recordings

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
