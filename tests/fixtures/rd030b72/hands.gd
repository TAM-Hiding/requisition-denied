extends "res://tests/fixtures/rd030b7/grips.gd"
## Isolate arm selection and command ownership on the shop Mantis.
## As in the grip fixture, stage the workpieces directly at the jaws.
func tap(_view: OemOptics,code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func carry(f: Node,vc: VehicleModule) -> void:
	var view: OemOptics = f.optics
	var pilot := view.pilot
	check(pilot.start(vc).is_empty(),"Pilot Mantis")
	if not view.active(): return
	tap(view,KEY_TAB)
	# Mantis's neutral pads converge. Open the vertical separation with
	# the shoulder bearing before presenting two overlapping envelopes.
	tap(view,KEY_M)
	key(view,KEY_7)
	for i in 19: await physics_frame
	key(view,KEY_7,false)
	for i in 28: await physics_frame
	tap(view,KEY_M)
	print("Height ",pilot.gun.grip_pose().origin)
	tap(view,KEY_TAB)
	var first := pilot.arm
	var palm: Marker3D = first.get_meta(&"oem_rig").datum
	var stock := specimen(f,palm.global_transform.translated_local(Vector3.UP*.068))
	tap(view,KEY_M)
	tap(view,KEY_G)
	await physics_frame
	tap(view,KEY_M)
	check(pilot.held==stock,"Grip in first hand")
	tap(view,KEY_TAB)
	var other := pilot.arm
	var tool: FasteningTool = f.bolt_tool
	tool.global_transform = pilot.gun.grip_pose()
	tool.linear_velocity = Vector3.ZERO
	tool.angular_velocity = Vector3.ZERO
	f.fastening.sync_body_transform(tool)
	tap(view,KEY_TAB)
	pilot._equip(tool)
	check(pilot.arm==other and pilot.equipped==tool,"Choose free hand "+pilot.readout())
	if pilot.equipped!=tool: return
	tap(view,KEY_V)
	tap(view,KEY_TAB)
	tap(view,KEY_1)
	for i in 30: await physics_frame
	check(pilot.held==stock and pilot.guns[other].item==tool and not pilot.equipped,"Hands never dislodges cargo or other gun")
	check(tool.grade_index==0,"Queued command cannot cross arm selection")
	tap(view,KEY_TAB)
	tap(view,KEY_G)
	tap(view,KEY_1)
	check(pilot.equipped==tool and pilot.grips[first].held==stock,"No socket and G both retain equipment")
	tap(view,KEY_T)
	tap(view,KEY_ESCAPE)
	check(view.active() and pilot.equipped==tool and pilot.grips[first].held==stock,"Inventory closes before exit")
	tap(view,KEY_ESCAPE)
	check(not view.active() and not tool.has_meta(&"equipped_arm") and not tool.freeze and not stock.freeze,"Exit clears both hands")
