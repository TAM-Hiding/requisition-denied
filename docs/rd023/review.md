# Independent review

I verified that all 1,071 tracked files in the RD-022C baseline checkout matched Git commit `856d868a0fdc3bf1aab37b669e5750e2e8c6362b`. PR #27 was an open draft against the RD-021 branch. PR #26 was an open draft against RD-020. I ran the unchanged consolidated suite with Godot 4.7.2 and private user data. All **10,156** checks passed, including 5,017 engine checks, 4,454 seeded persistence checks, 42 earlier-save gameplay checks and 643 cross-process checks. The script exited successfully.

## Findings and retests

| Finding | Correction and evidence |
| --- | --- |
| A generic scene node between Aurora and the spatial player broke position inheritance. | The cognition node now carries a 3D transform. In a running Facility, the playing source matched the probe position before and after moving the probe. Speech went through the Dialogue bus. |
| The prompt retained the oldest four recent lines. The Godot validator also imposed a shorter character limit than the native worker. | The prompt now receives the newest four lines. Both validators enforce 155 characters and 25 words. The game rechecks identity and availability before presentation. |
| A sideways control cluster could misclassify an upright custom chassis. | The tip classifier now requires agreement among sampled wheel mount orientations. A mixed or sideways control layout alone cannot establish an overturn. |
| A model could describe a previously overturned vehicle or moving crane after its observed state had changed. | The game rechecks current state and optical visibility for observations about ongoing vehicle motion, crane operation and inactivity. |
| A small-model trial inferred an outcome of an unseen disturbance. | Ear-only observations now use authored uncertainty or silence. The engine never sends hidden fault details or container contents. |
| A killed wrapper could leave native inference consuming CPU. | The worker binds its native child's lifetime to the parent. I terminated the wrapper and, in a separate trial, abruptly terminated the whole game during real inference. Native computation stopped in both cases and no late reply appeared. |

## Independent boundary checks

In a real Hall scene, I ran 15 checks first with Flite SLT and again with the provisional LJSpeech voice. Both runs passed all 15. Wait took effect while speech was pending. One matching subtitle arrived as the audio started. Disabling subtitles left the voice active, and disabling voice stopped playback. A Facility capture validated during an actual scheduled inference. Restore cleared the request, preserved valid memories and dropped an unresolvable entity. Invalid memory age was rejected. A second, newly constructed Facility began with empty cognition. A separate missing-voice trial delivered the appropriate subtitle.

A simulated abandoned session initially exposed a Godot error when checking a non-child PID. On Linux, the corrected cleanup uses the process directory. On the next launch it removed the departed owner’s receipts, preserved a live process’s receipt and left an unrelated file in a mixed directory untouched.

Five concurrent requests for the same text and voice produced one mono 16 kHz WAV lasting 3.185 s. Four requests reused that file. Clearing the cache removed the generated WAV and preserved an unrelated text file.

## Model judgment

I exercised an early 0.6B prompt with four additional inputs, outside the model owner's comparison set. The overturned-carrier result awkwardly restated the physical facts. A closed locker elicited an unnecessary third-person report. A metallic sound heard behind a panel elicited the unsupported conclusion “No harm found.” The repeated-crane case returned a silent decision with nonempty speech, which the validator rejected. These were CPU-only one-thread trials at 5.4–7.0 s for the three accepted responses. This sample motivated the deterministic restriction on hearing-only comments. The shipping comparative run uses the final prompt and profiles.

The spatial and persistence checks measure game behavior. The recordings and interactive test on the operator’s machine remain the basis for assessing timbre, humor and whether the frequency feels right.

## Independent check of the evidence vocabulary

I recovered the actual line and sensor payload from the no-egress film’s game log and passed them through the final Godot guard. The guard accepted “At least the bolt sits where it should, but I’d like to see how the wheel fits into the assembly.” The sensor had witnessed a seated Uni-Bolt and a wheel delivery, which explains why both subjects were available in that context.

I separately supplied 20 previously unused lines directly to the guard. I labeled the lines before running it. This deliberately difficult set checks the filter independently of the model and scheduler. [All 20 challenges and the captured film input](review-grounding.json)

| Input group | Initial vocabulary check | Final guard |
| --- | --- | --- |
| Eight grounded descriptions or opinions | Five accepted. Harmless phrasing such as “A tidy joint” was excluded. | All eight accepted, including the fixed support and parted fastener. |
| Seven unsupported details | All seven rejected. | All seven rejected, including a torque absent from the evidence, an oil leak and an unsafe lifting rate. |
| Five contradictions or unsupported causal claims using available words | All five accepted. | All five rejected. These asserted that the started generator was not running, a sheared fastener was not broken, a tipped chassis was upright, a rising load was not rising, or a wheel delivery caused a fastener to break. |
| Original recorded remark and observation | Accepted. | Accepted. |

The final retest matched all 21 labeled outcomes. The developers knew the cases when correcting the guard, so this is regression evidence. A finite vocabulary and polarity rules can still exclude plausible original remarks and admit other unsupported relationships. The separate model comparison measures behavior on the supplied game scenarios.
