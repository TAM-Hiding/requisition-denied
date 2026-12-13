# Independent audio and Continue review

## Gameplay recordings

These lossless stereo excerpts came from the Godot mixer in a running Linux X11 Facility. They retain their original levels. Each file has 0.35 seconds of silence between excerpts.

| Recording | Start times and actions |
| --- | --- |
| [Walking, equipment and hammer](operator.flac) | 0.0 s Hall concrete, 2.1 s steel mezzanine, 4.1 s grated stair. At 6.1 s Otis stows the wrench, draws and returns the Uni-Bolt, then draws the wrench. At 8.6 s the hammer strikes concrete, followed at 10.9 s by the steel deck. |
| [Before/after hammer](hammer-comparison.flac) | 0.0 s original RD-020 strike on concrete. At 2.3 s revised concrete, 4.6 s steel mezzanine deck, 7.0 s generator sheet-metal cover. All four segments contain three actual swings. |
| [Operating plant](plant.flac) | 0.0 s extractor, 7.7 s coolant pump, 15.3 s generator. Each disconnect is switched on, held for three seconds, then switched off. Captured at 1.5 m from each motor with only Machinery enabled. |
| [Distance and mix controls](distance.flac) | 0.0 s pump at 1 m, 1.7 s at 8 m, 3.3 s at 24 m. At 5.0 s the pump is on the right, then on the left at 6.6 s. At 8.3 s Machinery is at 25%. The last two segments cover mute and stopped pump. |

The [crane festoon](../crane-festoon.mp4) and [nearby Aurora](../aurora-motion.mp4) movies both contain a stereo game mix. Independently decoded audio peaks were −16.0 dBFS and −20.1 dBFS respectively. The [plant motion comparison](plant-motion.mp4) shows the three rotating or vibrating assemblies. Its matching cycle sounds are in the plant recording above.

Footsteps required travel over actual collision surfaces. Each hammer landed through the swing contact callback and a second camera ray. All three swings on each tested surface produced its material-specific cue. Equipment sounds followed the inventory transactions. The final capture placed Uni-Bolt docking at the animated right thigh receiver, 0.605 m above the floor, and the wrench holster at 1.002 m. For the hammer comparison the fixture moved the tool from its saved pouch into Otis's hand. [Event names, source paths and world positions](cue-events.json)

The old hammer concentrated 98% of the first strike’s measured energy between 180 Hz and 1 kHz. Over the same approximately 80 ms attack window, the new concrete, steel deck and sheet-metal strikes measured 16%, 14% and 61% respectively. This matches the stronger low-frequency body in the first two and leaves the sheet cover a distinct resonance. These are matched gameplay recordings from the pre-change checkout and the revised Facility. Values are for these specific strikes, calculated from a mono sum with 512-sample Welch windows.

## Spatial and level measurements

Godot 4.7.2 mixed the game voices into stereo at 44.1 kHz. The capture used Linux X11, Mesa llvmpipe and the Dummy device. A real-time AudioEffectRecord on Master captured the category mixes. A separate Movie Maker run captured **post-Master** output to verify Master attenuation and mute. Levels below are RMS dBFS over the measured window. The FLAC files preserve both channels.

| Coolant pump trial | Result |
| --- | --- |
| Same room at 1 m, 8 m and 24 m | −23.48 dBFS, −45.15 dBFS, digital silence |
| Same 1 m microphone position, Otis moved across the room boundary | −32.45 dBFS, an additional 8.97 dB of attenuation |
| Opposite 2 m lateral offsets with 1 m depth | Right channel led by 5.21 dB on one side. Left channel led by 5.21 dB on the other. |
| Machinery at 100%, 25%, then 0% | −23.48 dBFS, −35.57 dBFS, digital silence |
| Pump switched off after coast-down, remaining categories muted | Every output sample was zero |
| Post-Master at 100%, 25%, 0%, then 100% | −32.45 dBFS, −44.45 dBFS, digital silence, −32.41 dBFS |

No captured sample clipped. The switchable plant also produced three different startup/run/shutdown sequences. The generator recording includes the cross-room attenuation because Otis remained in the Hall while the review microphone moved to the Chamber motor. The relative levels of these three excerpts should be interpreted with that geometry in mind. [Full numerical results](mixer-measurements.json)

## Historical save and process restart

Two separate graphical processes used the real menu and administrative CRT. Process one continued the original 56-entity RD-019 save. Both Hall machines started off and the working generator retained its enabled state. Operating the three disconnects started the extractor and pump and stopped the generator. The terminal saved that world and the application exited. [In-game save confirmation](plant-terminal-save.webp)

Process two used Continue. It found both running voices within 1 cm of their respective moving parts and no playing generator voice. The two launches passed **34 and 29 live checks**. Their saved graphs also matched the original 56 object identities and inventory ownership, arrangement, equipment condition, seven generated objects, joined assembly and sling, suspended load, open locker door and supported pouch, damaged generator panel, and Aurora's assignment and waiting goal. The old save remained byte-for-byte intact in the backup.

## Reproduction

Run from the project directory with an active Linux X display. Substitute an empty writable directory for `/tmp/rd-mix`. Audio capture uses real time. Keep Movie Maker's fixed rate only for the separate Master check.

```sh
profile="$(mktemp -d)"
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_STATE_HOME="$profile/state"
godot --headless --editor --import
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 320x180 \
  --script tests/fixtures/spatial_audio_review.gd -- /tmp/rd-mix
godot --rendering-method gl_compatibility --write-movie /tmp/rd-master.avi --fixed-fps 30 \
  --script tests/fixtures/master_audio_review.gd
ffmpeg -i /tmp/rd-master.avi -map 0:a:0 -c:a pcm_s16le /tmp/rd-master.wav
python tests/validate_spatial_audio_mix.py /tmp/rd-mix --master-wav /tmp/rd-master.wav
python tests/validate_rd019_world_compatibility.py --graphics --plant --evidence /tmp/rd-continue
```

Headphone and laptop-speaker listening remain pending. Compare the three footstep materials, the brief metallic ring on sheet against the deck and concrete, differentiation of equipment docking from ordinary holstering, low-frequency pump and generator audibility, and whether Aurora or the ambient beds mask nearby actions. A software mixer capture can verify channel direction, levels and successful triggers. Perceived realism, comfort and speaker response require operator listening.
