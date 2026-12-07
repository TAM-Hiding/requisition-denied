# Aurora's opportunity and attention settings

**Normal** keeps the existing 43-second minimum interval. After a spontaneous remark the next opening falls between 43 and 54 seconds, down from 43–72. A remark about idle Otis, equipment investigation, a stationary cart or an opened compartment also spaces further ambient commentary by roughly 112–163 seconds. Reaching either opening simply lets a new witnessed event compete for attention.

With the default 55% opportunity slider, routine observations have a 55% chance of passing the attention roll, moderate events 65.8% and major events 86.5%. Major events include witnessed crane disturbances, completed service, overturned chassis, sheared fasteners and newly anchored assemblies. A repeated installation normally has a 90-second topic cooldown. A repair or failure uses 60 seconds, and habitual scenery uses 180 seconds. A rapid stream of similar events can strengthen memory without opening a dialogue opportunity. After two consecutive contextual remarks, the next eligible event can pass silently. A long quiet stretch resets that streak.

Quiet multiplies Normal’s minimum intervals by 1.45 and its attention probability by 0.72. Talkative multiplies intervals by 0.72 and closes 55% of the remaining gap to full attention. An explicit zero opportunity setting still selects silence. Direct commands keep their separate acknowledgement path.

## Reading F3

- **Sensed / seen** counts source samples and direct optical observations. The receiver samples at most three commissioned carts per pass and can try the control cluster and nearest wheel separately. A sound behind an obstruction supplies an unidentified auditory event. It cannot establish which component failed.
- **Eligible** counts fresh, relevant opportunities near Otis while contextual output is enabled. Cooldown, attention and busy are decisions made before dispatch. The recorded session counters also retain heard, felt, habituated, out-of-range and preemption totals.
- **Jobs / outcome** distinguish inference submission from silence, malformed output, unsupported facts, repetition and expired evidence. Completed service and end-stop disturbance can be recalled for up to 27 seconds after direct observation in the same room. Subsequent service or impact on that crane supersedes the prior observation immediately. Ongoing vehicle or crane motion keeps its 12-second limit and physical state/visibility check. A timed-out job can also have stale evidence, so output totals need not sum to the submitted count.
- **Speech** shows accepted generated lines and authored fallbacks separately from successful positional playback. Subtitles with a missing speaker are still possible. The operator preview leaves ordinary cooldowns, world memory and playback totals untouched.
- Rejected wording leaves a short retry window. For a major event seen directly, two rejected candidates of that category, or a significant event following 90 seconds without a contextual remark, can earn a historically appropriate fallback. A valid model decision to remain silent is respected. Missing or timed-out models use a short retry backoff. No rejected text enters factual memory.

## Curiosity and recall

A previously unseen moving cart, or a cart whose motion was last witnessed over 90 seconds ago, can draw Aurora into a brief inspection through her existing flight controller. She updates her target from visible control-cluster or wheel positions for up to nine seconds, then can observe the last position or turn elsewhere. A new cart inspection has a 35-second minimum separation. Wait, active contact recovery, higher-priority concerns and a distant Otis during Follow take precedence.

Recollection uses the existing per-world store of 16 witnessed category/entity/room entries, each retained for up to one simulated hour. Observing a repair at one crane and a later disturbance there gives Aurora evidence for acknowledging both. Recalling an overturned chassis as upright requires seeing that same chassis again and verifying the sampled wheel mounts agree. Continue keeps the history and residual topic/ambient spacing. A new Facility clears it. The language worker cannot steer the probe or edit these records.

The cadence regression exercises each frequency, meaningful silence, bounded rejection fallback, restored spacing, crane supersession and a real wheeled assembly's changing orientation and investigation target. It is a deterministic boundary test. The independent sessions measure end-to-end opportunities, generated responses and audible playback.
