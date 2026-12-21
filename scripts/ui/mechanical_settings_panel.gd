class_name MechanicalSettingsPanel
extends VBoxContainer

signal browse_requested
## CRT controls over the existing live configuration and JSON storage.
const SECTIONS := ["CONTROLS", "MECHANICS", "VISUALS", "DEVELOPMENT", "AUDIO", "AURORA"]
const INSTALLATION_LABELS := {
	"acquisition_distance_m": "Acquisition distance (m)",
	"snap_distance_m": "Snap distance (m)",
	"axis_tolerance_degrees": "Insertion-axis tolerance (°)",
	"key_rotation_tolerance_degrees": "Key alignment tolerance (°)",
	"snap_duration_seconds": "Installation duration (s)",
}
const CONTROL_LABELS := {
	"mouse_sensitivity": "Mouse sensitivity",
	"precision_rotation_sensitivity": "Precision rotation sensitivity",
	"ads_sensitivity_multiplier": "ADS sensitivity multiplier",
}
const CONTROL_REFERENCE := "WASD Move   ·   E Context   ·   Hold G Manipulate\nG Place   ·   1 Stow   ·   2–9 Belt hotkeys   ·   X Drop Uni-Bolt\nLMB Operate tool   ·   Hold RMB Aim   ·   R Removal   ·   V Grade   ·   B Refill\nMiddle mouse Rotate   ·   Wheel Adjust range   ·   Esc Exit"
const DEVELOPMENT_REFERENCE := "F3 Diagnostics\nF5 Ram drive   ·   F6 / Shift+F6 Adjust force   ·   F7 Reset\nV Cycle grade   ·   B Refill test ammunition"

var settings: MechanicalInteractionSettings
var scrap_supply: ScrapSupply
var show_scrap_cleanup := true
var lighting_choice := OptionButton.new()
var aurora_profile := OptionButton.new()
var aurora_frequency := OptionButton.new()
var aurora_voice := OptionButton.new()
var steering_choice := OptionButton.new()
var removal_choice := OptionButton.new()
var cleanup_pending := false
var pages: Array[ScrollContainer] = []
var tabs := HBoxContainer.new()
var fields := {}
var toggles := {}
var message := Label.new()
var import_path := LineEdit.new()
var brightness_slot := VBoxContainer.new()
var section_index := 0

