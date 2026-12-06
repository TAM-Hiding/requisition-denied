class_name WorldSaveFile
extends RefCounted
## Linux publication uses a kernel lock. A terminated process automatically releases it.
const DURABILITY_WARNING := "Save was published but the filesystem could not confirm durability."
const LIMIT := 64 * 1024 * 1024

static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Cannot open world save." if FileAccess.file_exists(path) else "No saved world yet."}
	if file.get_length() > LIMIT:
		return {"ok": false, "error": "World save exceeds the supported size."}
	var raw := file.get_as_text()
	# Format v1 puts the pretty-printed payload between one header and one
	# closing line. Verify its exact UTF-8 bytes before decoding any numbers.
	var header_end := raw.find("\n")
	if header_end < 0 or not raw.ends_with("\n}\n"):
		return {"ok":false, "error":"Invalid or incomplete world save."}
	var parser := JSON.new()
	if parser.parse(raw) != OK or not parser.data is Dictionary:
		return {"ok":false, "error":"Invalid world JSON at line %d." % (parser.get_error_line() + 1)}
	var envelope: Dictionary = parser.data
	var payload := raw.substr(header_end + 1, raw.length() - header_end - 4)
	if not envelope.get("world") is Dictionary or not envelope.get("sha256") is String or raw.left(header_end) != header(envelope.sha256):
		return {"ok":false, "error":"Missing or malformed world integrity header."}
	if payload.sha256_text() != envelope.sha256:
		return {"ok":false, "error":"World save integrity check failed."}
	return {"ok":true, "data":envelope.world}

static func header(digest: String) -> String:
	return '{"sha256":"%s","world":' % digest

static func encode(data: Dictionary) -> String:
	var payload := JSON.stringify(data, "\t", true, true)
	return header(payload.sha256_text()) + "\n" + payload + "\n}\n"

static func publish(path: String, data: Dictionary, original: String, preserve: bool, validator: Callable) -> String:
	var dest := ProjectSettings.globalize_path(path)
	var temporary := dest + "." + Crypto.new().generate_random_bytes(12).hex_encode() + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return "Cannot create a temporary save in " + dest.get_base_dir()
	var written := file.store_string(encode(data))
	file.flush()
	var error := file.get_error()
	file.close()
	var issue := ""
	if not written or error != OK:
		issue = "Could not write complete save."
	else:
		var staged := read(temporary)
		issue = validator.call(staged.data) if staged.ok else staged.error
	if issue.is_empty():
		var output := []
		var args := PackedStringArray(["-n", "-E", "75", dest + ".lock", "sh", ProjectSettings.globalize_path("res://packaging/linux/publish-world"), dest, temporary, original, "yes" if preserve else "no"])
		var result := OS.execute("flock", args, output, true)
		if result in [73, 75]:
			issue = "Another save is in progress or changed the checkpoint. Try again."
		elif result == 74:
			issue = DURABILITY_WARNING
		elif result != 0:
			issue = "Could not publish the world save in " + dest.get_base_dir()
	for scratch in [temporary, temporary + ".previous"]:
		if FileAccess.file_exists(scratch):
			DirAccess.remove_absolute(scratch)
	return issue
