class_name FacilitySound
extends Node3D
## One mixer per active Facility. Sources keep gameplay ownership; voices never
## become children of stored items or enter the persistent world graph.
signal cue_started(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D)

const CATEGORIES := ["Master","Ambience","Machinery","Movement","Equipment","Interface","Dialogue"]
const DEFAULT_LEVELS := {"Master":100,"Ambience":100,"Machinery":100,"Movement":100,"Equipment":100,"Interface":100,"Dialogue":100}
const MAX_VOICES := 32
const MAX_TRANSIENTS := 20
const CATALOG_PATH := "res://data/audio/catalog.json"

var definitions: Dictionary
var _samples := {}
var _previous := {}
var _cooldowns := {}
var _loops := {}
var _active := {}
var _random := RandomNumberGenerator.new()
var _air: Node3D
var _hum: Node3D
var _next_settle := 0.0
var _housekeeping := 0.0
var _started := false
var _operator: Node3D

static func for_source(source: Node) -> FacilitySound:
	var node := source
	while is_instance_valid(node):
		var mixer := node.get_node_or_null(^"FacilityAudio") as FacilitySound
		if mixer != null:
			return mixer
		node = node.get_parent()
	return null

static func play(source: Node3D, cue: StringName, strength := 1.0, world_position: Variant = null) -> bool:
	var mixer := for_source(source)
	if mixer == null or not mixer.get_parent().world_ready:
		return false
	return mixer._start(source,cue,strength,world_position) != null

static func loop(source: Node3D, cue: StringName, amount: float) -> void:
	var mixer := for_source(source)
	if mixer == null or not mixer.get_parent().world_ready or not is_finite(amount):
		return
	var key := _key(source,cue)
	if mixer._loops.has(key):
		mixer._loops[key].target = clampf(amount,0,1)
	elif amount > 0.001:
		mixer._start(source,cue,amount,null,true)

static func _key(source: Node3D, cue: StringName) -> String:
	return "%s/%s" % [source.get_instance_id(),cue]

static func apply_levels(levels: Dictionary) -> void:
	for bus: String in CATEGORIES:
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count-1
			AudioServer.set_bus_name(index,bus)
			AudioServer.set_bus_send(index,&"Master")
		var gain := float(levels[bus])*0.01
		AudioServer.set_bus_volume_db(index,linear_to_db(maxf(0.0001,gain)))
		AudioServer.set_bus_mute(index,gain == 0.0)

func _ready() -> void:
	definitions = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	_random.randomize()
	_operator = get_parent().get_node("Otis")
	var settings: MechanicalInteractionSettings = _operator.placement.mechanical_settings
	apply_levels(settings.values.audio)
	settings.changed.connect(_settings_changed)
	_air = _anchor("DeepVent",Vector3(7.8,6.2,28.1))
	_hum = _anchor("ServiceFeed",Vector3(-5.75,2.4,-3.6))
	_next_settle = _random.randf_range(28,65)

func _settings_changed() -> void:
	apply_levels(_operator.placement.mechanical_settings.values.audio)

