extends "res://tests/fixtures/rd030b77/grapple.gd"
## Aisle run with the Hall Q bill of materials. Omit the spare racks.
## This is the asymmetric handling test. Use the pair for a level landing.
const Line := preload("res://scripts/robotics/grapple_line.gd")
const Department := preload("res://scripts/scrap/service_department.gd")
var cargo: RigidBody3D

func assemble() -> Dictionary:
	var source: ScrapSupply = world.scrap_supply
	var kit := Department.plan(source)
	kit.resize(9)
	for entry in source.oem_catalog:
		if entry.recipe=="oem_arm_ga1_left": kit[2].entry = entry
		if entry.recipe=="oem_arm_ta1_right": kit[4].entry = entry
	var result := OemPlatform.assemble_plan(source,kit,Department.BOUNDS,[PI])
	if result.ok:
		check(Bay.deliver(world),"Deliver case under Q beam")
		cargo = world.get_node("Scrap_%d"%(source.next_id-1))
	return result

func exercise() -> void:
	await recover(cargo,true)
	check(parts[4].get_meta(&"oem_rig").family=="TA-1" and world.machines.describe(frame).batteries==[parts[8]],
		"Technician installed opposite the Grappler, BP-04 latched")
	await aim(lane*(Bay.BEAM+Vector3(-.36,-.125,.04)))
	tap(KEY_G)
	await ticks(2)
	check(line.lines.has(parts[2]),"Single-line hoist")
	if not line.lines.has(parts[2]): return
	tap(KEY_I)
	var load := 0.
	var rise := 0.
	var tilt := 0.
	var start := frame.global_position.y
	var body: RigidBody3D = world.fastening.physics_root(frame)
	for i in 80:
		await physics_frame
		if not line.lines.has(parts[2]): break
		var spool = line.lines[parts[2]]
		load = maxf(load,spool.tension)
		rise = maxf(rise,frame.global_position.y-start)
		tilt = maxf(tilt,frame.global_basis.y.angle_to(Vector3.UP))
		if tilt>.23 and body.linear_velocity.length()>.25: break
	var v := body.linear_velocity
	var w := body.angular_velocity
	print("Asymmetric lift · ",load," N · hip rise ",rise," m · incline ",rad_to_deg(tilt),"° · swing ",v)
	check(load>1100. and load<=Line.RATING_N and rise>.055 and tilt>.20 and line.lines.size()==1,
		"Offset hoist raises the RF-II and rolls the frame")
	tap(KEY_F)
	check(v.length()>.2 and line.lines.is_empty() and v.is_equal_approx(body.linear_velocity) and w.is_equal_approx(body.angular_velocity),
		"No stored impulse at mid-swing emergency disconnect")
