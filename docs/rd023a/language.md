# Aurora’s workshop dialogue

Normal play uses a fresh local model process on eligible observations. Qwen can choose silence, complete a short remark freely, or compose an opinion from a witnessed subject and a perspective. The last option uses authored fragments selected by the model. The game’s authored fallback is a separate path and never appears in the model results below.

The shared expression vocabulary distinguishes approval of a repair, curiosity about a fabrication and skepticism after a crane impact. A prior repair, impact or change of orientation becomes an eligible subject only when perception supplies the corresponding evidence about that object. A player-built lifting cage offers visible supports, joints and suspended loads as they are witnessed. Aurora has no category that tells her the builder intended to make a cage. She may express curiosity about the arrangement without identifying its purpose. The free branch retains the existing game-side evidence guard. Exact opinions require both an eligible subject and a subjective predicate. The model cannot attach a new diagnosis to that exception.

Significant authored responses use committed recent speech to avoid exact repeats, similar wording, repeated openings and two common paraphrased asides about taking notes or inspecting something again. Returning to an upright position after a witnessed tip and a crane impact after witnessed service have their own fallback perspectives. A service event establishes work at the panel. It does not establish that a hidden defect has been eliminated.

## Paired development replay

The 13 requests in [language-cases.json](language-cases.json) use real Facility vocabulary and include deliberate repetitions, quiet observations and an unseen source. They are authored test requests rather than recordings of natural player sessions. The held-out set in the [independent review](review.md) was chosen separately before tuning.

Both versions ran the same actual Qwen3-0.6B Q4_K_M GGUF, llama.cpp b6780, CPU-only, two threads, seed 23 and a 1,024-token context. Each case was a fresh process. The baseline was commit 1490965. Each revision’s native GDScript guard and repeat check classified its Python-validated output. [All raw outputs, normalized results and timings](language-results.jsonl) are available for both sides.

| Game decision | RD-023 | RD-023A |
| --- | ---: | ---: |
| Eligible generated remark | 2 | 5 |
| Model chose silence | 5 | 2 |
| Evidence guard rejected candidate | 6 | 6 |
| Invalid response or repetition | 0 | 0 |
| Median elapsed seconds | 3.965 | 4.306 |
| Range in seconds | 2.920–5.264 | 3.320–5.688 |

On the three service observations the baseline had one guard rejection and two silences. The revision had one eligible generated opinion, “That repair is worth remembering.” It also produced a malformed English continuation and the sensible “I think the crane deserves a closer look.” Both failed the game’s evidence vocabulary. The latter is a false negative. The custom support prompted “I would like another look at the arrangement.” A moving cart prompted “I might spend a little longer with the cart.” A tipped chassis prompted “The wheel arrangement seems ambitious.” The two latter lines express different attitudes without asserting wheel speed or damage.

The further crane impact generated “The overhead crane seems more interesting than reassuring.” The repeated-impact and upright-again prompts failed the guard. Five accepted remarks in this replay do not establish reliable free composition, frequent independent repair variation, or an audience preference. A quick word-bag decoding prototype produced incoherent strings; the shipped grammar constrains subjective phrases as phrases, while still permitting a free sentence. Gameplay, independent scoring, and authored or silent outcomes are reported separately.

## Independent held-out observations

The reviewer fixed 12 additional requests before tuning and ran both native versions after the prompt and decoder froze. The game accepted 0 of 12 baseline lines and 6 of 12 candidate lines. Independent assessment found each accepted opinion defensible. Four used “interesting.” A familiar chassis drew a remark where silence would have fit better. Both repair requests and a repeated impact produced rejected prose. Combined with the development run, this supports improved access to grounded opinions, with limited evidence for varied generated repair dialogue. The independent [raw results](held-out-results.jsonl) retain all rejected and silent outcomes.

Separate adversarial checks found adverb-qualified negation and unsupported past orientation could slip through the original guard. The revision rejects “The chassis is not actually moving” when the cart visibly moves and “That chassis was upright before” without evidence. It still permits “I preferred it upright” as a preference. These checks did not alter or retune the native decoder.

## Bounded resident CPU experiment

The optional development harness links against the installed b6780 libraries and uses the matching source headers. It compares the same C++ sampler, prompts, grammar and model under fresh and resident lifetimes. The harness clears attention memory and reinstantiates the sampler for every request. Each of the four texts matched exactly across the two lifetimes and passed the wire validator. The native harness uses a simpler sampling chain than the production CLI; its output is excluded from the personality scores.

| Measure | Four fresh native workers | One resident native worker |
| --- | ---: | ---: |
| Model and context startup | 1.293–2.654 s each | 1.617 s once |
| Request wall time after startup | 11.272–24.973 s | 11.336 s first, 4.472–5.182 s subsequent |
| Request CPU time | 10.38–18.99 s | 11.78 s first, 7.18–8.04 s subsequent |
| Resident memory following first request | 860–872 MiB, released on exit | 872 MiB between requests |
| CPU in a one-second between-request pause | Worker exited | 0.00 s at OS tick resolution |

The measurements ran sequentially on a shared host with concurrent verification and variable CPU contention. The observed difference in generation time cannot all be attributed to residency. A four-case run establishes that repeated initialization can be avoided and that doing so holds about 872 MiB between remarks. The game retains the per-request worker. It releases model memory between remarks, and the experiment adds no runtime listener, dependencies, saved state or gameplay settings. The sampler trial does not establish a resident gameplay frame-time improvement.

Only one private pipe request can be in flight. The development broker checks the observation ID, caps request and response size, enforces a 25-second deadline, closes input on completion and kills/reaps an unresponsive child. The harness exits after at most four requests. The Linux parent-death signal binds the compute process to the broker. It opens no socket. [Measurements and actual native replies](language-resident.json) include exit status. To repeat the trial with the installed small profile and an extracted b6780 source tree, run this command from the checkout.

```sh
python3 tools/aurora_ai/llm_resident_trial.py /path/to/llama.cpp-b6780 docs/rd023a/language-cases.json /tmp/aurora-resident.json
```