func _anchor(title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = at
	add_child(node)
	return node

func _stream(cue: StringName, take: int) -> AudioStreamWAV:
	var key := "%s/%d" % [cue,take]
	if _samples.has(key):
		return _samples[key]
	var bank := load("res://data/audio/%s.wav" % cue) as AudioStreamWAV
	if bank == null or bank.format != AudioStreamWAV.FORMAT_16_BITS or bank.stereo:
		return null
	var def: Dictionary = definitions[cue]
	var length := int(def.frames)*2
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = bank.mix_rate
	clip.data = bank.data.slice(take*length,(take+1)*length)
	if def.loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = int(def.frames)
	_samples[key] = clip
	return clip

func _start(source: Node3D, cue: StringName, strength: float, at: Variant, sustained := false) -> AudioStreamPlayer3D:
	if not definitions.has(cue) or not is_finite(strength) or strength <= 0:
		return null
	var def: Dictionary = definitions[cue]
	if def.loop != sustained or _active.size() >= MAX_VOICES:
		return null
	if not sustained and _active.size()-_loops.size() >= MAX_TRANSIENTS:
		return null
	var key := _key(source,cue)
	var now := Time.get_ticks_msec()
	if now < int(_cooldowns.get(key,0)):
		return null
	var count := 0
	for entry: Dictionary in _active.values():
		if entry.cue == cue:
			count += 1
	if count >= int(def.limit):
		return null
	var variants := int(def.variants)
	var take := 0
	if variants > 1:
		var previous := int(_previous.get(cue,-1))
		take = _random.randi_range(0,variants-1) if previous < 0 else (previous+_random.randi_range(1,variants-1)) % variants
	var clip := _stream(cue,take)
	if clip == null:
		return null
	_previous[cue] = take
	if not sustained:
		_cooldowns[key] = now + roundi(float(def.cooldown)*1000)
	var voice := AudioStreamPlayer3D.new()
	voice.name = String(cue)
	voice.stream = clip
	voice.bus = def.bus
	voice.unit_size = 2.1
	voice.max_distance = float(def.radius)
	voice.attenuation_filter_cutoff_hz = 6000
	voice.pitch_scale = 1.0 if sustained else _random.randf_range(0.93,1.07)
	add_child(voice,true)
	voice.global_position = at if at is Vector3 else source.global_position
	var base_db := float(def.db) + (0.0 if sustained else _random.randf_range(-1.5,1.0))
	var id := voice.get_instance_id()
	var entry := {"voice":voice,"cue":cue,"key":key,"source":weakref(source),"base":base_db,
		"level":0.001 if sustained else clampf(strength,0.01,1.0),"target":clampf(strength,0,1),"sustained":sustained}
	_active[id] = entry
	if sustained:
		_loops[key] = entry
	else:
		voice.finished.connect(_release.bind(id),CONNECT_ONE_SHOT)
	voice.volume_db = base_db + linear_to_db(float(entry.level)) + _room_loss(voice.global_position)
	voice.play()
	cue_started.emit(cue,source,voice)
	return voice

func _room_loss(point: Vector3) -> float:
	var facility := get_parent()
	var listener_room: FacilityRoom = facility.location_at(_operator.global_position)
	var source_room: FacilityRoom = facility.location_at(point)
	return -9.0 if listener_room != null and source_room != null and listener_room != source_room else 0.0

func _release(id: int) -> void:
	if not _active.has(id):
		return
	var entry: Dictionary = _active[id]
	if entry.sustained:
		_loops.erase(entry.key)
	_active.erase(id)
	entry.voice.queue_free()

func _process(delta: float) -> void:
	if not get_parent().world_ready:
		return
	if not _started:
		_started = true
		loop(_air,&"vent_bed",0.64)
		loop(_hum,&"power_bed",0.71)
	_next_settle -= delta
	if _next_settle <= 0.0:
		play(_air,&"settle",_random.randf_range(0.40,0.65))
		_next_settle = _random.randf_range(40,90)
	_housekeeping += delta
	if _housekeeping >= 2.0:
		_housekeeping = 0
		var now := Time.get_ticks_msec()
		for key in _cooldowns.keys():
			if _cooldowns[key] <= now:
				_cooldowns.erase(key)
	for entry: Dictionary in _loops.values():
		var source: Node3D = entry.source.get_ref()
		var voice: AudioStreamPlayer3D = entry.voice
		if not is_instance_valid(source) or not source.is_inside_tree():
			_release(voice.get_instance_id())
			continue
		voice.global_position = source.global_position
		entry.level = move_toward(entry.level,entry.target,delta*3.5)
		if entry.level <= 0.001 and entry.target == 0:
			_release(voice.get_instance_id())
		else:
			voice.volume_db = entry.base + linear_to_db(maxf(0.001,entry.level)) + _room_loss(voice.global_position)
			voice.pitch_scale = lerpf(0.78,1.0,entry.level) if voice.bus == &"Machinery" else 1.0
