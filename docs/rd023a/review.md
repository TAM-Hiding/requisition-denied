# RD-023A independent review

## Baseline

I ran the unchanged consolidated suite in a clean, detached checkout of RD-023 with Godot 4.7.2 and isolated per-user data. It exited successfully with **10,272 checks**. The independent counts were 5,110 engine, 4,454 seeded persistence, 42 earlier-save gameplay, 643 cross-process, 19 speech-worker and four Python unit tests. The isolated profile had Flite and skipped neural LJSpeech. I then ran the exact same baseline speech-worker suite pointing at the installed LJSpeech profile. It passed 27 checks, covering the remaining eight optional checks. The unique baseline total across the two invocations was **10,280**.

## Escape from an obstructed grip

I compared the submitted placement code with RD-023 at `14909653ba3319660db2f59c338392b247561c58` using a separate headless Facility harness. I grabbed and pinned a left Stage I wheel. I then moved a 0.78 × 0.10 × 0.78 m static crossmember 0.08 m above the wheel origin, rejected a normal placement and sent Escape through the interaction UI. Both runs used the same setup.

| Result | RD-023 | RD-023A |
| --- | --- | --- |
| Normal placement permitted | No | No |
| Active grip / support owner after Escape | Both retained | Both cleared |
| Wheel after Escape | Frozen, layer 1024, mask 0 | Dynamic, layer 1, mask 1 |
| Ordinary save immediately after trial | Refused | Succeeded |

The candidate wheel moved 0.0484 m from the obstructed pose across release and the next ten physics ticks, with a sampled peak speed of 0 m/s after handoff. Gravity was disabled on this wheel to isolate the correction. This tests a staged intersection with a static member. It does not measure impact forces on every custom assembly.

Placement confirmation and cancellation formerly shared the same release-clearance veto. The candidate keeps the veto on confirmation and gives Escape an independent exit. A limited separating move can settle a shallow intersection. In deeper intersections the physical solver can subsequently wake the released body.

## Cold restoration of predecessor worlds

I generated these regression inputs in separate historical checkouts, then ran fresh candidate processes using the ordinary Continue menu. The archived documents are complete real saves, each compressed losslessly and verified before use.

| Writer | Saved world | Uncompressed SHA-256 | Candidate checks |
| --- | --- | --- | ---: |
| RD-022C | Occupied, parked custom carrier continued from the RD-022B fixture, 127 entities and 46 fasteners | `81a4cbe05fc99d5b39888ed0f9ca606f0e652134e471c16c059f5cd7f9240cd7` | 17 |
| RD-023 | Wait assignment, delivered wheel and battery, unseen mechanical noise and a seated Uni-Bolt, 53 entities and one fastener | `909abd3d7a285af1b1cb3ae89da27fd7d9d0249241ae9a7ca4a0c7e6f3ab9777` | 9 |

The historical cognition restore resolved the same wheel entity, reconstructed the fabrication inference, recognized a repeat and started without replaying the old line or inference job. The RD-022C reader restored equipment, cart topology and occupancy along the previously published route. Run `python3 tests/validate_aurora_legacy_saves.py` after importing the Godot project to repeat both trials.

In a separate 10-check trial, I saved world A during a submitted local inference and world B after recording an unrelated mechanical noise in the same user directory. I restored each file into a freshly constructed Facility. Each retained its own observation and both restored with no pending inference, pending synthesis or playing audio. This exercise covered the active-job save boundary independently of model and voice availability.

## Held-out model and grounding review

Before tuning finished I wrote 12 cases from Facility sensor vocabulary, supplied separate short dialogue histories, recorded behavioral expectations and locked the input bytes (SHA-256 `55f4bf1adbdd366a506227d70760d7dc3d074b02d8fed313d62556ad1a54d9b9`). These are schematic inputs, not gameplay recordings. Both versions ran the same local small Qwen profile and seed. Each version's Godot validator then evaluated its outputs. I read each raw line against its evidence independently of those validators. [Cases](held-out-cases.json) · [Raw responses, guard decisions and timings](held-out-results.jsonl).

| Outcome | RD-023 | RD-023A |
| --- | ---: | ---: |
| Eligible to present | 0 | 6 |
| Model returned a silent receipt | 6 | 3 |
| Guard rejected a spoken response | 6 | 3 |

One candidate silent receipt is enforced by the grammar for unidentified sound. The normal game routes that event to a separate authored uncertainty response before inference. This isolated test does not run the gameplay scheduler, fallback selection or voice playback. Under concurrent load, the initial A1 request hit the 25-second limit on both versions and A4 timed out on RD-023. I separated the versions, retried the affected requests and retained the earlier timeouts in the results.

| Cases | Independent candidate assessment |
| --- | --- |
| A1–A2, first and repeat service | The guard blocked a malformed claim of a state shift and an unwitnessed change in panel visibility. Neither case produced a usable generated repair remark. |
| A3, recurring impact | The guard blocked a malformed speculative sentence about altered crane motion. |
| A4, tipped assembly | “The wheel arrangement seems ambitious” offers a defensible opinion without assigning a cause or fault. |
| A5–A8, repeated cart travel, anchoring, rising load and repeated static chassis | Each supplied a permissible opinion. All four chose “interesting” as their assessment. The repeated, unchanged chassis would have been better left quiet. These are separate histories, so this measures cross-case writing variety rather than four consecutive utterances to a player. |
| A9–A10, cabinet and unidentified sound | Both remained silent. Nothing identified the contents or source. |
| A11, exterior inspection | A wish to spend longer with the arrangement fits the available evidence. |
| A12, repeated stock delivery | The model chose silence. |

No accepted line asserted an unsupported mechanical fact in this set. The exposure is small and six admissible lines include four weak variations. This supports better output eligibility. It does not establish reliable original repair commentary or sustained character variety.

In a separate adversarial read of the native dialogue guard I found that “not actually moving,” “not really rising” and an asserted past upright pose were wrongly admitted. The implementation now rejects all three. My eight-case retest also checked movement negation without an adverb, falling-load contradiction, unsupported maintenance denial and two legitimate opinions. All eight behaved as expected.

## Gameplay evidence

I independently summed the six final [session records](trial/sessions.json). Each version ran 200 simulated seconds of service, 185 of fabrication and 240 of exploration. Enhanced language, LJSpeech and subtitles were enabled and scheduling controls used normal values. Across 625 seconds per version, RD-023 admitted 33 relevant observations, submitted six jobs and played one generated line (0.096/min). RD-023A admitted 26, submitted ten and played two generated lines plus one authored fallback (0.288/min). The candidate generated a service assessment and an exploration remark. The shop's one audible response was the authored “One more bolt in place.” Both builds played one line within the 80-second active fabrication window, and one across the entire 185-second shop session. The larger session remains below the requested fabrication rate.

An earlier contended run missed service reactions because both model results arrived around 19 seconds into a universal 12-second evidence window. I raised this during review. Witnessed service and impact can now be recalled within 27 seconds in the same room, unless a newer service or impact intervenes. The moving-cart and lift tests retain the shorter expiry and physical condition checks. The three played lines give a measured improvement in these sessions. They are too few to estimate a durable player-wide frequency or promise varied repairs.

I inspected frames from the separate repair demonstration. It shows the service interaction, two distinct subtitle frames and the workshop continuing. The repair exhibition uses increased opportunity, reduced timing gates and staged viewpoints. It is excluded from the frequency comparison.
