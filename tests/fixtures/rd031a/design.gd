extends SceneTree
## Portable designs, surveyed edits, modules and deterministic construction.
const Plan = preload("res://scripts/builder/plan.gd")
const Files = preload("res://scripts/builder/files.gd")
const Library = preload("res://scripts/builder/library.gd")
const EXAMPLES := "res://data/builder/"
var count := 0
var failed := 0

func check(ok:bool, label:String) -> void:
	count += 1
	if not ok:
		failed += 1
		push_error(label)

func issue(doc:Dictionary, id:String, detail:String) -> bool:
	for report in Library.issues(doc):
		if report.id==id and detail in report.message:
			print(id," · ", report.message)
			return true
	return false

func geometry() -> void:
	var doc := Library.example()
	check(Library.issues(doc).is_empty(),"No initial obstructions")
	var before := Plan.portal(doc,doc.links[0])
	var origin := Plan.pose(doc,Plan.get_record(doc,"gun"))
	check(Plan.resize(doc,"shop","E",.25)=="","Move shared wall")
	check(doc.rooms[0].w==12.25 and doc.rooms[1].w==5.75,"Both clear dimensions changed")
	check(is_equal_approx(Plan.portal(doc,doc.links[0]).origin.x,before.origin.x+.25),"Door follows wall")
	check(Plan.pose(doc,Plan.get_record(doc,"gun")).is_equal_approx(origin),"Retain independent equipment")
	var existing := Files.revision(doc)
	check(Plan.resize(doc,"shop","E",6.)!="" and existing==Files.revision(doc),"Failed move is atomic")
	doc = Library.example()
	var rack := Plan.get_record(doc,"rack")
	rack.yaw=PI/4
	rack.z=-2.94
	check(issue(doc,"rack","unsupported"),"Rotated footprint crosses the wall")
	rack.z=0.
	rack.x=-1.8
	check(issue(doc,"rack","remaining") and issue(doc,"rack","short"),"Rack in approach reduces available width")
	rack.x=.85
	rack.z=1.26
	check(issue(doc,"rack","service apron"),"Locker access is separate from overlap")
	doc = Library.example()
	doc.links[0].kind="opening"
	var bench := Plan.item("joint","workbench","shop",6.1,0,0,1.8288,.9,.9144)
	doc.items.append(bench)
	check(not issue(doc,"joint","unsupported"),"Continuous threshold supports bench")
	doc.links.remove_at(0)
	check(issue(doc,"joint","unsupported"),"No support across a missing threshold")
	doc.links.push_front(Plan.link("sliding","shop","store","E"))
	check(issue(doc,"joint","leaf travel"),"Physical sweep obstruction")

func modules() -> void:
	var doc := Library.example()
	Plan.get_record(doc,"pack").mounted = "receiver"
	for id in ["pack","receiver"]: Plan.get_record(doc,id).group="kit"
	var selection := Library.copy_selection(doc,["shop","store"],Vector3(0,0,15))
	check(selection.size()==2 and Files.validate(doc)=="","Unique identities for full pair")
	check(doc.links[2].a==selection[0] and doc.links[2].b==selection[1],"Internal link remapped")
	var socket := {}
	var cell := {}
	for row in doc.items:
		if row.room!=selection[0]: continue
		if row.kind=="receiver": socket=row
		if row.kind=="pack": cell=row
	check(socket.id!="receiver" and cell.mounted==socket.id and cell.group==socket.group and cell.group!="kit","Local socket and group")
	var part := Library.template(doc,["store"])
	check(Files.validate(part)=="" and part.links[0].b=="" and part.links[0].side=="W","Expose outside port")
	check(issue(part,"freight","unpaired"),"Draft has a repairable port")
	var module := Library.template(doc,["receiver","pack"])
	var copied := Library.copy_selection(doc,[],Vector3(0,0,1),module)
	check(copied.size()==2 and Plan.get_record(doc,copied[1]).mounted==copied[0],"Assembly mount remapped")
	var portable := Files.read_plan(EXAMPLES+"Returns-Extended.rdplan")
	check(portable.rooms.size()==5 and Library.connected(portable),"Single file supplies five connected rooms")
	check(portable.rooms[3].yaw!=portable.rooms[4].yaw and portable.links[3].w!=portable.links[4].w,"Independent copy edits")
	var sibling: Dictionary = portable.rooms[4].duplicate()
	check(Plan.resize(portable,portable.rooms[3].id,"E",.125)=="" and sibling==portable.rooms[4],"Resize one copy")
	for row in Library.issues(portable): check(not row.blocking,row.message)
	check(not portable.has("state") and not portable.has("serials"),"No checkpoint in design")

