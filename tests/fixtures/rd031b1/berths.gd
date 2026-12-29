extends "res://tests/validate_storage_cells.gd"
## Exercise the optional cylinder fit-out with actual shell collisions. No
## active character, probe or checkpoint entry may belong to an idle berth.
const Plan = preload("res://scripts/builder/plan.gd")
const Files = preload("res://scripts/builder/files.gd")
const Shell = preload("res://scripts/builder/shell.gd")
const Library = preload("res://scripts/builder/library.gd")
const Berths = preload("res://scripts/awakening/berths.gd")
const SOURCE := "res://data/builder/RD-Stage01-First-Awakening-v03.rdplan"

func _query(pose:Transform3D,a:Vector3,b:Vector3) -> Dictionary:
	var cast := PhysicsRayQueryParameters3D.create(pose*a,pose*b)
	return root.world_3d.direct_space_state.intersect_ray(cast)

func _blocked(doc:Dictionary, term: String) -> bool:
	for note:Dictionary in Library.issues(doc):
		if note.blocking and term in note.message: return true
	return false

func run() -> void:
	var doc := Files.read_plan(SOURCE)
	check(not doc.has("error") and not _blocked(doc,""),"Authored department ready")
	if failures:
		quit(1)
		return
	var source := Files.revision(doc)
	var room:Dictionary = Plan.get_record(doc,"recovery")
	var frame := Plan.frame(doc,room.id)
	var slots := Berths.layout(doc,room)
	check(slots.size()==11 and room.berths,"11 numbered wall positions")
	var model := Node3D.new()
	root.add_child(model)
	Shell.build(model,doc)
	await frames(2)
	var bank := model.get_node("Feature_recovery")
	var full := 0
	var empty := 0
	for i in slots.size():
		var body := bank.get_node("Berth%02d" % (i+1)) as StaticBody3D
		var pose := frame*slots[i]
		var occupant := body.get_node_or_null("DormantICF") as MeshInstance3D
		check(body.global_transform.is_equal_approx(pose),"Matches design frame")
		check(body.get_meta("design_id")==room.id and body.get_meta("no_fasteners"),"Fixed hardware")
		var hit := _query(pose,Vector3(0,1.48,1.45),Vector3(0,1.48,.02))
		check(hit.get("collider")==body,"Visible shell or empty backstop")
		if hit.is_empty(): continue
		var depth:float = (pose.affine_inverse()*hit.position).z
		if occupant:
			full+=1
			var bounds := occupant.mesh.get_aabb()
			check(bounds.size.y>1.73 and bounds.position.y>.18 and bounds.end.y<2.14,"Feet and head inside carrier")
			check(depth>.45,"Occupied centre blocks an approaching probe")
		else:
			empty+=1
			check(depth<.21,"Vacant centre remains recessed")
	check(full==9 and empty==2,"Dormant frames and empty positions")
	check(bank.find_children("*","RigidBody3D",true,false).is_empty(),"No new moving bodies")
	check(bank.find_children("*","CharacterBody3D",true,false).is_empty(),"No ghost controllers")
	check(bank.find_children("*","Camera3D",true,false).is_empty(),"No camera ownership")
	var service_pose := slots.front() as Transform3D
	service_pose.origin.y = Berths._levels(room)[1]
	var collision := _query(frame*service_pose,Vector3(0,.064,.4),Vector3(0,.064,.001))
	check(collision.get("collider")==bank.get_node("WallServices"),"Inward-facing tray collision")
	var deck := _query(frame,Vector3(3.82,.6,0),Vector3(3.82,-.1,0))
	check(deck.get("collider")==bank.get_node("Slab"),"Floor paint adds no physical lip")
	check(Files.revision(doc)==source,"No change to editable data")
	model.free()
	var obstructed := doc.duplicate(true)
	var point := slots[0]*Vector3(0,1.4,.44)
	obstructed.items.append(Plan.item("clash","beam",room.id,point.x,point.y,point.z,.14,.15,.14))
	check(_blocked(obstructed,"wall cradle"),"Builder catches placement inside a berth")
	var small := doc.duplicate(true)
	Plan.get_record(small,room.id).h=9.9
	check(_blocked(small,"Wall cradles need"),"No silent truncation")
	room.berths = false
	var preview := Node3D.new()
	root.add_child(preview)
	Shell.build(preview,doc,true)
	check(not preview.has_node("Feature_recovery/Berth01"),"Disabling clears the fit-out in preview")
	preview.free()
	print("RD-031B.1 wall cradles · ",full," occupied · ",empty," vacant · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
