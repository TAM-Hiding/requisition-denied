extends SceneTree
const Gait := preload("res://scripts/robotics/oem_gait.gd")
var checks := 0
var failures := 0
var world: Node

func key(code: Key,pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	world.optics.pilot.route(event)

func _initialize() -> void: run.call_deferred()

func check(ok: bool,message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(message)

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for config: int in [4,6,8,10,11,12,13]:
		if OS.get_cmdline_user_args().size() and not str(config) in OS.get_cmdline_user_args(): continue
		await physics_frame
		var kit := OemPlatform.assemble(world.scrap_supply,config)
		check(kit.ok,"Gait kit %d %s" % [config,kit.error])
		if not kit.ok: continue
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		var body: RigidBody3D = machine.root
		print("config ",config," ",machine.get("mass_kg",0))
		var issue: String = world.optics.pilot.start(machine.cluster)
		preload("res://tests/fixtures/rd030b71/engineering.gd").enter(world.optics)
		check(issue.is_empty(),"Pilot %s" % issue)
		var gait: Gait = world.robotics.gait
		var base_mass := body.mass
		var charge: float = machine.charge_wh
		var advance := 0.
		var buttons := {"go":KEY_W,"back":KEY_S,"turn":KEY_R,"duck":KEY_ALT,"jump":KEY_SPACE,"side":KEY_D}
		for mode in ["stand","go","stop","back","turn","duck","rise","jump","recover","side"]:
			if mode=="recover": body.apply_central_impulse(Vector3.RIGHT*body.mass*.25)
			if buttons.has(mode): key(buttons[mode],true)
			var at := body.global_position
			var angles: Array = []
			var basis: Basis = machine.cluster.global_basis
			var peak := at.y
			var low := at.y
			var contact := 0
			var airborne := 0
			var swing := 0
			var first: VehicleModule = machine.roles[&"leg"][0]
			var rig: Dictionary = first.get_meta(&"oem_rig")
			for i in (100 if mode in ["go","back"] else 72):
				await physics_frame
				peak = maxf(peak,body.global_position.y)
				low = minf(low,body.global_position.y)
				contact += int(gait.supported>0)
				angles.append(rig.angles[1])
				swing += int(gait.supported < machine.roles[&"leg"].size())
				airborne += int(gait.status=="Insufficient ground contact" and gait.supported==0)
			if buttons.has(mode): key(buttons[mode],false)
			var travel := body.global_position-at
			var turn := basis.z.signed_angle_to(machine.cluster.global_basis.z,Vector3.UP)
			print(mode," shift ",travel," rise %.3f dip %.3f contacts %d up %.3f turn %.3f " %
				[peak-at.y,low-at.y,contact,-first.global_basis.y.y,turn],gait.status)
			check(-first.global_basis.y.y>.88,"%d upright %s" % [config,mode])
			if mode=="go":
				advance = -travel.z
				print("Swing frames ",swing)
				# A heavy frame can exceed the capacity of half the legs.
				# In that case expect a shuffling gait with persistent contact.
				if first.rated_capacity_kg*machine.roles[&"leg"].size()*.5 > machine.mass_kg:
					check(swing>5 and contact>=95,"Supported swing %d" % config)
				check(advance>.3,"Advance %d" % config)
				check(angles.max()-angles.min()>1,"Stepping %d" % config)
			if mode=="stand":
				check(contact>50 and absf(travel.y)<.08,"Stand %d" % config)
			if mode in ["stop","recover"]:
				check(body.linear_velocity.slide(Vector3.UP).length()<.10,"Settle %s %d" % [mode,config])
			if mode=="side":
				check(travel.dot(basis.x)>.1,"Strafe %d" % config)
			if mode=="jump" and config in [10,11,12]:
				check(peak-at.y>.04 and airborne>0 and gait.supported>0,"Jump and land %d" % config)
			if mode=="back": check(travel.z>.15,"Reverse %d" % config)
			if mode=="turn": check(turn<-.12,"Turn %d"%config)
			if mode=="duck" and config in [10,11,12]: check(travel.y<-.025,"Crouch %d" % config)
		check(machine.batteries[0].charge_wh < charge,"Power draw %d" % config)
		if config==6:
			# A sudden off-axis load outside the entire support hull.
			body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			body.center_of_mass = Vector3.RIGHT*1.8
			for i in 2: await physics_frame
			check(gait.status=="Balance load over feet","Off-axis load inhibits assistance")
		if config in [11,12]:
			# Known added mass at the carrier COM isolates load from balance.
			# The scrap biped instead tests Shift with its original mass.
			if config==11: body.mass = base_mass+320.
			else: key(KEY_SHIFT,true)
			for i in 90: await physics_frame
			var at := body.global_position
			var heading: Vector3 = -machine.cluster.global_basis.z
			key(KEY_W,true)
			for i in 100: await physics_frame
			key(KEY_W,false)
			var distance := (body.global_position-at).dot(heading)
			print("Loaded" if config==11 else "Boosted"," advance ",distance)
			check(machine.cluster.global_basis.y.y>.9,"Upright under effort")
			if config==11:
				check(distance>.25 and distance<advance,"Loaded advance")
			else:
				key(KEY_SHIFT,false)
				check(distance>advance,"Boosted advance")
		if config==11:
			body.mass = base_mass+1000.
			for i in 2: await physics_frame
			check(gait.status.begins_with("Overload"),"Overload inhibits assistance")
		world.optics.finish()
		await physics_frame
		await physics_frame
		check(gait.status=="Idle" and gait.supported==0,"Release %d" % config)
		for part in kit.parts: part.queue_free()
		await process_frame
	world.queue_free()
	await process_frame
	print("Ground gait: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
