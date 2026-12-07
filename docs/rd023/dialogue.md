# Dialogue in the Facility

Aurora's flight and decision controller still owns thrusters, destinations, gimbal tracking, contact recovery, and the four operator commands. The cognition node can produce subtitles and drive one spatial audio source. Worker output has no action interface.

## From evidence to a remark

1. A nearby observation arrives from the perception node. Each opportunity carries a bounded list of authored facts, an evidence source, an entity identity where available, a room, and a short activity inference. The game checks that this observation still belongs to the current world.
2. The scheduler checks listener range (10 m), Aurora's existing speech timer, topic cooldown, the maximum run of consecutive remarks, and the opportunity probability. There is one pending request at most and no waiting backlog. A new opportunity cannot preempt a job. Direct operator commands take priority.
3. A sound with no visible cause can produce a short authored auditory observation or silence. It cannot produce a generated diagnosis. In eligible visual and contact cases, only the observation identity, category, authored facts, activity inference and last four remarks enter the local model request. Player-supplied labels and host paths are excluded.
4. A local child process runs one bounded job. The game polls completion at most once per 40 ms. A private request and atomic result file are local to this process and Facility instance. The model consumes its input on opening. Completed, cancelled and timed-out jobs remove their files. On startup, Godot cleans abandoned receipts from terminated Linux processes while preserving concurrent instances. Disablement, pause, restore, a direct command or scene exit cancels the pending work. The model wrapper guards its own child lifetime if the game terminates.
5. Completion must carry the matching observation ID and an eligible observation. Obsolete replies, unsupported claims and repeated phrases are discarded. A model may explicitly choose silence. An unavailable or invalid model activates a 30-second retry backoff with short authored commentary in eligible categories. Other categories stay quiet.
6. With voice enabled, the selected local synthesizer or its cache supplies a mono WAV. At playback the game rechecks eligibility, starts a single AudioStreamPlayer3D on Aurora, and displays the identical subtitle when configured. The player moves with the probe, uses the Dialogue bus and applies the Facility's room attenuation. Speech steadies the optical scan slightly. If synthesis fails or exceeds the time budget, subtitles can still carry the selected line.

The default minimum interval is 43 seconds with the original random range up to 72 seconds. The default opportunity probability is 55%, topic suppression starts at 120 seconds (1.5× for movement, idle or contact and 2× for routine work), and at most two consecutive contextual remarks precede a silent opportunity. Accepted commands immediately change flight behavior. Command lines may preempt current speech and use the same voice as observations. In the default authored-only mode, original flight dialogue, immediate subtitles and the deferred speech-consumer signal retain their established ordering.

## Output and retention

The only admitted model fields are `speak` (boolean), `dialogue` (a string of up to 155 characters and 25 words), `mood` (neutral, curious, skeptical, pleased or concerned), and the matching `observation_id`. Silence requires an empty string. The worker constrains generation and validates output. Godot independently verifies the schema. The mood is reserved presentation metadata. It cannot affect world state.

The game rejects protected lore terms, numeric claims unsupported by the inputs, and several concealed fault or repair assertions. These checks address known failure modes; they do not establish that every novel sentence is accurate. The retained memory of what Aurora **said** stays separate from perception's factual records. A still-valid observation may elicit a subjective opinion.

The last 12 presented remarks and their topics are retained. Exact normalized repetition, substantial word-set overlap, and consecutive identical three-word openings suppress a new line. Topic cooldowns are saved as remaining durations. Continue restores them without replay, pending inference, unfinished synthesis or active audio. Starting a new world clears its experience. Optional worker failures leave commands and fabrication usable.

## Operator checks

Enable enhanced dialogue and the chosen installed voice under Settings → Aurora, then save the settings. F3 displays the model, availability following a request, pending work, observation context, generation and synthesis latency, suppression counts, and cache usage after the latest speech job. Position Otis near Aurora in the same room, perform a physical task, and give the probe time to observe it. Follow or Wait exercises acknowledgements immediately. Compare speech and subtitles, voice only, and subtitles only. Test a repeated event across an actual save and Continue.

Godot tests exercise malformed response fields, numeric and protected claims, repeated opening phrases, command priority, hearing-only evidence, mode fallback and world-scoped state. The separate graphical and model trials document actual worker behavior and recordings.