func files() -> void:
	var doc := Library.example()
	var path := Files.root().path_join(Library.uid()+".rdplan")
	check(Files.save(doc,path)=="","First publication")
	check(Files.revision(Files.read_plan(path))==Files.revision(doc),"Normalized cold round trip")
	check(Files.save(doc,path)!="","Do not replace existing without consent")
	var digest := FileAccess.get_sha256(path)
	for entry in [["shop","w",-1],["store","x",NAN],["shop","yaw",INF],["shop","id","rack"],
			["freight","b","lost"],["freight","side","south"],["pack","mounted","table"],
			["bar","kind","script"],["bar","recipe","res://private"],["rack","file","../object"],
			["","catalog",2],["","version",-1],["","state",{}]]:
		var bad := doc.duplicate(true)
		var field := bad if entry[0]=="" else Plan.get_record(bad,entry[0])
		field[entry[1]]=entry[2]
		check(Files.save(bad,path,true)!="" and FileAccess.get_sha256(path)==digest,"Reject "+str(entry))
	var bad_link: Dictionary=doc.links[0].duplicate()
	bad_link.id="collision"
	doc.links.append(bad_link)
	check(Files.validate(doc)!="","Port occupancy conflict")
	doc.links.pop_back()
	doc.name="Revision 2"
	check(Files.save(doc,path,true)=="" and FileAccess.get_sha256(path+".bak")==digest,"Private backup")
	var external := FileAccess.open(path,FileAccess.WRITE)
	external.store_string(JSON.stringify(Library.example()))
	external.close()
	check("changed" in Files.save(doc,path,true),"Refuse stale editor")
	external=FileAccess.open(path,FileAccess.WRITE)
	external.store_string('{"rooms":[')
	external.close()
	check(Files.read_plan(path).has("error") and not Files.read_plan(path+".bak").has("error"),"Truncated file leaves backup readable")
	check(Files.save(doc,path+".gd")!="","No executable extension")

func seeds() -> void:
	var a := Library.annex(314)
	var b := Library.annex(815)
	for doc in [a,b]:
		var shipped := Files.read_plan(EXAMPLES+"Annex-%s.rdplan"%doc.seed)
		var signature := Files.revision(doc)
		print("GEN ",doc.seed," v",doc.generator," ",signature)
		check(signature==Files.revision(shipped) and signature==Files.revision(Library.annex(doc.seed)),"Cross-process generator identity")
		check(doc.rooms.size()==5 and Library.connected(doc) and doc.floors.size()==2,"Reachable annex")
		check(issue(doc,"head","short 150 mm"),"Carrier warning is accurate")
	check(a.links[0].side!=b.links[0].side and a.links[2].side!=b.links[2].side,"Distinct entry and gallery topology")
	var copy := Files.revision(a)
	var impossible := Library.annex(314,{"pod":Plan.room("pod",0,0,.35,.35,3.,"high")})
	check("8 attempts" in impossible.get("error","") and Files.revision(a)==copy,"Bounded rejection without mutation")
	check(Library.annex(314,{"pod":{}}).has("error"),"Bad template fails safely")
	a.links[0].w=1.65
	a.seed=815
	var path := Files.root().path_join(Library.uid()+".rdplan")
	check(Files.save(a,path)=="" and Files.revision(Files.read_plan(path))==Files.revision(a),"Edited opening survives a seed field change")

func _initialize() -> void:
	geometry()
	modules()
	files()
	seeds()
	print("RD-031A design · ",count-failed,"/",count)
	quit(1 if failed else 0)
