class_name CraneRemote
extends InteractableObject
## A paired handheld device that uses the regular equipment slot and satchel.

const SCALE := .74
var crane: BridgeCrane
var _indicator: StandardMaterial3D

func _ready() -> void:
	definition = ObjectDefinition.new()
	definition.object_id = &"RD-OC01-REMOTE"
	definition.display_name = "OC-01 crane remote"
	definition.description = "Wireless pendant paired to the hall's bridge crane. Equip it and press V inside the hall to connect."
	definition.mass_kg = 0.65
	definition.mobility = ObjectDefinition.Mobility.CARRYABLE
	definition.equipment_slots = [&"tool"]
	definition.grip = EquipmentGrip.new()
	definition.grip.pose = EquipmentGrip.Pose.CARRY
	definition.grip.center = Vector3(.043,-.009,.040)*SCALE
	definition.grip.handle_radii = Vector2(.026,.020)*SCALE

	var envelope := BoxShape3D.new()
	envelope.size = Vector3(0.125, 0.085, 0.242)*SCALE
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.position.z = -0.021*SCALE
	collider.shape = envelope
	add_child(collider)
	var profile := HeldItemProfile.new()
	profile.envelope = envelope
	profile.envelope_transform = collider.transform
	profile.anticipation_margin = 0.035
	definition.held_profile = profile

	build_visuals()
	super._ready()

func build_visuals() -> void:
	var keys := material(Color("68787a"))
	var skin := preload("res://scripts/visual/formed.gd").new()
	# Protective lips stand proud of the switch and recessed annunciator.
	skin.round_box(Vector3.ZERO,Vector3(.104,.061,.189),&"yellow",.012)
	skin.round_box(Vector3(0,0,-.002),Vector3(.106,.004,.187),&"graphite",.0016)
	skin.round_box(Vector3(0,.030,0),Vector3(.083,.007,.171),&"rubber",.003)
	for side in [-1.,1.]:
		skin.round_box(Vector3(side*.054,0,0),Vector3(.013,.071,.184),&"rubber",.006)
		skin.round_box(Vector3(side*.043,.036,-.060),Vector3(.008,.012,.066),&"machined",.003)
		for i in 4:
			skin.block(Vector3(side*.060,-.005,.012+i*.017),Vector3(.004,.046,.007),&"graphite")
		for z in [-.027,.004,.035]:
			box_part("DriveKey",Vector3(.023,.007,.019),Vector3(side*.018,.036,z),keys)
			for angle in [-.6,.6]:
				var tip := box_part("Direction",Vector3(.010,.001,.002),Vector3(side*.018+angle*.006,.040,z),material(Color("efede3")))
				tip.rotation.y = side*angle
	skin.round_box(Vector3(0,.035,-.062),Vector3(.063,.006,.029),&"machined",.002)
	skin.round_box(Vector3(0,.037,-.062),Vector3(.057,.003,.023),&"graphite",.001)
	skin.tube(Vector3(0,.033,.067),Vector3(0,.042,.067),.018,&"machined",16,.013)
	skin.tube(Vector3(.027,.008,-.090),Vector3(.027,.008,-.141),.011,&"rubber",12)
	skin.tube(Vector3(.027,.008,-.092),Vector3(.027,.008,-.105),.014,&"machined",12)
	var shell := skin.fit(self,"PendantHousing","oc01_75")
	shell.scale = Vector3.ONE*SCALE
	box_part("StopButton",Vector3(.019,.009,.016),Vector3(0,.036,.067),material(Color("bc5445")))
	_indicator = material(Color("71563c"))
	for i in 4:
		box_part("LinkIndicator",Vector3(.008,.002,.009+i*.002),Vector3(-.018+i*.012,.039,-.060-i*.001),_indicator)
	set_link_status(false)

func in_range(actor: OtisController) -> bool:
	if not is_instance_valid(crane):
		return false
	var hall := crane.get_parent() as Node3D
	if hall == null:
		return false
	var point := hall.to_local(actor.global_position)
	return absf(point.x) < float(hall.get("width")) * 0.5 and point.z >= 0.0 and point.z < float(hall.get("depth"))

func set_link_status(linked: bool) -> void:
	if _indicator == null:
		return
	_indicator.albedo_color = Color("9bd5ad") if linked else Color("88704b")
	_indicator.emission_enabled = linked
	_indicator.emission = _indicator.albedo_color

func box_part(label: String, size: Vector3, at: Vector3, surface: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size*SCALE
	part.mesh = mesh
	part.material_override = surface
	part.name = label
	part.position = at*SCALE
	add_child(part)
	return part

func material(color: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.80
	return surface
