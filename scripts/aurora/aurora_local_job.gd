class_name AuroraLocalJob
extends RefCounted
## One local child, one bounded result. The physics thread never waits for it.
var pid := -1
var started := 0
var response := ""
var request_file := ""
var timeout_ms := 0
var timed_out := false

func start(script: String, arguments: PackedStringArray, destination: String, deadline: int, input := "") -> bool:
	cancel()
	response = destination
	request_file = input
	started = Time.get_ticks_msec()
	timeout_ms = deadline
	timed_out = false
	var args := PackedStringArray([ProjectSettings.globalize_path(script)])
	args.append_array(arguments)
	args.append_array(["--response", response])
	pid = OS.create_process("python3", args)
	if pid <= 0:
		cancel()
		return false
	return true

func active() -> bool:
	return pid > 0

func finished() -> bool:
	if not active():
		return false
	if Time.get_ticks_msec() - started >= timeout_ms:
		timed_out = true
		return true
	return not OS.is_process_running(pid)

func take() -> Dictionary:
	var result := {}
	if not timed_out and FileAccess.file_exists(response):
		var file := FileAccess.open(response, FileAccess.READ)
		if file != null and file.get_length() <= 8192:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				result = parsed
	cancel()
	return result

func cancel() -> void:
	if active() and OS.is_process_running(pid):
		OS.kill(pid)
	pid = -1
	for path: String in [request_file, response]:
		if not path.is_empty() and FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	request_file = ""
	response = ""

## Only remove job receipts from a terminated game. Another running Facility
## can share the same Godot user directory. Unknown files and symlinks stay put.
static func clean_abandoned_jobs(base: String) -> void:
	var directory := DirAccess.open(base)
	if directory == null or not FileAccess.file_exists("/proc/self/status"):
		return
	for name in directory.get_directories():
		var fields := name.split("-")
		if fields.size() != 2 or not fields[0].is_valid_int() or not fields[1].is_valid_int() or directory.is_link(name):
			continue
		var owner := int(fields[0])
		if owner <= 0 or DirAccess.dir_exists_absolute("/proc/%d" % owner):
			continue
		var location := base.path_join(name)
		var child := DirAccess.open(location)
		if child == null:
			continue
		for receipt in child.get_files():
			if not child.is_link(receipt) and receipt.get_basename().is_valid_int() and receipt.get_extension() in ["input", "reply", "voice"]:
				child.remove(receipt)
		directory.remove(name)
