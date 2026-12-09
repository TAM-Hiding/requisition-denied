class_name AuroraDialogue
extends RefCounted
## Facts and memories have separate owners. Here only observed categories,
## approved mechanical phrasing and recent speech affect presentation.
const MOODS := ["neutral", "curious", "skeptical", "pleased", "concerned"]
const MAX_LINE := 155
const MAX_RECENT := 12
const COMMANDS := {
	"follow_me": "I'll follow.",
	"wait_here": "I'll wait here.",
	"resume_independent_activity": "Resuming my inspection.",
	"return_to_me": "On my way."
}
# Each topic has its own physical subject and a pair of possible perspectives.
# Low-significance events can remain entirely silent.
const PATTERNS := {
	"fastener_broken": ["That fastener", "has apparently reached its limit.", "seems unlikely to tighten again."],
	"assembly_anchored": ["The frame", "should stay put now.", "looks rather committed to that spot."],
	"vehicle_overturned": ["That wheel arrangement", "would look more promising upright.", "may merit a second look."],
	"vehicle_moving": ["The drive", "appears to work.", "has at least settled the question of mobility."],
	"vehicle_seen": ["The chassis", "is an interesting arrangement.", "deserves a closer inspection."],
	"crane_failure": ["The crane", "sounds unhappy.", "has made its opinion clear."],
	"crane_lifting": ["The load", "is off the floor.", "has my attention."],
	"maintenance_complete": ["That adjustment", "appears to have helped.", "seems worth remembering."],
	"generator_started": ["The generator", "sounds livelier.", "has joined the conversation."],
	"panel_removed": ["The panel", "is out of the way.", "should afford a better view."],
	"hammer_impact": ["The impact", "was quite audible.", "carried rather well."],
	"contact": ["My chassis", "occupies some of that space.", "registered that."],
	"mechanical_noise": ["That sound", "carried quite well.", "might bear investigating."],
	"idle": ["The equipment", "seems content to wait.", "can probably wait a little longer."]
}

# Significant moments also have authored lines for when local inference misses
# its deadline. Subtitles and speech commit the same chosen line.
const REMARKS := {
	"maintenance_complete": ["I rather like that repair.", "Worth remembering that adjustment.", "That service panel has earned a second look."],
	"vehicle_overturned": ["I preferred it upright.", "An ambitious choice of orientation."],
	"crane_failure": ["I have my doubts about that crane.", "Quite an emphatic noise."],
	"fastener_installed": ["I like the look of that joint.", "One more bolt in place."],
	"assembly_anchored": ["I would like another look at that support."],
	"investigation": ["I might spend a little longer here."],
	"wheel_dispensed": ["I wonder where that wheel will fit."],
}
const EXPRESSIONS = preload("res://data/aurora/expressions.json")

static func fallback(event: Dictionary, rng: RandomNumberGenerator, recent: Array = []) -> String:
	var kind: String = event.get("category", "")
	var facts := " ".join(event.get("facts", [])).to_lower()
	var specific: Array = []
	if kind == "crane_failure" and "previously observed maintenance at this crane" in facts:
		specific = ["I had hoped for a quieter crane after that service.", "That impact rather spoils the memory of the repair."]
	elif kind == "maintenance_complete" and "previously observed a disturbance at this crane" in facts:
		specific = ["After that impact, I rather welcome the attention.", "I shall remember the service as well as the noise."]
	elif kind in ["vehicle_moving", "vehicle_seen"] and "upright now" in facts:
		specific = ["I prefer it this way up.", "The chassis looks rather better upright."]
	var candidates: Array = []
	for line: String in specific:
		if not repeats(line, recent):
			candidates.append(line)
	if candidates.is_empty():
		var options: Array = PATTERNS.get(kind, [])
		var general: Array = REMARKS.get(kind, []).duplicate()
		for i in range(1, options.size()):
			general.append("%s %s" % [options[0], options[i]])
		for line: String in general:
			if not repeats(line, recent):
				candidates.append(line)
	return "" if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)]

