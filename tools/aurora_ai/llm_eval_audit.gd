extends SceneTree
## Replays deterministic filters separately from the human grounding judgment.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("Expected Facility cases JSON and model results JSONL paths.")
		quit(1)
		return
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var by_name := {}
	for sample: Dictionary in cases:
		by_name[sample.case] = sample.request
	var lines := FileAccess.get_file_as_string(args[1]).split("\n", false)
	for line: String in lines:
		var row: Dictionary = JSON.parse_string(line)
		var request: Dictionary = by_name[row.case]
		var response: Dictionary = row.get("output", {})
		var decision := "worker rejected"
		if AuroraDialogue.valid_response(response, request.observation_id):
			if not response.speak:
				decision = "model silent"
			elif not AuroraDialogue.grounded(response.dialogue, request):
				decision = "evidence guard"
			else:
				var history := []
				for utterance: String in request.recent:
					history.append({"text":utterance})
				decision = "repeated" if AuroraDialogue.repeats(response.dialogue, history) else "eligible line"
		print("LLM_AUDIT " + JSON.stringify({"case":row.case, "profile":row.profile, "decision":decision}))
	quit()
