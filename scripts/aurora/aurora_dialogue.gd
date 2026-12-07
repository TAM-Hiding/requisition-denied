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
	"vehicle_overturned": ["That wheel arrangement", "looked more promising upright.", "may merit a second look."],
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

static func fallback(event: Dictionary, rng: RandomNumberGenerator) -> String:
	var options: Array = PATTERNS.get(event.get("category", ""), [])
	if options.is_empty():
		return ""
	return "%s %s" % [options[0], options[rng.randi_range(1, options.size() - 1)]]

static func words(line: String) -> PackedStringArray:
	var normalized := ""
	for character in line.to_lower():
		normalized += character if character >= "a" and character <= "z" else " "
	return normalized.split(" ", false)

static func repeats(line: String, recent: Array) -> bool:
	var tokens := words(line)
	var unique := {}
	for token in tokens:
		unique[token] = true
	for item: Dictionary in recent:
		var other := words(item.text)
		if other == tokens:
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

# The model can describe or opine on a witnessed effect. Concealed failure
# modes and protected setting information never constitute supported evidence.
static func grounded(line: String, event: Dictionary) -> bool:
	var tokens := words(line)
	for word in ["earth", "planet", "orbital", "orbit", "stargazer", "spaceship", "spacecraft", "asteroid",
			"oxygen", "hydraulic", "hydraulics", "leak", "leaking", "overheated", "overheating", "fuse",
			"shorted", "fracture", "fractured", "bearing", "bearings", "voltage", "amperage", "overloaded",
			"contents", "classified", "mission", "secret", "undamaged", "unharmed", "diagnostic"]:
		if word in tokens:
			return false
	var kind: String = event.category
	for word in ["broken", "broke", "sheared", "snapped"]:
		if word in tokens and kind != "fastener_broken":
			return false
	for word in ["fixed", "repaired", "repair", "restored"]:
		if word in tokens and kind != "maintenance_complete":
			return false
	# Numbers, unlike general observations, require explicit measurement.
	for c in line:
		if c >= "0" and c <= "9":
			return false
	return true
