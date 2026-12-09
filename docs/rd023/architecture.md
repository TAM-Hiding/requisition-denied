# From workshop activity to a remark

The existing probe owns flight, stabilization, curiosity, optical tracking and commands. Its cognition child owns perception, a scheduler, the local jobs and a positional audio emitter. Workers receive a short description of an event. Their only return path into the game is a proposed line, an observation ID, a speak/silence flag and a mood drawn from a fixed set. Flight and world saves can proceed while a request is pending.

## Ownership and lifetime

| Owner | State | Lifetime |
| --- | --- | --- |
| Probe flight controller | Thrusters, stabilization, navigation target and direct assignments | Live simulation and existing world-save behavior |
| Perception | Up to 32 recent observations and 16 compact factual records | Recent context expires during play. Selected facts are validated against the restored world. |
| Scheduler | Current opportunity, suppression timers and up to 12 presented remarks | Recent topics and remaining cooldowns survive Continue. Outstanding work is discarded. |
| Language worker | Catalog facts, activity summary, recent phrasing and fixed personality | One bounded local request. No authoritative memory or game actions. |
| Voice worker and emitter | One selected speaker, derived WAVs and current playback | Bounded installation-local cache. Audio jobs and playback end with the scene. |

The perception layer never learns a fact by listening to the model's answer. A spoken opinion may enter the phrase history, where it can suppress repetition. It cannot create a machinery fault or become evidence for the next observation.

## Workers and presentation

The language worker runs a fixed local llama.cpp executable against a selected GGUF. A trusted personality file and bounded evidence make up the prompt. Grammar-constrained JSON is checked in Python and again in Godot. Additional checks cover stale observations, repeated wording and unsupported statements. The speech worker uses one chosen speaker and returns a cached or newly synthesized mono WAV. The playback node moves with Aurora, routes through the Dialogue bus and applies the Facility’s room attenuation. The subtitle uses the same line presented to the speech worker.

Direct commands take effect through the established flight interface and can interrupt a pending observation. Closing or restoring the world cancels outstanding jobs. There is no microphone, dialogue console, model-selected action, online inference service or external game-state feed in this prototype.

[Perception and retention implementation](../../scripts/aurora/aurora_perception.gd) · [Scheduler and playback](../../scripts/aurora/aurora_cognition.gd) · [Personality specification](../../tools/aurora_ai/llm_personality.txt)
