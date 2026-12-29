extends RefCounted
## Portable documents are plain data. Only private test slots use the world's
## integrity envelope. Never choose a path using an identifier from a document.
const Plan = preload("res://scripts/builder/plan.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Checkpoint = preload("res://scripts/builder/checkpoint.gd")
const DIRECTORY := "user://builder"
const LIMIT := 4194304
const SLOT := "test.checkpoint"
static var _observed := {}

static func root() -> String:
	var path := ProjectSettings.globalize_path(DIRECTORY)
	DirAccess.make_dir_recursive_absolute(path)
	return path

static func autosave() -> String:
	return root().path_join("recovery.rdplan")

static func recent() -> String:
	var path := root().path_join("recent.txt")
	if not FileAccess.file_exists(path): return ""
	var candidate := FileAccess.get_file_as_string(path)
	if not candidate.is_absolute_path() or not FileAccess.file_exists(candidate): return ""
	return candidate

static func remember(path: String) -> void:
	var f := FileAccess.open(root().path_join("recent.txt"), FileAccess.WRITE)
	if f: f.store_string(ProjectSettings.globalize_path(path))

static func validate(doc: Dictionary) -> String:
	var issue: String = Plan.validate(doc)
	if issue.is_empty() and doc.get("type","department") not in ["department","assembly","template"]:
		return "Department · unknown document type"
	if issue.is_empty(): issue = Kit.validate(doc)
	return issue

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error":"No saved design at " + path}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > LIMIT: return {"error":"Cannot read design or it exceeds 4 MiB."}
	var text := f.get_as_text()
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary:
		return {"error":"Invalid department JSON near line %s." % (parser.get_error_line()+1)}
	var data: Dictionary = parser.data
	var issue := validate(data)
	if not issue.is_empty(): return {"error":issue}
	return data

static func read_plan(path: String) -> Dictionary:
	var full := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(full):
		var file := FileAccess.open(full,FileAccess.READ)
		if not file or file.get_length()>LIMIT: return {"error":"Cannot read design or it exceeds 4 MiB."}
		file.close()
	var start := FileAccess.get_sha256(full) if FileAccess.file_exists(full) else ""
	var data := _read(full)
	if not data.has("error"):
		if start != FileAccess.get_sha256(full): return {"error":"Design changed while reading. Open it again."}
		_observed[full] = start
	return data

static func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"

static func save(doc: Dictionary, path: String, overwrite: bool = false) -> String:
	var issue := validate(doc)
	if issue != "": return issue
	var full := ProjectSettings.globalize_path(path)
	if not full.is_absolute_path() or full.get_extension().to_lower() not in ["rdplan", "json"]:
		return "Choose an absolute .rdplan filename."
	if DirAccess.dir_exists_absolute(full): return "Choose a file, not a directory."
	var prior := _digest(full)
	if prior != "missing":
		if not overwrite: return "Already exists. Pick another filename or open that design."
		if _observed.get(full,prior) != prior and full != autosave(): return "Design changed on disk. Save As to keep both."
		if full != autosave() and _read(full).has("error"): return "Destination is not a compatible plan. Use Save As."
	var text := JSON.stringify(doc,"\t",true,true) + "\n"
	if text.to_utf8_buffer().size() > LIMIT: return "Design exceeds 4 MiB."
	var tmp := full + "." + Crypto.new().generate_random_bytes(12).hex_encode() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f: return "Cannot write in " + full.get_base_dir()
	var ok := f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if not ok or err != OK or FileAccess.get_sha256(tmp) != text.sha256_text() or _read(tmp).has("error"):
		issue = "Design failed staged write verification."
	elif OS.get_name() == "Linux":
		var preserve := prior != "missing" and not _read(full).has("error")
		var helper := ProjectSettings.globalize_path("res://packaging/linux/publish-world")
		var lock := root().path_join(full.sha256_text()+".lock")
		var status := OS.execute("flock",["-n",lock,"sh",helper,full,tmp,prior,"yes" if preserve else "no"])
		if status != 0: issue = "Write refused. Check permissions or concurrent changes."
	elif _digest(full) != prior or DirAccess.rename_absolute(tmp,full) != OK:
		issue = "File changed or unavailable. Use Save As."
	if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	if issue.is_empty(): _observed[full] = text.sha256_text()
	return issue

## Normalize the JSON number representation across a cold load.
static func revision(doc: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(doc,"",true,true)),"",true,true).sha256_text()

static func _envelope(d: Dictionary) -> String:
	if d.get("format") != "rd-builder-test" or d.get("version") != 1 or not d.get("doc") is Dictionary or not d.get("state") is Dictionary or d.state.is_empty() or d.state.has("error"):
		return "Test envelope is incomplete."
	var issue := validate(d.doc)
	if not issue.is_empty(): return issue
	if revision(d.doc) != d.get("revision"): return "Test snapshot identity mismatch."
	return Checkpoint.validate_data(d.doc,d.state)

static func slot_digest() -> String:
	return _digest(root().path_join(SLOT))

static func save_test(doc: Dictionary, state: Dictionary, expected := "") -> String:
	if state.has("error"): return str(state.error)
	var path := root().path_join(SLOT)
	var prior := _digest(path)
	if expected!="" and expected!=prior: return "Checkpoint changed in another session. Return to Edit and reload."
	var preserve := false
	if prior != "missing":
		var read := WorldSaveFile.read(path)
		preserve = read.ok and _envelope(read.data) == ""
	var data := {"format":"rd-builder-test","version":1,"doc":doc,"revision":revision(doc),"state":state}
	var issue := _envelope(data)
	if issue != "": return issue
	return WorldSaveFile.publish(path,data,prior,preserve,_envelope)

static func test(doc: Dictionary, previous: bool = false) -> Dictionary:
	var path := root().path_join(SLOT) + (".bak" if previous else "")
	var stored := WorldSaveFile.read(path)
	if not stored.ok: return {"error":"Builder test · " + str(stored.error)}
	var issue := _envelope(stored.data)
	if issue != "": return {"error":issue}
	if revision(doc) != stored.data.revision:
		return {"error":"Test belongs to %s (%s). Save this draft first, then open the test snapshot and Continue." % [stored.data.doc.name, str(stored.data.revision).left(8)]}
	return stored.data

static func snapshot(previous: bool = false) -> Dictionary:
	var stored := WorldSaveFile.read(root().path_join(SLOT) + (".bak" if previous else ""))
	if not stored.ok: return {"error":stored.error}
	var issue := _envelope(stored.data)
	return {"error":issue} if issue != "" else stored.data.doc
