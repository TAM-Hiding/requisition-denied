extends "res://tests/fixtures/rd030a/platform.gd"
## Use the Hall kiosk, release the hardware to physics and inspect the
## resulting machine. No pilot, pose or support commands during settling.
var parts: Array[InteractableObject] = []
var bolts: Array[InstalledFastener] = []

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	var supply: ScrapSupply = world.scrap_supply
	supply.delivered.connect(func(part): parts.append(part))
	world.fastening.bolt_installed.connect(func(bolt): bolts.append(bolt))
	# Kit, legs, manipulators, drive wheels, optics.
	for spec in [[10,2,2,0,1],[11,2,0,0,1],[12,2,0,0,1],[13,4,0,0,1],[14,0,1,4,1],[0,0,3,0,3]]:
		await physics_frame
		var id: int = spec[0]
		var plan := OemPlatform.preview(id)
		panel.select_stock(supply.oem_catalog.size()+ScrapPanel.PROTOTYPES.keys().find(id))
		panel.dispense_button.pressed.emit()
		check(parts.size()==plan.size() and panel.feedback.text.begins_with("Delivered"),"Jig %d · %s" % [id,panel.feedback.text])
		if parts.is_empty(): continue
		var base := parts[0]
		check(_clear_flanges(plan),"Adjacent mounting plates do not intersect")
		var home := base.global_transform
		var expected := 0.0
		var links := 0
		for row in plan: expected += row.entry.mass
		for part in parts:
			if part.has_meta(&"oem_rig"):
				links += part.get_meta(&"oem_rig").joints.size()
		for tick in 120: await physics_frame
		var data: Dictionary = world.machines.describe(base)
		var shift := base.global_position.distance_to(home.origin)
		print("Kit %d · %d bolts · %d links · %.2f kg · idle shift %.1f mm" % [id,bolts.size(),links,data.mass_kg,shift*1000])
		check(bolts.size()==parts.size()-1 and data.roots.size()==links+1,"Real fasteners and independently moving links")
		check(data.members.size()==parts.size()+links and parts.all(func(p): return p in data.members),"All hardware connected")
		check(absf(expected-data.mass_kg)<.01,"Mass conserved across islands")
		check(not data.root.freeze and shift < .05 and home.basis.y.dot(base.global_basis.y)>.99,"Freestanding on delivery pad")
		check(data.controlled and data.oem_powered and data.owner=="Idle","Charged and available to pilot")
		check(data.roles.get(&"leg",[]).size()==spec[1] and data.roles.get(&"arm",[]).size()==spec[2],"Expected limb mix")
		check(data.wheels.size()==spec[3] and data.roles[&"camera"].size()==spec[4],"Drive and optics mix")
		if id in [0,12,13,14]:
			check(not base is MachineComponent,"Non-OEM stock carries the machine")
		if id == 14: check("Ground locomotion" in data.capabilities,"Mixed wheel and manipulator drive")
		if spec[2]: _views(data)
		check(world.fastening.remove(bolts.back()),"Ordinary tool removal")
		check(parts.back() not in world.machines.members_of(base),"Detached optic leaves the machine")
		for part in parts: part.queue_free()
		parts.clear()
		bolts.clear()
		await process_frame
	world.queue_free()
	await process_frame
	print("RD-030B Hall trials · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func _views(machine: Dictionary) -> void:
	var cameras := OemOptics.registry(machine)
	var arms: Array = machine.roles[&"arm"].duplicate()
	arms.sort_custom(func(a,b): return WorldEntities.id_for(a).naturalnocasecmp_to(WorldEntities.id_for(b)) < 0)
	for i in arms.size():
		var grip: Marker3D = arms[i].get_meta(&"oem_rig").datum
		var optic: VehicleModule = cameras[i+1] if cameras.size()>1 else cameras[1]
		var eye: Node3D = optic.get_node(OemOptics.AXIS)
		var local := eye.to_local(grip.global_position)
		var half_height := -local.z*tan(deg_to_rad(eye.get_meta(&"vfov"))*.5)
		check(absf(local.y)<half_height and absf(local.x)<half_height*16/9,"Neutral grip in optical field at 16:9")

# Each cartridge's first box is its mounting plate. These trial patterns
# use axis-aligned lands, so the transformed boxes are exact in jig space.
func _clear_flanges(plan: Array[Dictionary]) -> bool:
	var lands: Array[AABB] = []
	for i in range(1,parts.size()):
		if parts[i].module_kind == &"wheel": continue
		for child in parts[i].get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var size: Vector3 = child.shape.size
				var land: AABB = plan[i].pose * child.transform * AABB(-size*.5,size)
				for other in lands:
					if other.grow(-.0001).intersects(land): return false
				lands.append(land)
				break
	return not lands.is_empty()
