extends "res://tests/validate_storage_cells.gd"
## Exercise the installed departments. Input drives every metre after dispatch.
const Runtime = preload("res://scripts/builder/runtime.gd")
const Library = preload("res://scripts/builder/library.gd")
const Plan = preload("res://scripts/builder/plan.gd")
const SEEDS := [314,815]
var route := []
var lost := false
var minimum_speed := INF

func location(point:Vector3) -> String:
	var room:FacilityRoom = facility.location_at(point)
	return room.room_id if room else ""

func walk(goal:Vector3, id:String) -> bool:
	var delta := (goal-otis.position).slide(Vector3.UP)
	otis.rotation.y = atan2(-delta.x,-delta.z)
	var heading := delta.normalized()
	Input.action_press("move_forward")
	for tick in 320:
		await physics_frame
		var at := location(otis.position+Vector3.UP*.05)
		if at=="": lost=true
		if route.is_empty() or route.back()!=at:
			if not route.is_empty():
				minimum_speed=minf(minimum_speed,otis.velocity.slide(Vector3.UP).length())
			route.append(at)
		var remaining := heading.dot(goal-otis.position)
		var speed := otis.velocity.dot(heading)
		if remaining <= speed*speed/(2.*otis.acceleration): break
	Input.action_release("move_forward")
	await frames(16)
	var room := location(otis.position+Vector3.UP*.05)
	var ok := (room==id or id=="threshold") and otis.is_on_floor() and absf(goal.y-otis.position.y)<.03 and otis.position.distance_to(goal)<.3
	check(ok,"Expected %s at %s, reached %s at %s" % [id,goal,room,otis.position])
	return ok

func visit(doc:Dictionary) -> void:
	var tower := Plan.frame(doc,"tower")
	var hallway := Plan.frame(doc,"gallery")
	var entrance := Plan.portal(doc,Plan.get_record(doc,"dispatch"))
	var actor := otis.get_instance_id()
	route.clear()
	lost=false
	minimum_speed=INF
	# Brake at the first threshold. The resting actor must have one stable
	# owner even when it straddles the wall plane.
	var first := location(entrance.origin+Vector3.UP)
	check(first=="entry","Midplane belongs to the source")
	for link:Dictionary in doc.links:
		var t := Plan.portal(doc,link)
		check(location(t*Vector3(0,1,-.05))==link.a and location(t*Vector3(0,1,.05))==link.b,"Opposite portal halves · "+link.id)
		var hit := ray(t*Vector3(0,.1,0),t*Vector3(0,-.1,0))
		check(not hit.is_empty() and absf(hit.position.y-t.origin.y)<.002,"Level threshold · "+link.id)
	check(location(Vector3(0,1,-4))=="" and location(hallway*Vector3.DOWN)=="","Exterior and under the high floor remain outside the map")
	if not await walk(entrance.origin,"threshold"): return
	var at := entrance.affine_inverse()*otis.position
	var resting := location(otis.position+Vector3.UP)
	var side := "entry" if at.z<=0. else "tower"
	check(absf(at.z)<.098 and resting==side,"Stopped in the mapped threshold half")
	await frames(5)
	check(location(otis.position+Vector3.UP)==resting and location(entrance.origin+Vector3.UP)==first,"No oscillation at rest")
	var approach := entrance.origin+entrance.basis.z*1.95
	if not await walk(approach,"tower"): return
	approach.z=tower.origin.z-3.45
	if not await walk(approach,"tower"): return
	if not await walk(tower*Vector3(0,0,-3.45),"tower"): return
	if not await walk(tower*Vector3(0,3,3.15),"tower"): return
	print("Annex ",doc.seed," · actual landing ",otis.position)
	if not await walk(hallway.origin,"gallery"): return
	for i in 2:
		var portal := Plan.portal(doc,Plan.get_record(doc,"join_pod_%d"%i))
		if not await walk(portal.origin+portal.basis.z*1.1,"pod_%d"%i): return
		if not await walk(hallway.origin,"gallery"): return
	print("Annex ",doc.seed," · ",route," · stopped threshold offset ",at.z," m")
	check(route==["entry","tower","gallery","pod_0","gallery","pod_1","gallery"],"Continuous signed room changes")
	check(not lost and actor==otis.get_instance_id() and minimum_speed>.01,"Same actor and continuous motion through all mapped spaces")

func run() -> void:
	for code:int in SEEDS:
		var doc := Library.annex(code)
		check(not doc.has("error"),doc.get("error","Seed %d"%code))
		if doc.has("error"): continue
		facility=Runtime.create(doc,"start")
		root.add_child(facility)
		current_scene=facility
		var issue:String=await facility.world_restored
		check(issue=="","Start · "+issue)
		if issue=="":
			otis=facility.get_node("Otis")
			if DisplayServer.get_name()=="headless":
				otis.locomotion.free()
				otis.locomotion=HeadlessLocomotion.new()
				otis.add_child(otis.locomotion)
			await frames(8)
			await visit(doc)
		facility.queue_free()
		await frames(7)
	print("RD-031A generation · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))