func _ready() -> void:
	add_theme_constant_override("separation", 7)
	add_child(tabs)
	var group := ButtonGroup.new()
	var contents := VBoxContainer.new()
	contents.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(contents)
	for title in SECTIONS:
		var index := pages.size()
		var tab := Button.new()
		tab.text = title
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.pressed.connect(show_settings.bind(index))
		tabs.add_child(tab)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		contents.add_child(scroll)
		pages.append(scroll)

	var controls := page(0)
	for key: String in CONTROL_LABELS:
		add_number(controls, "controls", key, CONTROL_LABELS[key], MechanicalInteractionSettings.CONTROL_LIMITS[key], 0.05 if key == "ads_sensitivity_multiplier" else 0.0001)
	add_number(controls, "controls", "probe_roll_sensitivity", "OP/01 roll sensitivity", MechanicalInteractionSettings.CONTROL_LIMITS.probe_roll_sensitivity, 0.05)
	add_toggle(controls, "rotation", "invert_horizontal", "Invert horizontal rotation")
	add_toggle(controls, "rotation", "invert_vertical", "Invert vertical rotation")
	var steering_row := HBoxContainer.new()
	controls.add_child(steering_row)
	var steering_label := Label.new()
	steering_label.text = "Pilot · cycle head steering"
	steering_label.size_flags_horizontal = SIZE_EXPAND_FILL
	steering_row.add_child(steering_label)
	for key in MechanicalInteractionSettings.STEERING_KEYS: steering_choice.add_item(key)
	steering_row.add_child(steering_choice)
	steering_choice.item_selected.connect(func(index: int) -> void:
		update_field("controls", "pilot_steering_key", steering_choice.get_item_text(index)))
	var removal_row := HBoxContainer.new()
	controls.add_child(removal_row)
	var removal_label := Label.new()
	removal_label.text = "Uni-Bolt Removal Behavior"
	removal_label.size_flags_horizontal = SIZE_EXPAND_FILL
	removal_row.add_child(removal_label)
	for behavior: String in MechanicalInteractionSettings.REMOVAL_OPTIONS:
		removal_choice.add_item(behavior)
	removal_row.add_child(removal_choice)
	removal_choice.item_selected.connect(func(index: int) -> void:
		update_field("controls", "removal_behavior", MechanicalInteractionSettings.REMOVAL_OPTIONS[index]))
	add_toggle(controls, "controls", "vehicle_mouse_yaw", "Steer seated vehicle with mouse")
	add_number(controls, "controls", "removal_seconds", "Timed removal (s)",
		MechanicalInteractionSettings.CONTROL_LIMITS.removal_seconds, 1.0)
	add_text(controls, CONTROL_REFERENCE)

	var mechanics := page(1)
	add_toggle(mechanics,"alignment","enabled","Allow B squaring and J mating-face assistance")
	add_number(mechanics,"alignment","capture_degrees","Squaring capture angle (°)",Vector2(1,8),0.5)
	add_number(mechanics,"alignment","strength","Alignment response",Vector2(0.1,2.0),0.1)
	for key: String in INSTALLATION_LABELS:
		add_number(mechanics, "installation", key, INSTALLATION_LABELS[key],
			MechanicalInteractionSettings.LIMITS[key], 1.0 if key.ends_with("_degrees") else 0.01)

	var visuals := page(2)
	var lighting_row := HBoxContainer.new()
	visuals.add_child(lighting_row)
	var lighting_label := Label.new()
	lighting_label.text = "Facility lighting"
	lighting_label.size_flags_horizontal = SIZE_EXPAND_FILL
	lighting_row.add_child(lighting_label)
	for title: String in FacilityLighting.TITLES:
		lighting_choice.add_item(title)
	lighting_choice.item_selected.connect(func(index: int) -> void:
		update_field("", "lighting", FacilityLighting.MODES[index]))
	lighting_row.add_child(lighting_choice)
	add_number(visuals, "", MechanicalInteractionSettings.VISUAL_SCALE_KEY,
		"Fastener Visual Scale (%)", Vector2(75, 250), 5.0)
	add_number(visuals, "controls", "crane_shake_percent", "Crane impact vibration (%)", Vector2(0, 100), 5.0)
	visuals.add_child(brightness_slot)

	var audio_page := page(4)
	for category: String in FacilitySound.CATEGORIES:
		add_number(audio_page,"audio",category,category + " volume (%)",Vector2(0,100),1.0)
	add_button(audio_page, "SAVE AUDIO SETTINGS", save)

	build_aurora_page(page(5))
	var development := page(3)
	add_toggle(development, "recovery", "autosave_enabled", "Enable development recovery autosaves")
	add_number(development, "recovery", "autosave_minutes", "Recovery interval (minutes)", Vector2(1, 60), 1)
	add_toggle(development, "pickup", "show_clearance_diagnostics", "Pickup clearance diagnostics")
	add_toggle(development, "debug", "show_alignment_diagnostics", "Alignment diagnostics")
	add_text(development, DEVELOPMENT_REFERENCE)
	var actions := HBoxContainer.new()
	development.add_child(actions)
	add_button(actions, "SAVE", save)
	add_button(actions, "RESET DEFAULTS", reset)
	add_button(actions, "EXPORT JSON", export_snapshot)
	var import_row := HBoxContainer.new()
	development.add_child(import_row)
	import_path.placeholder_text = "Snapshot path (.json or user://…)"
	import_path.size_flags_horizontal = SIZE_EXPAND_FILL
	import_row.add_child(import_path)
	import_path.text_submitted.connect(import_snapshot)
	add_button(import_row, "BROWSE", func() -> void: browse_requested.emit())
	add_button(import_row, "IMPORT JSON", func() -> void: import_snapshot(import_path.text))

	if show_scrap_cleanup:
		var cleanup_row := HBoxContainer.new()
		development.add_child(cleanup_row)
		add_button(cleanup_row, "CLEAR LOOSE SCRAP", request_cleanup)
		add_button(cleanup_row, "CANCEL CLEANUP", cancel_cleanup)

	message.add_theme_font_size_override("font_size", 17)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(message)
	message.text = "Changes apply live. Save settings to keep them after restart."
	settings.changed.connect(refresh)
	refresh()
	show_settings(0)

