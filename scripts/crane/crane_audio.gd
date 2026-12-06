class_name CraneAudio
extends RefCounted

const MOTORS := [&"bridge_motor", &"trolley_motor", &"hoist_motor"]
var _sources: Array[Node3D] = []
var _active := [false,false,false]
var _peak := Vector3.ZERO
var _refresh := 0.0
var _chain_travel := 0.0

func configure(anchors: Dictionary) -> void:
	_sources.assign([anchors.bridge_drive_a, anchors.trolley_drive_a, anchors.hoist_motor])

func tick(crane: BridgeCrane, delta: float) -> void:
	_refresh -= delta
	var amount := Vector3(absf(crane.bridge.velocity)/crane.bridge_speed,
		absf(crane.trolley.velocity)/crane.trolley_speed,absf(crane.suspension.velocity)/crane.hoist_speed)
	for i in MOTORS.size():
		var running := amount[i] > (0.009 if _active[i] else 0.022)
		if running != _active[i]:
			_active[i] = running
			if running:
				FacilitySound.play(_sources[i],&"motor_start",0.48)
			else:
				FacilitySound.play(_sources[i],&"motor_stop",0.40)
				if _peak[i] > 0.32:
					FacilitySound.play(_sources[i],&"brake",0.36 + 0.22*_peak[i])
				_peak[i] = 0.0
			FacilitySound.loop(_sources[i],MOTORS[i],0.32 + 0.68*amount[i] if running else 0.0)
		elif running and _refresh <= 0.0:
			FacilitySound.loop(_sources[i],MOTORS[i],0.32 + 0.68*amount[i])
		_peak[i] = maxf(_peak[i],amount[i])
	if _refresh <= 0.0:
		_refresh = 0.10
	_chain_travel += absf(crane.suspension.velocity) * delta
	if _chain_travel >= 0.34:
		_chain_travel = fmod(_chain_travel,0.34)
		FacilitySound.play(crane.hook,&"chain",0.31 + 0.23*amount.z)