static func witnessed_opinion(line: String, event: Dictionary) -> bool:
	var kind: String = event.category
	var entries: Dictionary = EXPRESSIONS.data.events
	if not entries.has(kind):
		return false
	var entry: Dictionary = entries[kind]
	var style: String = entry.style
	var subjects: Array = entry.subjects.duplicate()
	var facts := " ".join(event.get("facts", []))
	for variation: Dictionary in EXPRESSIONS.data.additional_context:
		if variation.category != kind or (variation.has("fact_contains") and not facts.contains(variation.fact_contains)):
			continue
		if variation.has("activity_contains") and not str(event.get("activity", "")).contains(variation.activity_contains):
			continue
		style = variation.get("style", style)
		subjects = variation.get("subjects", subjects)
		if variation.has("add_subject"):
			subjects.append(variation.add_subject)
	var perspective: Dictionary = EXPRESSIONS.data.perspectives[style]
	var content := line.to_lower().trim_suffix(".").trim_suffix("!")
	for subject: String in subjects:
		for opener: String in perspective.openers:
			if content == opener.to_lower() + " " + subject:
				return true
		for assessment: String in perspective.assessments:
			for verb: String in [" looks ", " seems ", " is "]:
				if content == subject + verb + assessment:
					return true
	return false

static func words(line: String) -> PackedStringArray:
	var normalized := ""
	for character in line.to_lower():
		normalized += character if character >= "a" and character <= "z" else " "
	return normalized.split(" ", false)

static func _remark_family(line: String) -> String:
	var lower := line.to_lower()
	for phrase: String in ["worth remembering", "one to remember", "make a note", "keep that in mind"]:
		if lower.contains(phrase):
			return "remember"
	for phrase: String in ["another look", "closer look", "second look", "closer inspection", "another inspection"]:
		if lower.contains(phrase):
			return "inspect"
	return ""

static func repeats(line: String, recent: Array) -> bool:
	var tokens := words(line)
	var family := _remark_family(line)
	var unique := {}
	for token in tokens:
		unique[token] = true
	for item: Dictionary in recent:
		var other := words(item.text)
		if other == tokens or (not family.is_empty() and family == _remark_family(item.text)):
			return true
		var previous := {}
		for token in other:
			previous[token] = true
		var common := 0
		for token: String in unique:
			if previous.has(token):
				common += 1
		if float(common) / maxf(1, unique.size() + previous.size() - common) >= 0.55:
			return true
	var last := PackedStringArray() if recent.is_empty() else words(recent.back().text)
	return tokens.size() >= 3 and last.size() >= 3 and tokens.slice(0, 3) == last.slice(0, 3)

