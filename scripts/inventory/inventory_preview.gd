class_name InventoryPreview
extends SubViewportContainer
var viewport: SubViewport
var pivot: Node3D

func _ready() -> void:
	stretch = true
	viewport = SubViewport.new()
	viewport.size = Vector2i(480, 650)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	pivot = Node3D.new()
	world.add_child(pivot)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.02, -3.3)
	camera.look_at_from_position(camera.position, Vector3(0, 0.94, 0))
	camera.fov = 38
	world.add_child(camera)
	camera.make_current()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#182529")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#b8c8cb")
	environment.environment.ambient_light_energy = 0.75
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -40, 0)
	light.light_energy = 1.7
	world.add_child(light)

func refresh(actor: OtisController) -> void:
	for child in pivot.get_children():
		pivot.remove_child(child)
		child.queue_free()
	var rig := actor.get_node("ICF01_Wayfarer") as WayfarerRig
	var core := copy_visual(rig.core, pivot)
	core.name = "PreviewChassis"
	# Inventory presents the existing neutral equipment mannequin even when
	# the live chassis is crouching, prone or midway through traversal.
	core.position = Vector3(0, 0.94, 0)
	core.rotation = Vector3.ZERO
	# Pose the visual copy from current ownership, independent of which render
	# frame last animated the live chassis.
	var item := actor.equipment.held_item()
	var holding := item != null and not actor.equipment.placing
	var gaze := clampf(actor.camera.rotation.x, -0.32, 0.38)
	var preview_head := core.get_node(rig.core.get_path_to(rig.head)) as Node3D
	preview_head.rotation = Vector3(gaze, 0, 0)
	for limb in rig.limbs:
		for joint_name in ["thigh", "shin", "foot"]:
			var joint := core.get_node(rig.core.get_path_to(limb[joint_name])) as Node3D
			joint.rotation = Vector3(0.06, 0, float(limb.side) * 0.065) if joint_name == "thigh" else Vector3(-0.13 if joint_name == "shin" else 0.05, 0, 0)
		var shoulder := core.get_node(rig.core.get_path_to(limb.shoulder)) as Node3D
		var forearm := core.get_node(rig.core.get_path_to(limb.forearm)) as Node3D
		var hand := core.get_node(rig.core.get_path_to(limb.hand)) as Node3D
		var tool_hand: bool = holding and limb.side > 0
		EquipmentGrip.pose_hand(hand, item.definition.grip if tool_hand else null)
		shoulder.rotation.x = 0.38 if tool_hand else 0.0
		shoulder.rotation.z = limb.side * (0.09 if tool_hand else 0.12)
		forearm.rotation.x = 0.83 if tool_hand else 0.31
		hand.basis = Basis(Vector3.RIGHT, clampf(gaze - shoulder.rotation.x - forearm.rotation.x, -0.70, 0.70)) \
			if tool_hand else WayfarerRig.standing_wrist(limb.side)

	if item != null and not actor.equipment.placing:
		var hand_path := rig.core.get_path_to(rig.limbs[1].hand.get_node("ToolAlignment"))
		var socket := core.get_node(hand_path) as Node3D
		var projection := Node3D.new()
		socket.add_child(projection)
		projection.name = "HeldEquipment"
		projection.basis = socket.global_basis.inverse() * pivot.global_basis * Basis(Vector3.RIGHT, gaze) * WorkshopEquipmentVisual.grip_basis(item)
		WorkshopEquipmentVisual.copy_model(item, projection, WorkshopEquipmentVisual.grip_center(item))
	var thigh := core.get_node(rig.core.get_path_to(rig.thigh_visual)) as Node3D
	WorkshopEquipmentVisual.build_thigh(thigh, actor.equipment.workshop.thigh_socket)
	var worn := Node3D.new()
	worn.name = "WornWorkshopBelt"
	core.add_child(worn)
	worn.transform = rig.belt_visual.transform
	WorkshopEquipmentVisual.build_belt(worn, actor.equipment.workshop.belt)

static func copy_visual(source: Node3D, parent: Node3D) -> Node3D:
	var node: Node3D
	if source is Label3D:
		var label := Label3D.new()
		label.text = source.text
		label.font_size = source.font_size
		label.pixel_size = source.pixel_size
		label.modulate = source.modulate
		label.outline_size = source.outline_size
		label.billboard = source.billboard
		node = label
	elif source is MeshInstance3D:
		var model := MeshInstance3D.new()
		model.mesh = source.mesh
		model.material_override = source.material_override
		node = model
	else:
		node = Node3D.new()
	node.name = source.name
	node.transform = source.transform
	if source.has_meta(&"relaxed_finger"):
		node.set_meta(&"relaxed_finger", source.get_meta(&"relaxed_finger"))
	parent.add_child(node)
	for child in source.get_children():
		if child is Node3D and not child is Camera3D and not child is CollisionObject3D and child.name != &"WornWorkshopBelt" and not child.has_meta(&"transient_held_display"):
			copy_visual(child, node)
	return node