func build_aurora_page(parent: Container) -> void:
	add_toggle(parent, "aurora", "enhanced", "Generate contextual remarks with a local language model")
	add_toggle(parent, "aurora", "voice", "Speak Aurora’s remarks")
	add_toggle(parent, "aurora", "subtitles", "Show Aurora subtitles")
	add_aurora_choice(parent, aurora_frequency, "Dialogue frequency", "frequency",
		MechanicalInteractionSettings.AURORA_FREQUENCIES, ["Quiet", "Normal", "Talkative"])
	add_aurora_choice(parent, aurora_profile, "Local model profile", "profile",
		MechanicalInteractionSettings.AURORA_PROFILES, ["Small · 0.6B", "Medium · 1.7B"])
	add_aurora_choice(parent, aurora_voice, "Speaking voice", "voice_profile",
		MechanicalInteractionSettings.AURORA_VOICES, ["Sarah · US (Kokoro)", "LJSpeech · US", "Cori · UK", "Kristin · US", "SLT · compact"])
	if show_scrap_cleanup and OS.is_debug_build():
		add_button(parent, "AUDITION SELECTED VOICE", audition_aurora)
	var advanced := VBoxContainer.new()
	var expand := CheckButton.new()
	expand.text = "Advanced dialogue timing"
	parent.add_child(expand)
	parent.add_child(advanced)
	advanced.hide()
	expand.toggled.connect(advanced.set_visible)
	var labels := {
		"minimum_interval": "Minimum time between remarks (s)",
		"opportunity_percent": "Chance to consider an observation (%)",
		"topic_cooldown": "Time before revisiting a topic (s)",
		"max_consecutive": "Remarks before a quiet interval",
	}
	for key: String in labels:
		add_number(advanced, "aurora", key, labels[key], MechanicalInteractionSettings.AURORA_LIMITS[key], 1)
	add_text(parent, "Voice also works with authored dialogue. The playtest guide lists the optional downloads.")
	if show_scrap_cleanup:
		add_button(parent, "SAVE AURORA SETTINGS", save)
		add_button(parent, "CLEAR GENERATED VOICE CACHE", func() -> void:
			var probe: AuroraProbe = get_tree().current_scene.get("aurora")
			if is_instance_valid(probe) and is_instance_valid(probe.get("cognition")):
				if probe.get("cognition").clear_voice_cache():
					message.text = "Requested voice cache cleanup."
				else:
					message.text = "Voice worker busy or unavailable. Try again after the current line.")

func add_aurora_choice(parent: Container, choice: OptionButton, caption: String, key: String,
		values: Array, titles: Array) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(row)
	row.add_child(label)
	row.add_child(choice)
	for title: String in titles:
		choice.add_item(title)
	choice.item_selected.connect(func(index: int) -> void: update_field("aurora", key, values[index]))

func audition_aurora() -> void:
	var probe: AuroraProbe = get_tree().current_scene.get("aurora")
	if is_instance_valid(probe) and probe.get("cognition").audition_voice():
		message.text = "Voice audition requested at Aurora’s position."
	else:
		message.text = "Voice audition unavailable. Bring Aurora nearby and wait for the current line to finish."

