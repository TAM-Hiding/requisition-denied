extends SceneTree
## Real catalog shapes. Keep fixtures frozen and high above the Hall to
## independently exercise contact geometry, visibility and material rules.
const Seam = preload("res://scripts/welding/weld_seam.gd")
var world: Node3D
var checks := 0
var failures := 0
var serial := 10000
var center := Vector3(4, 30, 4)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func article(recipe: String, offset: Vector3, rotation := Basis.IDENTITY) -> InteractableObject:
	serial += 1
	var supply: ScrapSupply = world.scrap_supply
	for row in supply.catalog + supply.vehicle_catalog:
		if row.recipe == recipe:
			var item := supply.create_article(row, serial, Transform3D(rotation, center + offset))
			item.freeze = true
			world.fastening.sync_body_transform(item)
			return item
	push_error(recipe)
	return null

func verify(a: PhysicsBody3D, b: PhysicsBody3D, joint: Vector3, view: Vector3, message: String) -> void:
	var hit := Seam.find(world, center + joint + view, center + joint)
	check(hit.ok, message + " " + hit.get("error", ""))
	if hit.ok:
		check(hit.a != hit.b and a in [hit.a, hit.b] and b in [hit.a, hit.b], message + " identifies both articles")
		check(Seam.valid_pair(a, b, hit.point) and hit.point.distance_to(center + joint) < 0.003,
			message + " revalidates and stays on the junction")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	var left := article("flat_plate_500mm", Vector3(-0.25,-0.009,0))
	var right := article("flat_plate_500mm", Vector3(0.25,-0.009,0))
	await physics_frame
	verify(left, right, Vector3.ZERO, Vector3.UP, "Plate butt joint")
	var snap := Seam.find(world, center + Vector3.UP, center + Vector3.RIGHT * 0.016)
	check(snap.ok and absf(snap.point.x - center.x) < 0.001, "Tolerate a 16 mm aiming error without welding the broad face")
	var wider := Seam.find(world, center + Vector3.UP, center + Vector3.RIGHT * .044)
	check(wider.ok and wider.point.distance_to(center) < .0001, "Acquire at 44 mm while depositing on the edge")
	check(not Seam.find(world,center + Vector3.UP,center + Vector3.RIGHT * .046).ok, "Miss outside 45 mm")
	check(not Seam.find(world, center + Vector3.UP, center + Vector3.RIGHT * 0.12).ok, "Single plate rejected")
	var obstruction := article("flat_plate_280mm", Vector3.UP * 0.05)
	await physics_frame
	check(not Seam.find(world, center + Vector3.UP, center).ok, "Cannot reach a joint under another plate")
	obstruction.queue_free()
	right.position.x += 0.009
	world.fastening.sync_body_transform(right)
	await physics_frame
	check(not Seam.find(world,center + Vector3.UP,center).ok, "9 mm gap is not a contact")
	right.position.x -= 0.018
	world.fastening.sync_body_transform(right)
	check(not Seam.valid_pair(left, right, center), "Deep interpenetration refused")
	center.z += 2.0
	var base := article("flat_plate_500mm", Vector3.DOWN * 0.009)
	var angle := article("angle_iron_320mm", Vector3.UP * 0.0655)
	await physics_frame
	verify(base, angle, Vector3.BACK * 0.06, Vector3(0,0.4,0.3), "Angle flange on plate")
	check(not Seam.valid_pair(base, angle, center), "No buried face weld")
	var round_one: InstalledFastener = world.fastening.create_round(FasteningTool.GRADES[0])
	var issue: String = world.fastening.install(round_one, center + Vector3.UP * 0.08, Vector3.DOWN, 0.15)
	check(issue.is_empty(), "Bolt the flange first: " + issue)
	await physics_frame
	verify(base, angle, Vector3.BACK * 0.06, Vector3(0,0.4,0.3), "Bolted seam resolves both members through one collider")
	center.z += 2.0
	var turned := Basis(Vector3.UP, 0.72) * Basis(Vector3.RIGHT, -0.34)
	var deck_a := article("flat_plate_500mm", turned * Vector3(-0.25,-0.009,0), turned)
	var deck_b := article("flat_plate_500mm", turned * Vector3(0.25,-0.009,0), turned)
	await physics_frame
	verify(deck_a, deck_b, Vector3.ZERO, turned.y, "Rotated butt joint")
	center.z += 2.0
	var first := article("angle_iron_320mm", Vector3(0,0.065,-0.06))
	var second := article("angle_iron_320mm", Vector3(0,0.065,0.06), Basis(Vector3.UP, PI))
	await physics_frame
	verify(first, second, Vector3.UP * 0.012, Vector3.UP, "Adjacent angle flanges")
	center.z += 2.0
	var beam := article("industrial_w12x50_30ft", Vector3.DOWN * ScrapCatalog.W12_50_DEPTH_M * 0.5)
	var cap := article("flat_plate_280mm", Vector3.UP * 0.009)
	await physics_frame
	verify(beam, cap, Vector3.RIGHT * 0.14, Vector3(0.35,0.35,0), "Wide flange beam under cap")
	center.z += 2.0
	var wheel := article("veh_wheel_1_left", Vector3.DOWN * 0.21)
	var deck := article("flat_plate_500mm", Vector3.UP * 0.009)
	await physics_frame
	verify(wheel, deck, Vector3.RIGHT * 0.115, Vector3(0.35,-0.35,0), "Wheel mounting lip")
	var foot := article("flat_plate_500mm", Vector3.DOWN * (0.21 + 0.154 + 0.009))
	await physics_frame
	check(not Seam.find(world, center + Vector3(0,-0.30,0.4), center + Vector3.DOWN*0.364).ok,
		"Wheel tire is not a mounting surface")
	check(not Seam.valid_pair(wheel, foot, center + Vector3.DOWN * 0.364), "No wheel rotor lock")
	deck.set_meta(&"no_fasteners", true)
	check(not Seam.valid_pair(wheel, deck, center + Vector3.RIGHT * 0.115), "Preserve explicit fastening prohibition")
	center.z += 2.0
	var short_plate := article("flat_plate_280mm",Vector3.DOWN * .009)
	var overhang := article("angle_iron_320mm",Vector3.UP * .0655)
	await physics_frame
	var lip := Seam.find(world,center+Vector3(0,.4,.3),center+Vector3.BACK*.06)
	check(lip.ok and absf(lip.start.distance_to(lip.end)-.28) < .00005, "Clip the 320 mm angle to its 280 mm backing plate")
	if lip.ok:
		check(Seam.valid_span(lip,lip.start) and Seam.valid_span(lip,lip.end), "Clipped endpoints remain on the contact")
		check(not Seam.valid_span(lip, lip.end+lip.tangent*.002), "Do not travel past the support onto the overhang")
		check(short_plate in [lip.a,lip.b] and overhang in [lip.a,lip.b], "Clipped joint keeps the elected members")
	center.z += 2.0
	var header := article("square_tube_400mm",Vector3(0,-.045,-.045))
	var stem := article("square_tube_400mm",Vector3(0,-.045,.2),Basis(Vector3.UP,-PI/2))
	await physics_frame
	var eye := center + Vector3(.35,.4,.35)
	var butt := Seam.find(world,eye,center)
	var side := Seam.find(world,eye,center+Vector3(.045,-.045,0))
	check(butt.ok and absf(butt.tangent.x) > .999 and absf(butt.start.distance_to(butt.end)-.09) < .00005,
		"Tube butt line spans the entire top wall")
	check(side.ok and absf(side.tangent.y) > .999 and absf(side.start.distance_to(side.end)-.09) < .00005,
		"Continuous tube side spans web and both flange tips")
	if butt.ok and side.ok:
		for step in 11:
			var point := center + Vector3(.045,-.009*step,0)
			check(Seam.valid_span(side,point), "Retain the exact vertical span through section %d" % step)
			if step > 0:
				check(not Seam.valid_span(butt,point), "Independent intersecting edge %d" % step)
		var turn := Transform3D(Basis(Vector3.UP, .7),Vector3(1,.6,0))
		header.global_transform = turn * header.global_transform
		stem.global_transform = turn * stem.global_transform
		check(Seam.valid_span(side,turn * (center+Vector3(.045,-.04,0))), "Retain span in material space after a rigid move")
		stem.global_position += Vector3.UP * .05
		check(not Seam.valid_span(side,turn * (center+Vector3(.045,-.04,0))), "Relative motion invalidates the old material span")
	world.queue_free()
	await physics_frame
	print("RD-029 seam detection: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
