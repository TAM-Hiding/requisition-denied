extends SceneTree
## Kinematic limits and the real three-arm fabricated plate on one BP-I.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func relative(tip: Node3D, base: Node3D) -> Transform3D:
	var frame := Transform3D.IDENTITY
	while tip != base:
		frame = tip.transform * frame
		tip = tip.get_parent()
	return frame

func limits() -> void:
	for row in OemLimbs.entries():
		var part := VehicleModule.new()
		part.configure(row)
		var rig: Dictionary = part.get_meta(&"oem_rig")
		var tip: Node3D = rig.datum
		var name: String = row.recipe
		check(rig.joints.size() == (4 if row.kind == "leg" and row.stage == 3 else 3), name+" pivot count")
		for joint: AnimatableBody3D in rig.joints:
			check(joint.get_meta(&"oem_host") == part and joint.has_meta(&"no_fasteners"),name+" independent link")
		for v: float in [-1.0,1.0]:
			OemCatalog.pose(part,v)
			var stop := relative(tip,part)
			OemCatalog.pose(part,2*v)
			check(stop.is_equal_approx(relative(tip,part)),name+" travel stop")
			OemCatalog.pose(part,0)
			var home := relative(tip,part)
			check(home.origin.distance_to(stop.origin) > .01,name+" useful travel")
			if row.kind == "leg":
				var sole_y: float = [.320,.979235,1.506003][row.stage-1]
				check(absf(home.origin.y-sole_y)<.00001 and not rig.shoe.visible,name+" sole")
		part.free()

func run() -> void:
	limits()
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	var result := OemPlatform.assemble(world.scrap_supply,0)
	check(result.ok,"Scrap fixture: "+result.error)
	if result.ok:
		var arm: VehicleModule = result.parts[1]
		var pack: VehicleModule = result.parts[4]
		var rig: Dictionary = arm.get_meta(&"oem_rig")
		var tip: Node3D = rig.datum
		var start := relative(tip,arm)
		check(arm.wrist_rest.disabled,"Packing contact stays out of the compound")
		var charge := pack.charge_wh
		check(world.robotics.request_pose(arm,1).is_empty(),"Authorize first arm")
		check(world.machines.describe(arm).oem_w == arm.power_w,"One peak reservation")
		check(world.robotics.request_pose(result.parts[2],-1).is_empty(),"Authorize second arm")
		check(not world.robotics.request_pose(result.parts[3],1).is_empty(),"BP-I rejects third simultaneous peak")
		for i in 15:
			await physics_frame
		check(pack.charge_wh < charge,"Moving arms draw from installed pack")
		check(arm.oem_pose>0 and arm.oem_pose<1 and not start.is_equal_approx(relative(tip,arm)),"Continuous travel")
		pack.charge_wh = 0.0
		var stopped := arm.oem_pose
		for i in 5:
			await physics_frame
		check(arm.oem_pose == stopped and arm.pose_goal == stopped,"Loss of authority arrests travel")
		check(world.fastening.remove(result.bolts[0]) and not arm.wrist_rest.disabled,"Return transport contact on detachment")
	world.queue_free()
	for i in 4:
		await physics_frame
	print("RD-030A limbs: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