func page(index: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 5)
	pages[index].add_child(column)
	return column

func show_settings(index: int) -> void:
	cleanup_pending = false
	section_index = index
	for i in pages.size():
		pages[i].visible = i == index
		(tabs.get_child(i) as Button).set_pressed_no_signal(i == index)

func add_number(parent: Container, section: String, key: String, label: String, bounds: Vector2, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var text := Label.new()
	text.text = label
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(text)
	var field := SpinBox.new()
	field.min_value = snappedf(bounds.x, 0.00001)
	field.max_value = snappedf(bounds.y, 0.00001)
	field.step = step
	field.custom_minimum_size.x = 165
	row.add_child(field)
	fields[key] = [section, field]
	field.value_changed.connect(func(value: float) -> void: update_field(section, key, value))

func add_toggle(parent: Container, section: String, key: String, label: String) -> void:
	var toggle := CheckBox.new()
	toggle.text = label
	parent.add_child(toggle)
	toggles[key] = [section, toggle]
	toggle.toggled.connect(func(value: bool) -> void: update_field(section, key, value))

func add_text(parent: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func add_button(parent: Container, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	parent.add_child(button)
	button.pressed.connect(callback)

func refresh() -> void:
	aurora_frequency.select(MechanicalInteractionSettings.AURORA_FREQUENCIES.find(settings.values.aurora.frequency))
	aurora_voice.select(MechanicalInteractionSettings.AURORA_VOICES.find(settings.values.aurora.voice_profile))
	aurora_profile.select(MechanicalInteractionSettings.AURORA_PROFILES.find(settings.values.aurora.profile))
	lighting_choice.select(FacilityLighting.MODES.find(settings.values.lighting))
	steering_choice.select(MechanicalInteractionSettings.STEERING_KEYS.keys().find(settings.values.controls.pilot_steering_key))
	removal_choice.select(MechanicalInteractionSettings.REMOVAL_OPTIONS.find(settings.values.controls.removal_behavior))
	for key: String in fields:
		var entry: Array = fields[key]
		var source: Dictionary = settings.values if entry[0].is_empty() else settings.values[entry[0]]
		entry[1].set_value_no_signal(source[key])
	for key: String in toggles:
		var entry: Array = toggles[key]
		entry[1].set_pressed_no_signal(settings.values[entry[0]][key])

func update_field(section: String, key: String, value: Variant) -> void:
	var candidate := settings.values.duplicate(true)
	if section.is_empty():
		candidate[key] = value
	else:
		candidate[section][key] = value
	var issue := settings.apply(candidate)
	message.text = "Live settings updated." if issue.is_empty() else issue
	if not issue.is_empty():
		refresh()

func save() -> void:
	var issue := settings.save_file()
	message.text = "Saved for the next launch." if issue.is_empty() else issue

func reset() -> void:
	settings.reset()
	message.text = "Defaults restored. Save to keep them after restart."

func export_snapshot() -> void:
	var path := settings.export_snapshot()
	if not path.is_empty():
		import_path.text = path
	message.text = "Exported to " + path if not path.is_empty() else "Could not write snapshot."

func import_snapshot(path: String) -> void:
	import_path.text = path.strip_edges()
	var issue := settings.load_file(import_path.text)
	message.text = "Snapshot applied. Save to keep it after restart." if issue.is_empty() else issue

func request_cleanup() -> void:
	if not is_instance_valid(scrap_supply):
		return
	if not cleanup_pending:
		cleanup_pending = true
		message.text = "Press Clear Loose Scrap again to remove loose dispensed stock."
		return
	cleanup_pending = false
	message.text = "Cleared %d loose scrap parts." % scrap_supply.clear_loose()

func cancel_cleanup() -> void:
	cleanup_pending = false
	message.text = "Cleanup canceled."
