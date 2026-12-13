extends SceneTree

var checks := 0
var failures := 0
var sounds := {}
var positions_ok := true
var spoken: Array[String] = []
var subtitles: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func hear(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D) -> void:
	if not sounds.has(cue):
		sounds[cue] = []
	sounds[cue].append(source)
	if cue in [&"bridge_motor",&"trolley_motor",&"hoist_motor",&"aurora_hover",&"chain"]:
		positions_ok = positions_ok and voice.global_position.is_equal_approx(source.global_position)

func run() -> void:
	var f := preload("res://scenes/facility.tscn").instantiate()
	f.enter_at_hall = true
	root.add_child(f)
	current_scene = f
	var crane := f.overhead_crane as BridgeCrane
	var probe := f.aurora as AuroraProbe
	var festoon := crane.geometry.festoon
	var sound := f.get_node("FacilityAudio") as FacilitySound
	sound.cue_started.connect(hear)
	var hall := crane.get_parent() as Node3D
	var obstacles: Array[AABB] = []
	for group in ["Lighting","Steelwork","Mezzanine","Shell"]:
		for mesh: MeshInstance3D in hall.get_node(group).find_children("*","MeshInstance3D",true,false):
			obstacles.append((hall.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb())
	var sweeps: Array[AABB] = []
	var depths := PackedFloat32Array()
	var lengths := PackedFloat32Array()
	for x: float in [crane.trolley.lower,0.0,crane.trolley.upper]:
		festoon.pose(x)
		var a := festoon.cable_point(0,0)
		var b := festoon.cable_point(CraneFestoon.SPANS-1,1)
		check(is_equal_approx(a.x,festoon.fixed_x) and is_equal_approx(b.x,x+CraneFestoon.TOW_OFFSET),
			"Fixed termination and tow connection coincide with cable ends through travel")
		# Check the belt's swept extent across the bridge/runway, including its width and marker tolerances.
		for i in CraneFestoon.SPANS:
			var previous := hall.to_local(festoon.to_global(festoon.cable_point(i,0)))
			previous.z += crane.bridge.lower-crane.bridge.position
			for j in range(1,CraneFestoon.LINKS+1):
				var point := hall.to_local(festoon.to_global(festoon.cable_point(i,float(j)/CraneFestoon.LINKS)))
				point.z += crane.bridge.lower-crane.bridge.position
				var segment := AABB(previous,Vector3.ZERO).expand(point).grow(0.055)
				segment.size.z += crane.bridge.upper-crane.bridge.lower
				sweeps.append(segment)
				previous = point
		var depth := a.y - festoon.cable_point(0,0.5).y
		depths.append(depth)
		var length := 0.0
		var last := a
		for i in CraneFestoon.LINKS:
			var p := festoon.cable_point(0,(i+1.0)/CraneFestoon.LINKS)
			length += last.distance_to(p)
			last = p
		lengths.append(length)
		check(absf(length-festoon.cable_length) < 0.018,"Arc sampled into visible segments preserves its cut length")
		for i in range(1,CraneFestoon.SPANS):
			check(festoon.cable_point(i-1,1).is_equal_approx(festoon.cable_point(i,0)),
				"Adjacent loops meet on the same saddle")
	check(depths[0] > depths[1] and depths[1] > depths[2] and depths[2] > 0.10,"Loops open in span and rise through trolley travel")
	check(festoon.find_children("*","CollisionObject3D",true,false).is_empty() and festoon.find_children("*","Joint3D",true,false).is_empty(),
		"Festoon has no mass, colliders or suspension joints")
	var clear := true
	for obstacle in obstacles:
		for swept in sweeps:
			if swept.intersects(obstacle):
				clear = false
				break
	check(clear,"Entire swept power cable clears the hall shell, lighting, steelwork and mezzanine")
	print("Festoon rendered span lengths ", lengths, " m, midspan drops ", depths, " m")
	festoon.pose(crane.trolley.position)
	while not f.world_ready:
		await physics_frame
	await frames(20)
	crane.set_controls(1.0,1.0,false)
	crane.adjust_hook_steps(6,false)
	await frames(40)
	check(festoon.sway.length() > 0.004 and festoon.sway.length() <= 0.13,"Horizontal acceleration displaces the cable between supports")
	await frames(55)
	crane.clear_controls()
	await frames(240)
	check(festoon.sway.length() < 0.001,"Cable settles after braking")
	var anchors := crane.geometry.component_anchors
	for k: String in ["bridge_motor","trolley_motor","hoist_motor","motor_start","motor_stop","brake","chain","aurora_hover"]:
		check(sounds.has(StringName(k)), "Movement produces %s" % k)
	check(sounds.get(&"bridge_motor",[]).has(anchors.bridge_drive_a) and sounds.get(&"trolley_motor",[]).has(anchors.trolley_drive_a)
		and sounds.get(&"hoist_motor",[]).has(anchors.hoist_motor) and sounds.get(&"chain",[]).has(crane.hook),
		"All three motors and the hook chain have distinct physical sources")
	check(sounds.get(&"aurora_hover",[]).has(probe),"Hover follows the probe")
	probe.command(&"wait_here")
	await frames(210)
	probe.displaced(Vector3.RIGHT,probe.global_position-Vector3.RIGHT*0.2,1.0)
	probe.optic_shake_at = probe.age + 0.05
	await frames(14)
	check(sounds.get(&"aurora_correct",[]).has(probe) and sounds.get(&"optic",[]).has(probe.chassis.optic),
		"Stabilization and an optical gimbal reaction have their own local cues")
	check(positions_ok,"Positional voices start at their respective live machinery and probe transforms")
	probe.presentation.speech_requested.connect(func(source: Node3D, context: StringName, line: String):
		if source == probe and context == &"return":
			spoken.append(line))
	probe.transmission.connect(func(line: String): subtitles.append(line))
	probe.speech_at = probe.age + 10.0
	probe.speak("return")
	check(subtitles.is_empty() and spoken.is_empty(), "Cooldown also silences the optional speech consumer")
	probe.actor.global_position = probe.global_position + Vector3.LEFT*1.5
	probe.speech_at = 0
	probe.speak("return")
	check(subtitles.size() == 1 and spoken.is_empty(),"Subtitle is immediate while optional speech dispatch is deferred")
	await process_frame
	await process_frame
	check(subtitles == spoken and spoken.size() == 1,"Optional consumer gets one copy of the selected authored line")
	f.queue_free()
	await process_frame
	print("RD-020A festoon and presentation: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
