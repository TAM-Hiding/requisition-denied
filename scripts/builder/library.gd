extends RefCounted
## Authoring operations only. No node, resource path or play state is portable.
const Plan = preload("res://scripts/builder/plan.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Checks = preload("res://scripts/builder/clearance.gd")

static func uid() -> String:
	return "d" + Crypto.new().generate_random_bytes(10).hex_encode()

static func catalog() -> Dictionary:
	var result := {
		"spawn":{"name":"Otis start","size":Vector3(.60,1.80,.60)},
		"light":{"name":"Work light","size":Vector3(1.2,.1,.32)},
		"column":{"name":"Column","size":Vector3(.22,3,.22)},
		"beam":{"name":"Beam","size":Vector3(3,.24,.16)},
		"partition":{"name":"Partition","size":Vector3(3,3,.16)},
		"landing":{"name":"Landing","size":Vector3(3,.2,3)},
		"stair":{"name":"Stair · climb +Z","size":Vector3(1.5,3,4.5)},
		"rail":{"name":"Guardrail","size":Vector3(2,1.1,.08)},
		"duct":{"name":"Duct · clear bore","size":Vector3(1.2,1.2,2)},
		"bend":{"name":"Duct elbow · −Z to +X","size":Vector3(1.2,1.2,1.2)},
		"conduit":{"name":"Vertical conduit","size":Vector3(.115,6,.115),"capability":"Handhold"},
		"cradle":{"name":"Wayfarer cradle","size":Vector3(1.6,.85,.76),"capability":"Service"},
		"mount":{"name":"Protected spare","size":Vector3(.36,.88,.42),"capability":"Service"},
		"terminal":{"name":"Administration CRT","size":Vector3(1.82,2.025,.94)}
	}
	result.merge(Kit.catalog())
	return result

static func issues(doc: Dictionary) -> Array:
	return Checks.inspect(doc)

## Extract a subset and orient single-sided ports toward the original neighbour.
static func template(doc: Dictionary, ids: Array) -> Dictionary:
	var out: Dictionary = Plan.blank()
	out.version = doc.version
	out.id = uid()
	out.name = doc.name + " · module"
	out.floors.clear()
	var taken := {}
	for r: Dictionary in doc.rooms:
		if r.id in ids: taken[r.id] = true
	var assembly := taken.is_empty()
	if assembly:
		for it: Dictionary in doc.items:
			if it.id in ids: taken[it.room] = true
	out.type = "assembly" if assembly else "template"
	var levels := {}
	for r: Dictionary in doc.rooms:
		if taken.has(r.id):
			out.rooms.append(r.duplicate(true))
			levels[r.floor] = true
	for level: Dictionary in doc.floors:
		if levels.has(level.id): out.floors.append(level.duplicate(true))
	var contained := {}
	for it: Dictionary in doc.items:
		if (assembly and it.id in ids) or (not assembly and taken.has(it.room)):
			out.items.append(it.duplicate(true))
			contained[it.id] = true
	for it: Dictionary in out.items:
		if it.has("mounted") and not contained.has(it.mounted): it.mounted = ""
	if not assembly:
		for p: Dictionary in doc.links:
			if not taken.has(p.a) and not taken.has(p.b): continue
			var q := p.duplicate(true)
			if not taken.has(p.a):
				var frame: Transform3D = Plan.frame(doc,p.b).affine_inverse() * Plan.portal(doc,p)
				var n := -frame.basis.z
				q.a = p.b
				q.b = ""
				q.side = ("E" if n.x > 0 else "W") if absf(n.x)>.5 else ("S" if n.z > 0 else "N")
				q.offset = frame.origin.z if absf(n.x)>.5 else frame.origin.x
				q.sill = maxf(0,frame.origin.y)
			elif not taken.has(p.b):
				q.b = ""
			out.links.append(q)
	return out

static func copy_selection(doc: Dictionary, ids: Array, delta: Vector3, source: Dictionary = {}) -> Array:
	var result := []
	var part := template(doc,ids) if source.is_empty() else source.duplicate(true)
	doc.version = maxi(doc.version, part.version)
	var map := {}
	var assembly: bool = part.get("type","") == "assembly"
	for k in ["rooms","items","links"]:
		for row: Dictionary in part[k]: map[row.id] = uid()
	var anchors := {}
	for r: Dictionary in part.rooms: anchors[r.id] = Plan.frame(part,r.id)
	if not assembly:
		for level: Dictionary in part.floors:
			var elevation: float = level.y + delta.y
			for floor_row: Dictionary in doc.floors:
				if is_equal_approx(floor_row.y,elevation):
					map[level.id] = floor_row.id
					break
			if not map.has(level.id):
				map[level.id] = uid()
				doc.floors.append({"id":map[level.id],"name":level.name,"y":elevation})
		for room: Dictionary in part.rooms:
			room.id = map[room.id]
			room.floor = map[room.floor]
			room.x += delta.x
			room.z += delta.z
			doc.rooms.append(room)
			result.append(room.id)
		for opening: Dictionary in part.links:
			opening.id = map[opening.id]
			opening.a = map[opening.a]
			opening.b = map.get(opening.b,"")
			doc.links.append(opening)
	elif part.items.is_empty():
		# A copied opening stays on its owner until the user pairs it.
		var old: Array = doc.links.duplicate()
		for p: Dictionary in old:
			if p.id not in ids: continue
			var opening: Dictionary = p.duplicate(true)
			opening.id = uid()
			var v: Vector3 = Plan.frame(doc,p.a).basis.inverse()*delta
			opening.offset += v.z if p.side in ["E","W"] else v.x
			opening.sill = maxf(0,opening.sill + v.y)
			doc.links.append(opening)
			result.append(opening.id)
	var groups := {}
	for it: Dictionary in part.items:
		if assembly:
			var anchor: Transform3D = anchors[it.room]
			var dest: Vector3 = anchor * Vector3(it.x,it.y,it.z) + delta
			var target: String = it.room if not source and not Plan.get_record(doc,it.room).is_empty() else ""
			for room: Dictionary in doc.rooms:
				var at: Vector3 = Plan.frame(doc,room.id).affine_inverse() * dest
				if at.y>=-.001 and Plan.inside_room(room,at,Plan.outline(doc,room) if room.get("shape")=="cylinder" else PackedVector2Array()):
					target = room.id
					break
			if target == "" and not doc.rooms.is_empty(): target = doc.rooms[0].id
			if target == "": return []
			var rel: Transform3D = Plan.frame(doc,target).affine_inverse()
			var pos := rel * dest
			it.x = pos.x
			it.y = pos.y
			it.z = pos.z
			it.yaw += (rel.basis * anchor.basis).get_euler().y
			it.room = target
			result.append(map[it.id])
		else:
			it.room = map[it.room]
		it.id = map[it.id]
		if it.has("mounted"): it.mounted = map.get(it.mounted,"")
		if it.get("group","") != "":
			if not groups.has(it.group): groups[it.group] = uid()
			it.group = groups[it.group]
		doc.items.append(it)
	return result

static func _add(doc: Dictionary, key: String, kind: String, room: String, pos: Vector3, size: Vector3, yaw := 0.0) -> Dictionary:
	var it: Dictionary = Plan.item(key,kind,room,pos.x,pos.y,pos.z,size.x,size.y,size.z)
	it.name = key.capitalize()
	it.yaw = yaw
	doc.items.append(it)
	return it

static func _kit(doc: Dictionary, key: String, kind: String, room: String, pos: Vector3, recipe := "") -> Dictionary:
	var spec: Dictionary = Kit.catalog()[kind]
	if not recipe.is_empty(): spec = Kit.recipes(kind)[recipe]
	var item := _add(doc,key,kind,room,pos,spec.size)
	if not recipe.is_empty(): item.recipe = recipe
	item.name = spec.name
	return item

static func example() -> Dictionary:
	var doc: Dictionary = Plan.blank()
	doc.id = "returns_repair"
	doc.name = "Returns & Repair"
	var shop: Dictionary = Plan.room("shop",0,0,12,9,6)
	shop.name = "Receiving shop"
	var store: Dictionary = Plan.room("store",9.2,0,6,6,6)
	store.name = "Parts store"
	doc.rooms.append_array([shop,store])
	var freight: Dictionary = Plan.link("freight","shop","store","E")
	freight.name = "Freight 01"
	var vent: Dictionary = Plan.link("intake","shop","store","E",0,1.2,1.2,"vent")
	vent.sill = 3.65
	doc.links.append_array([freight,vent])
	_add(doc,"duct1","duct","shop",Vector3(4.9,3.65,0),Vector3(1.2,1.2,2.2),PI/2)
	_add(doc,"elbow","bend","store",Vector3(-2.4,3.65,0),Vector3.ONE*1.2,PI/2)
	_add(doc,"duct2","duct","store",Vector3(-2.4,3.65,-1.35),Vector3(1.2,1.2,1.5))
	_add(doc,"inspection","landing","shop",Vector3(-4.35,2.8,3),Vector3(3,.2,3))
	_add(doc,"stairs","stair","shop",Vector3(-4.35,0,-.75),Vector3(1.5,3,4.5))
	_add(doc,"support","column","shop",Vector3(-5.68,0,1.66),Vector3(.22,2.8,.22))
	_add(doc,"guard","rail","shop",Vector3(-2.92,3,3),Vector3(2.96,1.1,.08),PI/2)
	for n in [-1,1]:
		_add(doc,"rail_l" if n < 0 else "rail_r","rail","shop",Vector3(-4.35+n*1.13,3,1.56),Vector3(.65,1.1,.08))
	for level in [0,3]:
		var start := _add(doc,"upper" if level else "lower","spawn","shop",Vector3(-4.25,level,2.95),Vector3(.6,1.8,.6),-PI/2)
		start.name = "Inspection +3 m" if level else "Receiving · floor"
	for x in [-3,2]:
		for z in [-2,2]:
			_add(doc,"task_%s%s"%["w" if x<0 else "e","n" if z<0 else "s"],"light","shop",Vector3(x,5.55,z),Vector3(1.5,.14,.4)).energy = 2.6
	_add(doc,"bin_lamp","light","store",Vector3(.5,5.50,0),Vector3(2,.14,.45)).energy = 3.8
	_kit(doc,"table","fabrication_table_medium","shop",Vector3(0,0,-2.65))
	_kit(doc,"gun","gun","shop",Vector3(-1.18,.925,-2.18))
	_kit(doc,"plate1","stock","shop",Vector3(-.65,.925,-2.25),"flat_plate_280mm")
	_kit(doc,"plate2","stock","shop",Vector3(-.25,.925,-2.25),"flat_plate_280mm")
	_kit(doc,"bar","stock","shop",Vector3(-.48,.925,-3.05),"square_tube_1250mm")
	_kit(doc,"probe","probe","shop",Vector3(.15,.925,-2.26))
	_kit(doc,"receiver","receiver","shop",Vector3(.74,.925,-2.3),"oem_bs_02")
	_kit(doc,"pack","pack","shop",Vector3(1.18,.925,-2.32),"oem_bp_02").charge = 542.5
	_kit(doc,"locker","lockers","store",Vector3(.9,0,2.55))
	_kit(doc,"rack","material_storage_rack","store",Vector3(.75,0,-2.4))
	return doc

## Each attachment is solved from the current owner's face and the rotated
## half-depth of the incoming room. Slots are tried in seeded order. Authored
## geometry, including the stair landing, is retained after generation.
static func _join(doc: Dictionary, a: Dictionary, b: Dictionary, side: String, id: String, sill := 0.) -> bool:
	var n := Plan.facing(a.yaw,side)
	var extent: float = absf(n.dot(Basis(Vector3.UP,b.yaw).x))*b.w*.5 + absf(n.dot(Basis(Vector3.UP,b.yaw).z))*b.d*.5
	var pos: Vector3 = Vector3(a.x,0,a.z)+n*(Plan.half_depth(a,side)+a.t+extent)
	b.x = snappedf(pos.x,.0001)
	b.z = snappedf(pos.z,.0001)
	doc.rooms.append(b)
	var link: Dictionary = Plan.link(id,a.id,b.id,side,0,1.8,2.4,"opening")
	link.sill = sill
	doc.links.append(link)
	if Plan.neighbor(doc,a.id,side) != b.id or Plan.validate(doc)!="" or Plan.overlap(doc)!="":
		doc.rooms.pop_back()
		doc.links.pop_back()
		return false
	return true

static func connected(doc: Dictionary) -> bool:
	if doc.rooms.is_empty(): return false
	var seen := {doc.rooms.front().id:true}
	for _n in doc.rooms.size():
		var before := seen.size()
		for l: Dictionary in doc.links:
			if l.kind not in ["opening","door"] or l.b=="" or l.h<1.8 or l.w<.6: continue
			if seen.has(l.a) or seen.has(l.b):
				seen[l.a]=true
				seen[l.b]=true
		if before==seen.size(): break
	return seen.size()==doc.rooms.size()

static func annex(seed_number: int, parts: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var kit: Variant = parts.get("pod",Plan.room("pod",0,0,6,5.5,3.6,"high"))
	var probe := Plan.blank()
	probe.floors.append({"id":"high","name":"Gallery","y":3.})
	probe.rooms.append(kit)
	var invalid := Plan.validate(probe)
	if invalid!="": return {"error":"Gallery → pod · "+invalid}
	var error := "Pod template cannot meet the gallery opening."
	for trial in 8:
		var doc: Dictionary = Plan.blank()
		doc.id = "annex_%s" % seed_number
		doc.name = "Service annex · %s" % seed_number
		doc.generator = 1
		doc.seed = seed_number
		doc.floors.append({"id":"high","name":"Gallery","y":3.0})
		var lobby: Dictionary = Plan.room("entry",0,0,8 + rng.randi_range(0,3),7,5)
		lobby.name = "Dispatch"
		doc.rooms.append(lobby)
		var tower := Plan.room("tower",0,0,8,9,6.5)
		tower.name = "Inspection"
		var access := "E" if (seed_number+trial)%2==0 else "W"
		if not _join(doc,lobby,tower,access,"dispatch"): continue
		var corridor := Plan.room("gallery",0,0,3.6,8.5,3.6,"high")
		corridor.name = "Service corridor"
		if not _join(doc,tower,corridor,"S","head",3.): continue
		var sides := ["E","W"] if posmod(seed_number+trial,2)==0 else ["S","E" if access=="W" else "W"]
		var count := 0
		for side: String in sides:
			var pod: Dictionary = kit.duplicate(true)
			pod.id = "pod_%d"%count
			pod.name = "Exchange %d"%(count+1)
			pod.floor = "high"
			pod.yaw = PI/2 if count==0 else (PI if rng.randi_range(0,1) else 0.)
			if not _join(doc,corridor,pod,side,"join_"+pod.id):
				error = "No compatible %s face for %s."%[side,pod.id]
				break
			count+=1
		if count!=2 or not connected(doc): continue
		_add(doc,"start","spawn","entry",Vector3.ZERO,Vector3(.6,1.8,.6),-PI/2 if access=="E" else PI/2)
		_add(doc,"flight","stair","tower",Vector3(0,0,-.25),Vector3(1.8,3,4.5))
		_add(doc,"platform","landing","tower",Vector3(0,2.8,3.25),Vector3(3,.2,2.5))
		for dir in [-1,1]:
			_add(doc,"guard_a" if dir<0 else "guard_b","rail","tower",Vector3(dir*1.44,3,3.24),Vector3(2.47,1.1,.08),PI/2)
			_add(doc,"nose_a" if dir<0 else "nose_b","rail","tower",Vector3(dir*1.2,3,2.06),Vector3(.55,1.1,.08))
		_add(doc,"upstairs","spawn","gallery",Vector3.ZERO,Vector3(.6,1.8,.6),PI)
		for room: Dictionary in doc.rooms:
			_add(doc,"lamp_"+room.id,"light",room.id,Vector3(0,room.h-.35,0),Vector3(1.4,.12,.38)).energy = 3.2
			if room.id.begins_with("pod"):
				_kit(doc,"bench_"+room.id,"workbench",room.id,Vector3(1.45,0,1.55))
		var issues_found := issues(doc)
		var failed := false
		for problem in issues_found:
			if problem.blocking:
				error = problem.message
				failed = true
				break
		if not failed: return doc
	return {"error":"Annex · 8 attempts · "+error}
