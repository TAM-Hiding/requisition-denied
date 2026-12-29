extends RefCounted
## Plan-time checks. The exact Otis capsule gets a second check in the live world.
const Plan = preload("res://scripts/builder/plan.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const EPS := .002
const PROFILES := {"Otis":Vector2(.6,1.8),"OP/01":Vector2(.075,.075),"Long stock · broadside":Vector2(1.25,.09),"Loaded carrier · approx":Vector2(1.95,2.3)}

static func _report(out: Array, id: String, message: String, blocking := false) -> void:
	out.append({"id":id,"message":message,"blocking":blocking})

static func _rect(t: Transform3D, w: float, d: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
		var v: Vector3 = t * (p * Vector3(w*.5,0,d*.5))
		pts.append(Vector2(v.x,v.z))
	return pts

static func _area(poly: PackedVector2Array) -> float:
	var a := 0.
	for i in poly.size(): a += poly[i-1].cross(poly[i])
	return absf(a)*.5

static func _covered(foot: PackedVector2Array, y: float, planes: Array) -> float:
	var remaining := [foot]
	for plane: Dictionary in planes:
		if absf(plane.y-y) > .015: continue
		var next := []
		for part: PackedVector2Array in remaining:
			next.append_array(Geometry2D.clip_polygons(part,plane.polygon))
		remaining = next
		if remaining.is_empty(): return 0.
	var missing := 0.
	for p in remaining: missing += _area(p)
	return missing

static func _profile(out: Array, door: Dictionary, width: float, object := "") -> void:
	for profile: String in PROFILES:
		if door.kind == "vent" and profile != "OP/01": continue
		var shape: Vector2 = PROFILES[profile]
		var shortfall := maxf(shape.x-width,shape.y-door.h)
		if shortfall>EPS:
			_report(out,door.id if object=="" else object,"%s · %s%s · %.0f mm clear × %.0f high · short %.0f mm" % [door.name,profile," at "+object if object!="" else "",width*1000,door.h*1000,shortfall*1000])

static func _approach(doc: Dictionary, l: Dictionary, boxes: Array, out: Array) -> void:
	if l.kind=="window": return
	if l.b=="":
		_report(out,l.id,l.name+" · unpaired outside port · pair or remove before Play",true)
		return
	_profile(out,l,l.w)
	var frame: Transform3D = Plan.portal(doc,l)
	var inv := frame.affine_inverse()
	var half: float = l.w*.5
	var wall: float = Plan.get_record(doc,l.a).t*.5
	for b: Dictionary in boxes:
		if b.top < frame.origin.y+EPS or b.base > frame.origin.y+l.h-EPS: continue
		if b.kind in ["spawn","duct","bend","rail","stair"]: continue
		var ext := Rect2()
		var first := true
		for point in b.polygon:
			var p: Vector3 = inv * Vector3(point.x,0,point.y)
			if first: ext = Rect2(Vector2(p.x,p.z),Vector2.ZERO)
			else: ext = ext.expand(Vector2(p.x,p.z))
			first = false
		var depth := maxf(ext.position.y,-ext.end.y)-wall
		if l.kind=="door" and depth < -EPS and ext.position.x<half+l.travel and ext.end.x> -half-l.travel:
			_report(out,b.id,"%s blocks %s leaf travel by %.0f mm" % [b.name,l.name,-depth*1000],true)
		if depth < 1.5 and ext.position.x<half and ext.end.x> -half:
			var gap := maxf(0,maxf(half-ext.end.x,half+ext.position.x))
			_report(out,b.id,"%s · %s approach · %.0f mm remaining · %.0f mm lost" % [b.name,l.name,gap*1000,(l.w-gap)*1000])
			_profile(out,l,gap,b.id)

static func inspect(doc: Dictionary) -> Array:
	var out := []
	var issue: String = Plan.validate(doc)
	if issue=="" : issue = Kit.validate(doc)
	if issue!="":
		_report(out,"",issue,true)
		return out
	out.append_array(Plan.access_issues(doc))
	issue = Plan.overlap(doc)
	if issue!="": _report(out,"",issue,true)
	var planes := []
	var boxes := []
	var arcs := {}
	var berths := {}
	var spawns := 0
	var terminals := 0
	for r: Dictionary in doc.rooms:
		var origin: Transform3D = Plan.frame(doc,r.id)
		var polygon := _rect(origin,r.w+.001,r.d+.001)
		if r.get("shape")=="cylinder":
			polygon.clear()
			for v in Plan.outline(doc,r):
				var pt := origin*Vector3(v.x,0,v.y)
				polygon.append(Vector2(pt.x,pt.z))
			arcs[r.id] = polygon
			if r.get("berths",false):
				const Berths = preload("res://scripts/awakening/berths.gd")
				berths[r.id] = []
				for slot: Array in Berths.reservations(doc,r):
					var size:Vector3 = slot[1]
					var fixture:Transform3D = origin*slot[0].translated_local(Vector3.BACK*size.z*.5)
					berths[r.id].append({"base":fixture.origin.y,"top":fixture.origin.y+size.y,
						"name":slot[2],"polygon":_rect(fixture,size.x,size.z)})
				if berths[r.id].is_empty():
					_report(out,r.id,r.name+" · Wall cradles need 10 m clear diameter and height and room between ribs.",true)
		planes.append({"polygon":polygon,"y":origin.origin.y})
	for l: Dictionary in doc.links:
		if l.b!="" and l.kind in ["door","opening"]:
			var port: Transform3D = Plan.portal(doc,l)
			planes.append({"polygon":_rect(port,l.w,Plan.get_record(doc,l.a).t+.001),"y":port.origin.y})
	for it: Dictionary in doc.items:
		if it.get("mounted","")!="" or LayoutCatalog.DEFINITIONS.get(it.kind,{}).get("marker",false): continue
		var room: Dictionary = Plan.get_record(doc,it.room)
		var pose: Transform3D = Plan.pose(doc,it)
		var size := Vector3(it.w,it.h,it.d)
		if it.kind=="spawn": spawns+=1
		if it.kind=="terminal":
			terminals+=1
			if terminals>1: _report(out,it.id,"Only one administration terminal is supported.",true)
		var base := pose.origin.y
		var dimensions := pose.basis
		if not is_zero_approx(it.get("pitch",0)) or not is_zero_approx(it.get("roll",0)):
			var rotated := AABB(-size*.5,size)
			rotated = Transform3D(Basis.from_euler(Vector3(it.get("pitch",0),0,it.get("roll",0))),Vector3.ZERO)*rotated
			size = rotated.size
			dimensions = Basis(Vector3.UP,room.yaw+it.yaw)
			pose.basis = dimensions
		if it.y+size.y>room.h+.001 or it.y<-.001:
			_report(out,it.id,"%s · outside floor/ceiling by %.0f mm" % [it.name,1000*maxf(-it.y,it.y+size.y-room.h)],true)
		var foot := _rect(pose,size.x,size.z)
		for berth: Dictionary in berths.get(room.id,[]):
			if base+size.y<=berth.base+EPS or base>=berth.top-EPS: continue
			if Geometry2D.intersect_polygons(foot,berth.polygon).size():
				_report(out,it.id,it.name+" · inside a "+berth.name,true)
				break
		if arcs.has(room.id) or it.get("floating",false):
			var boundary:PackedVector2Array = arcs[room.id] if arcs.has(room.id) else _rect(Plan.frame(doc,room.id),room.w,room.d)
			var lost := _covered(foot,0.,[{"polygon":boundary,"y":0.}])
			if lost>.00005:
				_report(out,it.id,"%s · %.1f cm² outside room wall" % [it.name,lost*10000],true)
		var box: Dictionary = {"floating":it.get("floating",false),"id":it.id,"name":it.name,"kind":it.kind,"polygon":foot,"base":base,"top":base+size.y,"pose":pose,"size":size}
		if it.kind in ["landing","workbench"] or it.kind.begins_with("fabrication_table"):
			planes.append({"polygon":foot,"y":base+size.y})
		if it.kind=="horizontal_stock_rack":
			var occupied := LayoutCatalog.occupied_box(it.kind)
			var center := occupied.get_center()*size
			box.polygon = _rect(pose.translated_local(Vector3(center.x,0,center.z)),occupied.size.x*size.x,occupied.size.z*size.z)
		boxes.append(box)
	if spawns==0: _report(out,"","Add an Otis start or choose a checked play point.")
	for l: Dictionary in doc.links: _approach(doc,l,boxes,out)
	for i in boxes.size():
		var b: Dictionary = boxes[i]
		if not b.floating and b.kind not in ["landing","beam","rail","duct","bend","light"]:
			var missing := _covered(b.polygon,b.base,planes)
			if missing > .00005:
				_report(out,b.id,"%s · %.1f cm² unsupported at +%.3f m" % [b.name,missing*10000,b.base],b.kind!="spawn")
		var service := PackedVector2Array()
		if b.kind in ["lockers","storage_cabinet"]:
			service = _rect(b.pose.translated_local(Vector3(0,0,-b.size.z*.5-.4)),b.size.x,.8)
			if _covered(service,b.base,planes)>.001: _report(out,b.id,b.name+" · 800 mm service apron is not clear of the wall")
		for j in boxes.size():
			if i==j: continue
			var other: Dictionary = boxes[j]
			if other.top<b.base+EPS or b.top<other.base+EPS: continue
			if not service.is_empty() and other.kind!="spawn" and Geometry2D.intersect_polygons(service,other.polygon).size():
				_report(out,other.id,other.name+" · inside 800 mm service apron of "+b.name)
			if i<j or b.kind in ["rail","duct","bend","stair"] or other.kind in ["rail","duct","bend","stair"]: continue
			if b.kind=="spawn" and other.kind=="spawn": continue
			for overlap in Geometry2D.intersect_polygons(b.polygon,other.polygon):
				if _area(overlap)>.00004:
					var start: bool = b.kind=="spawn" or other.kind=="spawn"
					_report(out,b.id,"%s × %s · %.1f cm² occupied overlap"%[b.name,other.name,_area(overlap)*10000],not start)
	return out
