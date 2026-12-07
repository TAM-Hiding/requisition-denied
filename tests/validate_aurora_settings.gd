extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func run() -> void:
	var settings := MechanicalInteractionSettings.new()
	var legacy := settings.values.duplicate(true)
	legacy.erase("aurora")
	check(settings.apply(legacy).is_empty() and not settings.values.aurora.enhanced
		and not settings.values.aurora.voice and settings.values.aurora.subtitles, "Legacy settings retain authored subtitles")
	var existing := settings.values.duplicate(true)
	existing.aurora.erase("frequency")
	existing.aurora.minimum_interval = 81
	check(settings.apply(existing).is_empty() and settings.values.aurora.frequency == "normal"
		and settings.values.aurora.minimum_interval == 81, "RD-023 timing preferences survive frequency migration")
	var panel := MechanicalSettingsPanel.new()
	panel.settings = settings
	panel.show_scrap_cleanup = false
	root.add_child(panel)
	panel.show_settings(MechanicalSettingsPanel.SECTIONS.find("AURORA"))
	check(panel.pages[panel.section_index].visible, "Aurora settings have a visible page")
	panel.toggles.enhanced[1].button_pressed = true
	panel.toggles.voice[1].button_pressed = true
	panel.toggles.subtitles[1].button_pressed = false
	panel.aurora_profile.item_selected.emit(1)
	panel.aurora_voice.item_selected.emit(MechanicalInteractionSettings.AURORA_VOICES.find("slt"))
	panel.aurora_frequency.item_selected.emit(2)
	panel.fields.minimum_interval[1].value = 81
	check(settings.values.aurora.profile == "medium" and settings.values.aurora.enhanced
		and settings.values.aurora.voice and not settings.values.aurora.subtitles
		and settings.values.aurora.minimum_interval == 81 and settings.values.aurora.voice_profile == "slt" and settings.values.aurora.frequency == "talkative", "Settings controls apply independently")
	var path := "user://rd023-settings-%d.json" % OS.get_process_id()
	check(settings.save_file(path).is_empty(), "Save cognitive configuration")
	var restored := MechanicalInteractionSettings.new()
	check(restored.load_file(path).is_empty() and restored.values.aurora == settings.values.aurora, "Settings survive reopening")
	DirAccess.remove_absolute(path)
	for invalid in [{"frequency": "invalid"}, {"profile": "invalid"}, {"voice_profile": "invalid"}, {"minimum_interval": -1}, {"voice": 1}, {"opportunity_percent": 101},
			{"topic_cooldown": 2}, {"max_consecutive": 1.5}]:
		var bad := restored.values.duplicate(true)
		bad.aurora.merge(invalid, true)
		check(not restored.apply(bad).is_empty() and restored.values.aurora == settings.values.aurora, "Reject invalid Aurora settings atomically")
	panel.free()
	print("RD-023 Aurora settings: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
