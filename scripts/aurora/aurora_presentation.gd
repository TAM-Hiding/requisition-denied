class_name AuroraPresentation
extends RefCounted
## Only receives dialogue that the existing proximity and cooldown gates selected.
## An optional speech consumer may queue synthesis in a worker or use a cache.
## Subtitles are immediate and never wait for the optional consumer.
signal subtitle(line: String)
signal speech_requested(source: Node3D, context: StringName, line: String)

var _refresh := 0.0
var _next_trim := 0.0
var _previous_recovery := 0.0
var _last_optic := -10.0

func present(source: Node3D, context: StringName, line: String, show_subtitle := true) -> void:
	if show_subtitle:
		subtitle.emit(line)
	if speech_requested.has_connections():
		_dispatch.call_deferred(weakref(source),context,line)

func _dispatch(reference: WeakRef, context: StringName, line: String) -> void:
	var source := reference.get_ref() as Node3D
	if is_instance_valid(source) and source.is_inside_tree() and not source.is_queued_for_deletion():
		speech_requested.emit(source,context,line)

func tick(probe: AuroraProbe, delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0:
		_refresh = 0.12
		var travel := clampf(probe.linear_velocity.length()/probe.max_flight_speed,0.0,1.0)
		var trim := clampf(probe.commanded_velocity.distance_to(probe.linear_velocity)/1.7,0.0,1.0)
		FacilitySound.loop(probe,&"aurora_hover",0.19 + 0.44*travel + 0.16*trim)
		var contact := probe.recover_until > _previous_recovery and probe.age < probe.recover_until
		if probe.age >= _next_trim and (contact or (trim > 0.64 and travel > 0.22)):
			FacilitySound.play(probe,&"aurora_correct",0.32 if contact else 0.22)
			_next_trim = probe.age + 2.6
		_previous_recovery = probe.recover_until
	if probe.optic_shake_at != _last_optic and probe.age >= probe.optic_shake_at:
		_last_optic = probe.optic_shake_at
		if probe.age - probe.optic_shake_at < 0.22:
			FacilitySound.play(probe.chassis.optic,&"optic",0.32)
