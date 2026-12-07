class_name WorldRecovery
extends Node
## The main thread captures live state. The writer owns its deep copy and never
## reads scene nodes. Manual saves and recovery use separate publication locks.
const SUFFIX := ".recovery"
const FIRST_RETRY_SECONDS := 5.0
const MAX_RETRY_SECONDS := 60.0

var status := ""
var capture_usec := 0
var publication_usec := 0
var _remaining := 0.0
var _interval := 0.0
var _retry := FIRST_RETRY_SECONDS
var _writer := Thread.new()
var _settings: MechanicalInteractionSettings

func _ready() -> void:
	_settings = get_parent().get_node("Otis").placement.mechanical_settings
	_settings.changed.connect(_configure)
	_configure()

func _configure() -> void:
	var prefs: Dictionary = _settings.values.recovery
	var interval := 60.0 * float(prefs.autosave_minutes) if prefs.autosave_enabled else 0.0
	if interval != _interval:
		if interval > 0:
			# Validation on the background writer must only read the recipe
			# catalog. Populate it on the main thread before any writer starts.
			WorldEntitySchema.recipes()
		_interval = interval
		_remaining = interval
		_retry = FIRST_RETRY_SECONDS
	set_process(_interval > 0 or _writer.is_started())

func _process(delta: float) -> void:
	if _writer.is_started():
		if not _writer.is_alive():
			_finish()
		return
	if not get_parent().world_ready or _interval == 0:
		return
	_remaining -= delta
	if _remaining <= 0:
		_attempt()

func _attempt() -> void:
	var facility := get_parent()
	var path: String = facility.world_save_path + SUFFIX
	var started := Time.get_ticks_usec()
	# The open descriptor identifies the generation that existed before the
	# snapshot. Atomic replacement leaves that inode available to the worker.
	var previous := FileAccess.open(path, FileAccess.READ)
	var result: Dictionary
	if previous == null and FileAccess.get_open_error() != ERR_FILE_NOT_FOUND:
		result = WorldPersistence.failure("Cannot read the previous recovery generation.")
	else:
		result = WorldPersistence.capture(facility)
	if result.ok:
		# Snapshot may contain nested arrays owned by live machinery and inventory.
		var snapshot: Dictionary = result.data.duplicate(true)
		capture_usec = Time.get_ticks_usec() - started
		var error := _writer.start(_publish.bind(path, previous, snapshot))
		if error == OK:
			status = "Writing recovery snapshot…"
			return
		result = WorldPersistence.failure(error_string(error))
	status = String(result.error)
	if result.get("retryable", false):
		_remaining = minf(_retry, _interval)
		_retry = minf(_retry * 2.0, MAX_RETRY_SECONDS)
	else:
		_remaining = _interval
		_retry = FIRST_RETRY_SECONDS
		print("Development recovery capture deferred: ", status)

static func _publish(path: String, previous: FileAccess, snapshot: Dictionary) -> Dictionary:
	var started := Time.get_ticks_usec()
	var original := "missing"
	if previous != null:
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var remaining := previous.get_length()
		while remaining > 0:
			var bytes := previous.get_buffer(mini(remaining, 65536))
			if bytes.is_empty():
				return {"issue":"Cannot read the previous recovery generation.", "elapsed":Time.get_ticks_usec()-started,
					"utc":snapshot.saved_utc, "room":snapshot.room}
			digest.update(bytes)
			remaining -= bytes.size()
		original = digest.finish().hex_encode()
		previous.close()
	var issue := WorldSaveFile.publish(path, snapshot, original, false, WorldPersistence.validate)
	return {"issue":issue, "elapsed":Time.get_ticks_usec()-started, "utc":snapshot.saved_utc, "room":snapshot.room}

func _finish() -> void:
	var result: Dictionary = _writer.wait_to_finish()
	publication_usec = result.elapsed
	_remaining = _interval
	_retry = FIRST_RETRY_SECONDS
	status = "%s UTC · %s" % [result.utc, result.room] if result.issue.is_empty() else result.issue
	print("Development recovery: %s · main capture %.2f ms · background publication %.2f ms" % [
		status, capture_usec / 1000.0, publication_usec / 1000.0])
	set_process(_interval > 0)

func _exit_tree() -> void:
	if _writer.is_started():
		_writer.wait_to_finish()
