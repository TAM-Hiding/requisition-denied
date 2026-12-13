extends "res://tests/fixtures/rd024/operator_grip.gd"
## Use exactly the same Facility trials on the predecessor with --baseline.
var predecessor := false
var rig: WayfarerRig
var evidence_dir := ""

func run() -> void:
	predecessor = "--baseline" in OS.get_cmdline_user_args()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--grip-evidence="):
			evidence_dir = argument.trim_prefix("--grip-evidence=")
			RenderingServer.render_loop_enabled = false
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	grip = actor.physical_grip
	ui = facility.get_node("InteractionUI")
	rig = actor.get_node("ICF01_Wayfarer")
	if DisplayServer.get_name() == "headless":
		actor.remove_child(actor.locomotion)
		actor.locomotion.free()
		actor.locomotion = HeadlessLocomotion.new()
		actor.add_child(actor.locomotion)
	await frames(16)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.application_focused = true
	await release_pose()
	await jump_reach()
	await suspended_effort()
	await remote_hand()
	print("RD-025 grip cleanup ", JSON.stringify(report_rows))
	print("RD-025 grip cleanup: %d checks, %d failures" % [checks, failures])
	facility.queue_free()
	await frames(3)
	quit(int(failures > 0))

func photograph_pose(label: String) -> void:
	if evidence_dir.is_empty(): return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	check(picture != null and picture.save_jpg(evidence_dir.path_join(label + ".jpg"), .88) == OK,
		"Captured " + label)
	RenderingServer.render_loop_enabled = false

func release_pose() -> void:
	var rail := fixed_beam(PAD + Vector3.UP*1.58, Vector3(2.8,.12,.12))
	stand_over(rail.global_position + Vector3(-.42,-1.58,.54))
	await frames(45)
	var point := rail.to_global(Vector3(-.42,0,.06))
	check(start_grip(point), "Hold G on the front face of a structural rail")
	if not grip.active: return
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	await frames(25)
	var worst_gap := 0.0
	var min_alignment := 1.0
	var contact_normal := rail.global_basis.z
	for limb in rig.limbs:
		var hand: Node3D = limb.hand
		var contact: Node3D = hand.get_node("PrimaryGrip")
		worst_gap = maxf(worst_gap, contact.global_position.distance_to(grip.hand_point(limb.side)))
		# The hand mesh back plate is on +Z, the palm on -Z.
		min_alignment = minf(min_alignment, hand.global_basis.z.dot(contact_normal))
	await photograph_pose("gripped")
	if not evidence_dir.is_empty(): check(grip.active, "Capturing the live viewport retained both hands")
	key_tap(KEY_PRINT)
	check(grip.active, "Print Screen alone retains the grip")
	ui._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var focus_released: bool = not grip.active
	ui._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(focus_released, "Application focus loss releases both hands")
	check(start_grip(point), "Grasp the same rail after focus restoration")
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	await frames(25)
	key_tap(KEY_ESCAPE)
	await frames(90)
	await photograph_pose("released")
	var twist := 0.0
	for limb in rig.limbs:
		var shoulder: Node3D = limb.shoulder
		var forearm: Node3D = limb.forearm
		twist = maxf(twist,absf(shoulder.rotation.y))
		twist = maxf(twist,maxf(absf(forearm.rotation.y),absf(forearm.rotation.z)))
	report_rows.rail = {"max_grip_gap_m":worst_gap, "minimum_palm_alignment":min_alignment,
		"post_release_joint_twist_deg":rad_to_deg(twist), "focus_loss_released":focus_released}
	if not predecessor:
		check(min_alignment > .95, "Both palms face into the actual contact surface")
		check(worst_gap < .03, "Both palms meet the rail within 30 mm")
		check(twist < .018, "Both released arms return to within one degree of their idle roll/yaw")
	rail.queue_free()
	await park_actor()

func jump_reach() -> void:
	var rail := fixed_beam(PAD + Vector3.UP * 2.32, Vector3(2.8,.12,.12))
	stand_over(rail.global_position + Vector3(0,-2.32,.39))
	await frames(20)
	var initial_y := actor.global_position.y
	check(actor.is_on_floor() and actor.locomotion.request_jump(), "Jump from the hall floor")
	await frames(9)
	var face := rail.to_global(Vector3(0,-.018,.06))
	actor.view_camera.third_person = false
	actor.view_camera.restore_view()
	actor.camera.look_at(face)
	var hit := actor.target_hit(false)
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	check(not actor.is_on_floor() and start_grip(face), "Catch an elevated rail during a normal jump")
	if grip.active:
		await frames(18)
		var highest_gap := 0.0
		var min_dot := 1.0
		for limb in rig.limbs:
			var hand: Node3D = limb.hand
			var marker: Node3D = hand.get_node("PrimaryGrip")
			highest_gap = maxf(highest_gap, marker.global_position.distance_to(grip.hand_point(limb.side)))
			min_dot = minf(min_dot, hand.global_basis.z.dot(normal))
		report_rows.jump = {"feet_rise_m":actor.global_position.y - initial_y,
			"max_palm_gap_m":highest_gap, "minimum_palm_alignment":min_dot, "grip_remained":grip.active}
		if not predecessor:
			check(highest_gap < .03, "Raised palms reach within 30 mm of the caught rail")
			check(grip.active and min_dot > .95, "Raised palms face the contacted surface")
		key_tap(KEY_ESCAPE)
	rail.queue_free()
	await park_actor()

