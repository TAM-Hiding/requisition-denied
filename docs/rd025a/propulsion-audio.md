# OP/01 propulsion audio

The flight loop now uses a −40 dB catalog gain, down from −28 dB at `efc54df`. OP/01 optics place the listener 18 mm from the motor, which made the previous setting especially loud on board. The 8 m radius and distance attenuation still give the operator a spatial cue. Machinery volume still controls propulsion. The equipment bus retains its original settings for leg taps and the pilot latch. The change affects one catalog entry and its source in the audio-bank generator.

| Pilot camera | Motor distance | Before, stereo RMS | After, stereo RMS | Change |
| --- | ---: | ---: | ---: | ---: |
| Onboard optics | 0.018 m | −14.65 dBFS | −26.32 dBFS | −11.67 dB |
| Exterior camera | 0.334 m | −39.97 dBFS | −52.22 dBFS | −12.25 dB |

[Unnormalised stereo comparison](media/propulsion-ab.flac). Each excerpt is one second long. The order is onboard before (0.0 s), onboard after (1.3 s), exterior before (2.6 s), exterior after (3.9 s).

The real-time mixer fixture issues an OP/01, starts its pilot session and switches to the exterior camera through the C-key handler. A unity-gain recording bus isolates the live propulsion voice before it enters Machinery, so the reading excludes ambient and dialogue levels. The common 1 s measurement window begins 0.2 s into each settled recording. Differences in the captured loop phase account for small deviations from the exact 12 dB source change.

To repeat from the project root, use an imported Godot project and run:

```sh
godot --headless --audio-driver Dummy --path . --script tests/fixtures/rd025a/propulsion_audio.gd -- /tmp/op01-propulsion
```

Issue [#30](https://github.com/TAM-Hiding/requisition-denied/issues/30) records the operator report.
