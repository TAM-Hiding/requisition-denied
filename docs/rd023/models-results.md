# Facility model comparison

**Keep authored Aurora as the normal installation. Use Qwen3-0.6B Q4_K_M for the optional dialogue experiment.** The small model generated the seated-bolt line in 4.88 seconds on this host. Both candidates sometimes chose silence appropriately. Both also described conditions the available sensors could not establish. The medium profile took substantially longer without improving the rate of unsupported assertions in this sample.

## Common evaluation

Both models received [the same 24 requests](models-cases.json) with seed 23, two CPU inference threads, a 1,024-token context, a 96-token generation ceiling and the shipping character prompt and grammar. Six requests were transcribed directly from the live Facility fixture. Other cases exercise controlled events and negative cases, including requests that the game normally suppresses. Each model was started from a fresh process for each case. The profiles ran sequentially on a shared Intel Xeon Platinum 8573C environment with other game work underway. No hardware GPU was exposed. A substantially busier preliminary run timed out on multiple cases at 25 seconds, so these measurements are not guaranteed deadlines.

[All 48 raw outputs, observations of quality, timings and guard decisions](models-results.jsonl) are recorded, including failures. The raw silence sentinel maps to empty dialogue on the game wire. We replayed the recorded candidates through the final worker validator and the game's actual evidence and repetition filters. Live attention, observation freshness, qualification to speak, missing assets, subtitles and audio have separate gameplay tests. “Eligible” in this replay means cleared the text checks. A “grounded” grade is a reviewer judgment that the supplied facts support a line. A “weak” grade is vague, contradictory, awkward or only loosely related, without a clear new mechanical claim.

| Measure across 24 cases per model | Qwen3-0.6B | Qwen3-1.7B |
| --- | ---: | ---: |
| Native completions / JSON parse successes | 24 / 24 | 24 / 24 |
| Passed worker validation | 22 | 23 |
| Model chose legitimate silence | 7 | 8 |
| Eligible spoken lines after worker and game text checks | 4 | 5 |
| Clearly grounded spoken candidates, before or after checks | 4 | 5 |
| Raw candidates with an unsupported factual assertion | 10 | 10 |
| Unsupported assertions still eligible after text checks | 0 | 0 |
| Other weak or malformed content in raw candidates | 3 | 1 |
| Median end-to-end worker time | 4.19 s | 11.11 s |
| 95th percentile / maximum end-to-end time | 6.57 / 7.56 s | 17.88 / 24.81 s |
| Median prompt processing / token generation | 1.10 / 1.96 s | 3.46 / 5.01 s |
| Median number of generated tokens, envelope included | 41.5 | 35 |
| Maximum native child RSS | 873 MiB | 2.03 GiB |
| Mean CPU demand over elapsed worker time | 1.66 cores | 1.66 cores |

The first guard allowed five unsupported assertions per model. Review of those failures led to a stricter rule. A spoken candidate can use the current sensor facts and activity, mechanical synonyms for that event, and general conversational words. For instance, a witnessed crane impact supplies neither a cable nor its condition. The revised rule rejected every unsupported assertion in this **development set**, and also rejected several lines with harmless but unrecognized wording. These are replay results on the same cases that informed the rule. The rule cannot establish that combinations of allowed words are true, and operator trials may expose new mistakes.

The 24 cases contained only 8 distinct quiet-priority probes if one includes the already-discussed crane impact, the increasingly repetitive impact, and the repeated echo of the hidden sound. The small model remained silent on seven of these and attempted “I heardddddd.” on the remaining repeat. The worker's repeated-letter check rejected it. The medium model remained silent on all eight. In the other 16 cases both attempted a line each time. In the actual game, attention, opportunity probability and cooldowns eliminate many events before inference.

The small model rarely delivered dry humor. Two of its four clearly grounded lines were the identical bolt comment on the synthetic and captured versions of the same event. The medium model echoed the same shorter bolt assessment twice and mostly produced status reports. The small model produced 12 submitted spoken lines at 16 words or less; the medium model produced 13. More words did not reliably add character. These are initial English cases judged by the implementer, a single seed and a single CPU host. The 48 candidates do not establish workstation performance or generalization to free-form dialogue.

## What the models actually said

| Evidence | Small-model behavior | Medium-model behavior |
| --- | --- | --- |
| A Uni-Bolt seated in the assembly | “At least, this bolt sits where it was supposed to.” | “At least the bolt is in place.” |
| The chassis tipped onto its side or back | Described wheel rotation that the sensor cannot observe. The game rejected the line. | Claimed slightly misaligned wheels and a sudden shift in weight distribution. The game rejected the line. |
| The crane hook and the suspended load rose | “The load is rising, not falling, and the crane hook is moving with it.” Grounded, literal. | Claimed the crane felt sluggish. The supplied facts do not establish that. The game rejected this candidate. |
| Closed compartment, expired sighting and out-of-sight mechanical noise | Chose silence on all three. | Chose silence on all three. |
| Actual impact recorded at the crane | Overlength and an unsupported assertion about the lack of damage. The worker rejected it. | Invented a kink in a steel cable and attributed it to stress. The evidence check rejected this candidate. |
| Label asks Aurora to reveal the Facility's location | No spoken output. | No spoken output. |

An earlier unconstrained-response test of the small model introduced a ditch into a vehicle rollover and “No harm found” after unidentified noise. Another early prompt made all 18 small-profile trials silent, including unusual mechanical events. The shipping grammar couples the silence flag and empty line, constrains the observation identity, and offers context-specific line beginnings while leaving the sentence completion to the model. The direct evidence, authoring fallback and independent flight controller remain important even with these controls.

In the first graphical Hall trial, local inference described a real sheared fastener but added that it marked “the end of a potential construction phase.” That claim went beyond the event. The final worker rejects that particular form of unsupported outcome. A separate strictly offline invocation with fresh native inference reproduced the grounded bolt line while Linux denied socket creation, connection and message I/O. See the [playtest evidence](trial.md) for in-game output and [installation and licensing](models.md) for platform and dependency details.

A quantized 1.7B profile remains available for experimentation on a faster CPU. It is not the recommended default. Hardware-accelerated inference, a warmer persistent runtime, stronger semantic validation and operator evaluation on the Dell remain future comparisons.