func suspended_effort() -> void:
	var bar := new_stock("Swing trial beam", Vector3(3,.16,.18), 160, PAD+Vector3.UP*.09)
	await frames(15)
	if not await mount_hook(bar, Vector3.UP*.08): return
	crane.adjust_hook_steps(1.15/crane.hoist_step, false)
	await frames(190)
	var point := bar.to_global(Vector3(.18,.02,.09))
	stand_over(Vector3(point.x, hall.global_position.y, point.z+.52))
	await frames(8)
	check(start_grip(point), "Grip a real crane-suspended 160 kg beam")
	if not grip.active: return
	crane.adjust_hook_steps(1.65/crane.hoist_step,false)
	await frames(220)
	check(grip.active and not actor.is_on_floor(), "Hoist lifts the operator clear of the floor")
	if not grip.active: return
	var initial := actor.global_position
	var load_initial := bar.global_position
	var prior_force: Vector3 = grip.force_n
	var peak_force := 0.0
	var first_force_delta := 0.0
	var actor_excursion := 0.0
	var load_excursion := 0.0
	var thigh_min := INF
	var thigh_max := -INF
	var knee_min := INF
	var knee_max := -INF
	for cycle in 4:
		var action := "move_forward" if cycle % 2 == 0 else "move_back"
		Input.action_press(action)
		for tick in 24:
			await physics_frame
			if cycle == 0 and tick == 0:
				first_force_delta = (grip.force_n - prior_force).slide(Vector3.UP).length()
			var thigh: Node3D = rig.limbs[0].thigh
			var shin: Node3D = rig.limbs[0].shin
			thigh_min = minf(thigh_min, thigh.rotation.x)
			thigh_max = maxf(thigh_max, thigh.rotation.x)
			knee_min = minf(knee_min, shin.rotation.x)
			knee_max = maxf(knee_max, shin.rotation.x)
			peak_force = maxf(peak_force, grip.force_n.length())
			actor_excursion = maxf(actor_excursion, absf(actor.global_position.z-initial.z))
			load_excursion = maxf(load_excursion, absf(bar.global_position.z-load_initial.z))
		Input.action_release(action)
	var velocity := actor.velocity
	var load_velocity := bar.linear_velocity
	key_tap(KEY_ESCAPE)
	report_rows.swing = {"initial_increment_n":first_force_delta, "peak_total_force_n":peak_force,
		"bound_n":actor.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS),
		"actor_excursion_m":actor_excursion, "beam_excursion_m":load_excursion,
		"hip_range_deg":rad_to_deg(thigh_max-thigh_min), "knee_range_deg":rad_to_deg(knee_max-knee_min),
		"release_velocity_jump_mps":actor.velocity.distance_to(velocity)}
	if not predecessor:
		check(first_force_delta > 300 and actor_excursion > .14,
			"Alternating effort exceeds the predecessor's 131 N first increment and 74 mm swing")
		check(report_rows.swing.hip_range_deg > 10 and report_rows.swing.knee_range_deg > 10,
			"Knees and hips pump with the four alternating inputs")
	check(peak_force <= float(report_rows.swing.bound_n) + .01 and actor_excursion > .02 and load_excursion > .005,
		"Bounded grip moves operator and suspended load")
	check(not grip.active and actor.velocity.distance_to(velocity) < .001 and bar.linear_velocity.distance_to(load_velocity) < .001,
		"Release preserves operator and beam momentum")
	crane.detach_load()
	bar.queue_free()
	await park_actor()

func remote_hand() -> void:
	actor.view_camera.third_person = false
	actor.view_camera.restore_view()
	var remote: CraneRemote = facility.crane_remote
	check(actor.equipment.pick_up(remote).ok, "Equip the actual OC-01 pendant")
	await frames(5)
	var hand := actor.equipment.presentation.first_person_hand
	var hand_visible := is_instance_valid(hand) and hand.is_visible_in_tree()
	var meshes := 0
	var in_frustum := 0
	if hand_visible:
		for mesh: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree() and bool(mesh.layers & actor.camera.cull_mask):
				meshes += 1
				if actor.camera.is_position_in_frustum(mesh.to_global(mesh.get_aabb().get_center())):
					in_frustum += 1
	report_rows.remote = {"hand_visible":hand_visible,"camera_visible_meshes":meshes, "mesh_centers_in_frustum":in_frustum}
	await photograph_pose("crane-remote")
	if not predecessor: check(hand_visible and in_frustum > 3, "Camera can draw the equipped pendant hand and sleeve")
