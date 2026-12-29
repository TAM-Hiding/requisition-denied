extends SceneTree
## Build the shareable practice plans using the same commands as the editor.
const Plan = preload("res://scripts/builder/plan.gd")
const Library = preload("res://scripts/builder/library.gd")
const Files = preload("res://scripts/builder/files.gd")

static func reusable(pair:Dictionary) -> Dictionary:
	var part := Library.template(pair,["store"])
	part.id = "parts_module"
	part.name = "Stores · freight port"
	# Remove the intake and its runs from this freestanding module. The
	# inherited freight door is now a visible, unpaired west port.
	part.items = part.items.filter(func(it): return not it.kind in ["bend","duct"])
	part.links = part.links.filter(func(l): return l.kind=="door")
	part.rooms[0].x = 0.
	return part

static func extended() -> Dictionary:
	var doc := Library.example()
	doc.id = "returns_extended"
	doc.name = "Returns & Repair · exchange wing"
	var module := reusable(doc)
	var path := Plan.room("service",8.1,8.2,3.6,10,6)
	path.name = "Service walk"
	doc.rooms.append(path)
	doc.links.append(Plan.link("to_service","store","service","S",-1.1,1.75,2.7,"opening"))
	doc.items.append(Plan.item("service_light","light","service",0,5.5,0,1.5,.12,.4))
	for side in [-1,1]:
		var selected := Library.copy_selection(doc,["store"],Vector3(8.1+5.*side,0,9.4),module)
		var room := Plan.get_record(doc,selected[0])
		room.name = "Exchanges" if side<0 else "Returns"
		if side<0: room.yaw = PI
		var link: Dictionary = doc.links.back()
		link.b = path.id
		link.name = room.name+" entry"
		if side>0:
			link.w = 2.
			link.travel = 1.04
	return doc

func _initialize() -> void:
	var folder := OS.get_environment("RD031A_OUTPUT")
	if folder=="" or not folder.is_absolute_path():
		print("Choose a new absolute RD031A_OUTPUT directory.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var plans := {"Returns-Repair":Library.example(),"Stores-Module":reusable(Library.example()),"Returns-Extended":extended(),
		"Annex-314":Library.annex(314),"Annex-815":Library.annex(815)}
	for key in plans:
		var doc: Dictionary = plans[key]
		var issue := Files.save(doc,folder.path_join(key+".rdplan"))
		print(key," · ",issue if issue!="" else Files.revision(doc))
		if issue!="":
			quit(1)
			return
		for problem in Library.issues(doc):
			print("   ",problem.message)
			if problem.blocking and key!="Stores-Module":
				quit(1)
				return
	quit()