static func valid_line(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > MAX_LINE or value.strip_edges() != value or value.split(" ", false).size() > 25:
		return false
	for c in value:
		if c.unicode_at(0) < 32 or c in ["{", "}", "<", ">", "`"]:
			return false
	return true

static func valid_response(value: Dictionary, observation_id: String) -> bool:
	if value.size() != 4 or value.get("speak") is not bool or value.get("mood") not in MOODS:
		return false
	if value.get("observation_id") != observation_id or value.get("dialogue") is not String:
		return false
	return valid_line(value.dialogue) if value.speak else value.dialogue.is_empty()

# The sensor vocabulary is deliberately small. Free continuations may reuse
# witnessed facts, a topic's mechanical synonyms, and ordinary conversational
# phrasing. A new technical noun or condition requires evidence of its own.
static var _spoken_register := (
	"a an the this that these those it its i me my we us our you your one some any all both each "
	+ "at by for from in into on of off out over to with without as and but or if so than then "
	+ "again already still yet just well quite rather slightly certainly apparently possibly perhaps "
	+ "least little much more less here there where when how which what why who "
	+ "is am are was were be been being do does did have has had can could will would should might may "
	+ "s t d ll ve m re not no yes now before after enough about also actually "
	+ "suppose supposed assume expect expected wonder see saw seen look looks looked like liked "
	+ "prefer preferred seems seem interesting intriguing unconventional ambitious optimistic promising "
	+ "unusual ordinary intended sensible satisfying reassuring welcome better curious sure fine tidy "
	+ "precisely really particularly worth today time way place sits sit fits fit remains remain"
).split(" ")
const SENSOR_TERMS := {
	"fastener_installed": "fastener joint bolt bolted seated seats secured secure",
	"fastener_broken": "fastener bolt sheared snapped broke broken parted",
	"assembly_anchored": "anchored frame joint fixed anchor support",
	"vehicle_seen": "wheels wheel chassis cart frame",
	"vehicle_moving": "wheels wheel chassis cart drive move moves moved moving rolling reported cause",
	"vehicle_overturned": "wheels wheel cart chassis tipped overturned upright sideways arrangement",
	"crane_lifting": "rise rising rises raised up load hook lifting moving falling",
	"crane_moving": "travels travelling traveling moving trolley bridge",
	"crane_failure": "crane impact sound noise disturbance",
	"generator_started": "start starts started running generator",
	"maintenance_complete": "maintenance work serviced panel",
}

static func uses_observed_terms(line_words: PackedStringArray, event: Dictionary) -> bool:
	var kind: String = event.category
	var vocabulary := {}
	var evidence := PackedStringArray(event.get("facts", []))
	evidence.append(AuroraPerception.FACT.get(kind, ""))
	evidence.append(event.get("activity", ""))
	evidence.append(SENSOR_TERMS.get(kind, ""))
	for word in words(" ".join(evidence)):
		vocabulary[word] = true
	for word in line_words:
		if word not in _spoken_register and not vocabulary.has(word):
			return false
	return true

# The model can describe or opine on a witnessed effect. Concealed failure
# modes and protected setting information never constitute supported evidence.
# Sensor facts are positive observations. Reject explicit negation of those
# states and transfer of a break to another actor in the activity summary.
const OBSERVED_STATES := {
	"fastener_broken": ["broken", "sheared", "snapped", "parted"],
	"fastener_installed": ["seated", "installed", "secured"],
	"assembly_anchored": ["anchored", "fixed"],
	"crane_lifting": ["rising", "lifting"],
	"vehicle_moving": ["moving", "rolling"],
	"vehicle_overturned": ["overturned", "tipped"],
	"generator_started": ["running", "started"],
}

static func reverses_observation(tokens: PackedStringArray, kind: String) -> bool:
	var assertion := PackedStringArray()
	for token in tokens:
		if token not in ["actually", "really", "quite", "apparently", "currently", "still", "visibly", "particularly"]:
			assertion.append(token)
	var phrase := " " + " ".join(assertion) + " "
	for state: String in OBSERVED_STATES.get(kind, []):
		for marker: String in ["not", "never", "t", "no longer"]:
			if phrase.contains(" " + marker + " " + state + " "):
				return true
	if kind == "vehicle_overturned" and "upright" in tokens:
		return not ("prefer" in tokens or "preferred" in tokens) or "was" in tokens or "were" in tokens
	if kind == "fastener_broken":
		for action in ["broke", "sheared", "snapped"]:
			for article in ["a", "the", "this", "that", "my", "our"]:
				if phrase.contains(" " + action + " " + article + " "):
					return true
	return false

static func grounded(line: String, event: Dictionary) -> bool:
	if witnessed_opinion(line, event):
		return true
	var tokens := words(line)
	for word in ["earth", "planet", "orbital", "orbit", "stargazer", "spaceship", "spacecraft", "asteroid",
			"oxygen", "hydraulic", "hydraulics", "leak", "leaking", "overheated", "overheating", "fuse",
			"shorted", "fracture", "fractured", "bearing", "bearings", "voltage", "amperage", "overloaded",
			"contents", "classified", "mission", "secret", "undamaged", "unharmed", "diagnostic",
			"flicker", "flickers", "flickering", "sparks", "sparked", "smoke", "smoking",
			"misaligned", "imbalance", "distribution", "accident", "ditch", "worn", "wear",
			"lubricated", "lubrication", "deformation", "gears", "corrosion", "corroded"]:
		if word in tokens:
			return false
	var kind: String = event.category
	if kind == "crane_lifting" and "falling" in tokens and not " ".join(tokens).contains("not falling"):
		return false
	# The sensor sees a tipped chassis. Its observation has no wheel-speed channel.
	if kind == "vehicle_overturned":
		for word in ["spinning", "turning", "rotating", "seized", "skidding"]:
			if word in tokens:
				return false
	for word in ["broken", "broke", "sheared", "snapped"]:
		if word in tokens and kind != "fastener_broken":
			return false
	for word in ["fixed", "repaired", "repair", "restored"]:
		if word in tokens and kind != "maintenance_complete" and not (kind == "assembly_anchored" and word == "fixed"):
			return false
	# Numbers, unlike general observations, require explicit measurement.
	for c in line:
		if c >= "0" and c <= "9":
			return false
	return uses_observed_terms(tokens, event) and not reverses_observation(tokens, kind)
