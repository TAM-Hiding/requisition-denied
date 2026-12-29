extends RefCounted
## Builder geometry contract. Only plain JSON data goes into a design.
## +Y up. Clear-room centres lie on the surveyed floor. Every link's
## face, offset, sill and thickness are specified by owner A exactly once.

const SIDES := ["E","W","S","N"]
const NORMAL := {"E":Vector3.RIGHT,"W":Vector3.LEFT,"S":Vector3.BACK,"N":Vector3.FORWARD}
const WAKE_PLANT := ["conduit","cradle","mount"]
const SPARES := {"left_arm":"Left arm","right_arm":"Right arm","left_leg":"Left leg","right_leg":"Right leg","ankle":"Ankle drive","grip":"Heavy grip"}
const PLANT := ["conduit","cradle","mount","spawn","terminal","light","column","beam","partition","landing","stair","rail","duct","bend","stock","gun","probe","receiver","pack"]
const EPS := .001 # Face tolerance in metres.
const FRAME := .06

static func blank() -> Dictionary:
	return {"format":"rd-department","version":1,"catalog":1,"id":"plan-" + Crypto.new().generate_random_bytes(8).hex_encode(),
		"name":"Untitled department","floors":[{"id":"ground","name":"Ground","y":0.0}],"rooms":[],"links":[],"items":[]}

static func room(id:String, x:float, z:float, w:=6.0, d:=6.0, h:=6.0, floor_id:="ground") -> Dictionary:
	return {"id":id,"name":"Room","floor":floor_id,"x":x,"z":z,"yaw":0.0,"w":w,"d":d,"h":h,"t":.2,"slab":.2}

static func item(id:String, kind:String, room_id:String, x:float, y:float, z:float, w:=1.0, h:=1.0, d:=1.0) -> Dictionary:
	return {"id":id,"name":kind.capitalize(),"kind":kind,"room":room_id,"x":x,"y":y,"z":z,"yaw":0.0,"w":w,"h":h,"d":d}

static func link(id:String, a:String, b:String, side:String, offset:=0.0, w:=2.4, h:=3.0, kind:="door") -> Dictionary:
	return {"id":id,"name":kind.capitalize(),"a":a,"b":b,"side":side,"offset":offset,
		"w":w,"h":h,"sill":0.0,"kind":kind,"open":false,"travel":w*.5+.04}

static func get_record(doc:Dictionary, id:String) -> Dictionary:
	for key in ["rooms","floors","links","items"]:
		for r:Dictionary in doc[key]:
			if r.id == id: return r
	return {}

static func frame(doc:Dictionary, room_id:String) -> Transform3D:
	var r := get_record(doc,room_id)
	if r.is_empty(): return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3.UP,r.yaw),Vector3(r.x,get_record(doc,r.floor).y,r.z))

static func pose(doc:Dictionary, obj:Dictionary) -> Transform3D:
	var angles := Vector3(obj.get("pitch",0),obj.yaw,obj.get("roll",0))
	return frame(doc,obj.room) * Transform3D(Basis.from_euler(angles),Vector3(obj.x,obj.y,obj.z))

static func facing(yaw:float, side:String) -> Vector3:
	return Basis(Vector3.UP,yaw) * NORMAL[side]

static func side_of(doc:Dictionary, id:String, normal:Vector3) -> String:
	var r := get_record(doc,id)
	for side:String in SIDES:
		if facing(r.yaw,side).is_equal_approx(normal): return side
	return ""

static func axis(side:String) -> Vector3:
	return Vector3.BACK if side in ["E","W"] else Vector3.RIGHT

static func half_span(r:Dictionary, side:String) -> float:
	return (r.d if side in ["E","W"] else r.w)*.5

static func half_depth(r:Dictionary, side:String) -> float:
	return (r.w if side in ["E","W"] else r.d)*.5

static func portal(doc:Dictionary, l:Dictionary) -> Transform3D:
	var r := get_record(doc,l.a)
	var at:Vector3 = NORMAL[l.side]*(half_depth(r,l.side)+r.t*.5) + axis(l.side)*l.offset + Vector3.UP*l.sill
	return frame(doc,l.a)*Transform3D(Basis.looking_at(-NORMAL[l.side],Vector3.UP),at)

## Face overlap in A coordinates. u follows positive X or Z, even on the
## opposite side. y is above A's floor. B may sit on another datum.
static func joint(doc:Dictionary, a:Dictionary, side:String, b:Dictionary, bridge_skins:=false) -> Dictionary:
	if a.id==b.id: return {}
	var other := side_of(doc,b.id,-facing(a.yaw,side))
	if other=="": return {}
	var delta := frame(doc,a.id).affine_inverse()*frame(doc,b.id).origin
	var gap := delta.dot(NORMAL[side])-half_depth(a,side)-half_depth(b,other)
	if absf(gap-a.t)>EPS and absf(gap-b.t)>EPS:
		# Free-standing rooms can have facing wall skins that overlap without
		# a compatible portal. Give that overlap to one solid wall too.
		if not bridge_skins or gap<maxf(a.t,b.t) or gap>=a.t+b.t: return {}
	var center := delta.dot(axis(side))
	var lo := maxf(-half_span(a,side),center-half_span(b,other))
	var hi := minf( half_span(a,side),center+half_span(b,other))
	var bottom := maxf(0,delta.y)
	var top := minf(a.h,delta.y+b.h)
	if hi-lo<EPS or top-bottom<EPS: return {}
	return {"side":other,"lo":lo,"hi":hi,"bottom":bottom,"top":top,"gap":gap}

static func neighbor(doc:Dictionary, id:String, side:String, offset:=0.0) -> String:
	var a := get_record(doc,id)
	for b:Dictionary in doc.rooms:
		var j := joint(doc,a,side,b)
		if not j.is_empty() and offset>=j.lo-EPS and offset<=j.hi+EPS: return b.id
	return ""

## The same surveyed polygon drives both slab faces, every arc panel,
## Builder clearance, picking and the runtime room test. The first and
## last points close on the tangent face when the room has a doorway.
const FACETS := 72

static func throat(doc:Dictionary, r:Dictionary) -> Dictionary:
	for l:Dictionary in doc.links:
		if r.id!=l.a and r.id!=l.b: continue
		if l.b=="" and l.kind!="window": continue
		var local := frame(doc,r.id).affine_inverse()*portal(doc,l)
		var normal := local.basis.z * (1.0 if r.id==l.a else -1.0)
		return {"normal":normal,"half":l.w*.5+.32,"link":l}
	return {}

static func outline(doc:Dictionary, r:Dictionary) -> PackedVector2Array:
	var radius:float = r.w*.5
	var port := throat(doc,r)
	var edge := PackedVector2Array()
	var n:Vector3 = port.get("normal",Vector3.RIGHT)
	var axis := Vector2(n.x,n.z).normalized()
	var cut := 0.
	if not port.is_empty():
		cut = asin(clampf(port.half/radius,0.,1.))
		edge.append(axis*radius+axis.orthogonal()*-port.half)
	for i in range(FACETS+int(not port.is_empty())):
		edge.append(axis.rotated(cut+(TAU-cut*2)*i/FACETS)*radius)
	if not port.is_empty(): edge.append(axis*radius+axis.orthogonal()*port.half)
	return edge

static func inside_room(r:Dictionary, local:Vector3, edge:=PackedVector2Array()) -> bool:
	if local.y<-.08 or local.y>=r.h: return false
	if r.get("shape","box")!="cylinder":
		return local.x>=-r.w*.5 and local.x<r.w*.5 and local.z>=-r.d*.5 and local.z<r.d*.5
	var at := Vector2(local.x,local.z)
	return Geometry2D.is_point_in_polygon(at,edge) if not edge.is_empty() else at.length()<=r.w*.5

# JSON validation before all derived geometry. No resource or script paths.
const REQUIRED := {
	"floors":["id","name","y"],
	"rooms":["id","name","floor","x","z","yaw","w","h","d","t","slab"],
	"links":["id","name","a","b","side","offset","w","h","sill","kind","open","travel"],
	"items":["id","name","kind","room","x","y","z","yaw","w","h","d"]
}
const LIMIT := {"floors":32,"rooms":96,"items":2000,"links":384}
const STRING_FIELDS := ["id","name","floor","a","b","kind","side","room","group","mounted","recipe","notes","shape","slot","spare","finish"]
const ROOM_OPTIONS := ["shape","wake","window","berths"]
const ITEM_OPTIONS := ["vx","vy","vz","floating","spare","finish","slot"]
const OPTIONAL := ["pitch","roll","group","energy","charge","recipe","mounted"]

static func _number(value:Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value) and absf(value)<=10000.0

static func _valid_id(value:Variant) -> bool:
	if not value is String or value.length()>96 or value.is_empty(): return false
	for c:String in value:
		if not ("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-").contains(c): return false
	return true

static func _shape(record:Dictionary, key:String, hint:String) -> String:
	for field:String in REQUIRED[key]:
		if not record.has(field): return "%s · missing %s" % [hint,field]
	for field in record:
		var v:Variant = record[field]
		if field not in REQUIRED[key] and field!="notes" and not (key=="items" and (field in OPTIONAL or field in ITEM_OPTIONS)) and not (key=="rooms" and field in ROOM_OPTIONS):
			return "%s · unknown field %s" % [hint,field]
		if field in STRING_FIELDS:
			if not v is String or v.length()>512 or (field=="name" and v.strip_edges().is_empty()):
				return "%s · invalid %s" % [hint,field]
			if field=="recipe" and not _valid_id(v): return "%s · invalid recipe" % hint
			if field=="group" and v!="" and not _valid_id(v): return "%s · invalid group" % hint
		elif field in ["open","floating","wake","berths"]:
			if typeof(v)!=TYPE_BOOL: return "%s · %s must be true or false" % [hint,field]
		elif not _number(v) and not (field=="charge" and typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(v)):
			return "%s · %s must be finite and within ±10000" % [hint,field]
		elif field in ["w","d","h","t","slab"] and (v<.005 or v>200):
			return "%s · %s outside 0.005–200 m" % [hint,field]
	if key=="rooms":
		if record.get("shape","box") not in ["box","cylinder"]: return "%s · unknown room shape" % hint
		if record.get("shape")=="cylinder" and (absf(record.d-record.w)>EPS or record.w<2.):
			return "%s · use equal W and D of at least 2 m for a cylinder" % hint
		if record.get("berths",false) and record.get("shape")!="cylinder": return "%s · berth rails require a cylinder" % hint
		if record.get("window",8.)<1. or record.get("window",8.)>120.:
			return "%s · set the free drift window to 1–120 s" % hint
		if minf(record.w,record.d)<.25: return "%s · w and d must be at least 250 mm" % hint
		if minf(record.t,record.slab)<.04: return "%s · t and slab must be at least 40 mm" % hint
		if record.h<.1: return "%s · h must be at least 100 mm" % hint
	if key=="items":
		if record.has("slot") and record.kind!="mount" or record.kind=="mount" and not SPARES.has(record.get("slot","")):
			return "%s · choose a known fixture slot" % hint
		if record.has("spare") and (record.kind!="stock" or not SPARES.has(record.spare)):
			return "%s · unknown spare" % hint
		if record.has("spare") and record.get("recipe")!="solid_block_130mm":
			return "%s · a spare kit needs a 130 mm block carrier" % hint
		if record.kind in ["mount","cradle"]:
			var envelope := Vector3(.36,.88,.42) if record.kind=="mount" else Vector3(1.6,.85,.76)
			if not envelope.is_equal_approx(Vector3(record.w,record.h,record.d)):
				return "%s · use the standard protective housing" % hint
		if record.has("finish"):
			var prefix:String = {"stud":"steel_rod_","ram":"round_tube_"}.get(record.finish,"")
			if record.kind!="stock" or prefix=="" or not record.get("recipe","").begins_with(prefix) or record.has("spare"):
				return "%s · use a steel rod for studs or round tubing for actuators" % hint
		if record.kind in WAKE_PLANT or record.get("floating",false) and record.kind=="spawn":
			if not is_zero_approx(record.get("pitch",0.)) or not is_zero_approx(record.get("roll",0.)):
				return "%s · install upright" % hint
		if record.kind=="conduit" and (absf(record.w-record.d)>EPS or record.w<.055 or record.w>.24 or record.h<.4):
			return "%s · conduit width and depth must match at 55–240 mm" % hint
		if record.has("floating") or record.has("vx") or record.has("vy") or record.has("vz"):
			if record.kind not in ["spawn","stock"]: return "%s · only stock or a start can float" % hint
			var velocity := Vector3(record.get("vx",0),record.get("vy",0),record.get("vz",0))
			if velocity.length()>1. or not record.get("floating",false) and not velocity.is_zero_approx():
				return "%s · enable floating before adding drift up to 1 m/s" % hint
		if record.kind not in PLANT and not LayoutCatalog.DEFINITIONS.has(record.kind):
			return "%s · unknown kind %s" % [hint,record.kind]
		if record.get("charge",0)<0 or record.get("charge",0)>12000: return "%s · charge outside pack range" % hint
		if record.get("energy",1)<0 or record.get("energy",1)>1000: return "%s · invalid lamp energy" % hint
		if record.kind in ["duct","bend"]:
			if minf(record.w,record.h)<.08: return "%s · duct w and h must be at least 80 mm" % hint
			if record.kind=="bend" and absf(record.w-record.d)>EPS: return "%s · bend needs equal w and d" % hint
		if record.kind=="stair" and (record.h/record.d>.8 or record.w<.8):
			return "%s · stair needs 0.8 m clear width and at least %.3f m run" % [hint,record.h/.8]
		if record.kind=="rail" and record.h<.15: return "%s · rail needs at least 150 mm height" % hint
	return ""

static func validate(doc:Dictionary) -> String:
	if not doc.get("format") is String or doc.get("format")!="rd-department": return "Department · unsupported format"
	for key in ["version","catalog"]:
		if not _number(doc.get(key)) or (doc[key]!=1 and not (key=="version" and doc[key]==2)): return "Department · unsupported %s" % key
	if not _valid_id(doc.get("id")): return "Department · invalid id"
	for key in doc:
		if key not in ["version","catalog","id","name","format","floors","rooms","items","links","seed","type","generator","notes"]:
			return "Department · unknown field %s" % key
		if key in ["type","notes"] and (not doc[key] is String or doc[key].length()>2048): return "Department · invalid %s" % key
		if key in ["generator","seed"] and (typeof(doc[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(doc[key])):
			return "Department · invalid %s" % key
	if not doc.get("name") is String or doc.name.strip_edges().is_empty() or doc.name.length()>256:
		return "Department · invalid name"
	var ids := {doc.id:"document"}
	for key:String in REQUIRED:
		if not doc.get(key) is Array or doc[key].size()>LIMIT[key]: return "Department · invalid or too many %s" % key
		var i := 0
		for r in doc[key]:
			if not r is Dictionary or not _valid_id(r.get("id")): return "%s[%d] · invalid id" % [key,i]
			var hint := "%s/%s" % [key,r.id]
			if ids.has(r.id): return "%s · duplicate id" % hint
			ids[r.id] = key
			var problem := _shape(r,key,hint)
			if problem!="": return problem
			if doc.version==1 and key in ["rooms","items"]:
				if r.get("kind") in WAKE_PLANT: return "%s · requires plan v2" % hint
				for field in (ROOM_OPTIONS if key=="rooms" else ITEM_OPTIONS):
					if r.has(field): return "%s · %s requires plan v2" % [hint,field]
			i += 1
	if doc.floors.is_empty(): return "Department · missing floor datum"
	var wake := ""
	for r:Dictionary in doc.rooms:
		if r.get("wake",false):
			if wake!="": return "%s · only one wake room per department" % r.id
			wake = r.id
		if ids.get(r.floor)!="floors": return "%s · unknown floor %s" % [r.id,r.floor]
	var occupied := {}
	var service := ""
	for r:Dictionary in doc.items:
		if ids.get(r.room)!="rooms": return "%s · unknown room %s" % [r.id,r.room]
		if r.kind=="cradle":
			if service!="": return "%s · one personal service cradle per test" % r.id
			service = r.id
		if (r.kind in ["mount","cradle"] or r.has("spare")) and r.room!=wake:
			return "%s · personal service requires a wake room" % r.id
		if r.get("floating",false) and r.room!=wake: return "%s · enable zero gravity on this room first" % r.id
		if r.get("mounted","")!="":
			if r.kind!="pack" or ids.get(r.mounted)!="items" or get_record(doc,r.mounted).kind!="receiver":
				return "%s · mounted receiver %s is missing" % [r.id,r.mounted]
			if occupied.has(r.mounted): return "%s · receiver %s already occupied by %s" % [r.id,r.mounted,occupied[r.mounted]]
			occupied[r.mounted] = r.id
	for l:Dictionary in doc.links:
		if ids.get(l.a)!="rooms" or (l.b!="" and ids.get(l.b)!="rooms") or l.a==l.b:
			return "%s · invalid a/b room references (%s, %s)" % [l.id,l.a,l.b]
		if l.side not in SIDES: return "%s · unknown side %s" % [l.id,l.side]
		if l.kind not in ["door","window","opening","vent"]: return "%s · unknown opening kind %s" % [l.id,l.kind]
		var issue := _join_issue(doc,l)
		if issue!="": return "%s · %s" % [l.id,issue]
	for room:Dictionary in doc.rooms:
		if room.get("shape")!="cylinder": continue
		var used := false
		for l:Dictionary in doc.links:
			if room.id!=l.a and room.id!=l.b: continue
			if used: return "%s · a cylinder supports one tangent opening" % room.id
			used = true
			var t := frame(doc,room.id).affine_inverse()*portal(doc,l)
			if absf(t.origin.dot(t.basis.x))>EPS or l.w+.8>room.w:
				return "%s · centre the opening and allow 400 mm either side" % l.id
			if l.b!="" and get_record(doc,l.a).get("shape")=="cylinder" and get_record(doc,l.b).get("shape")=="cylinder":
				return "%s · join cylinders through a flat bay" % l.id
	return _interference(doc)

static func _join_issue(doc:Dictionary, l:Dictionary) -> String:
	var a := get_record(doc,l.a)
	var reach:float = l.w*.5+FRAME
	var span := half_span(a,l.side)
	if l.sill<0: return "sill must be above or on the floor"
	if l.sill+l.h+FRAME>a.h+EPS: return "head framing short by %.1f mm" % ((l.sill+l.h+FRAME-a.h)*1000)
	if absf(l.offset)+reach>span+EPS: return "jamb framing short by %.1f mm" % ((absf(l.offset)+reach-span)*1000)
	if l.kind=="door":
		if minf(l.w,l.h)<.25: return "door requires a clear opening of at least 250 mm"
		if a.t<.09: return "door needs 90 mm wall pocket"
		if l.travel<l.w*.5+.01-EPS: return "leaf travel short by %.1f mm" % ((l.w*.5+.01-l.travel)*1000)
		var missing:float = absf(l.offset)+l.w*.5+l.travel-span
		if missing>EPS: return "leaf pocket short by %.1f mm" % (missing*1000)
	if l.b=="": return ""
	var b := get_record(doc,l.b)
	var j := joint(doc,a,l.side,b)
	if j.is_empty() or absf(j.gap-a.t)>EPS:
		return "%s face must oppose %s %s across %.1f mm" % [b.id,a.id,l.side,a.t*1000]
	var shortfall := maxf(j.lo-(l.offset-reach),l.offset+reach-j.hi)
	if shortfall>EPS: return "%s jamb framing short by %.1f mm" % [b.id,shortfall*1000]
	if l.sill<j.bottom-EPS: return "%s sill below receiving floor by %.1f mm" % [b.id,(j.bottom-l.sill)*1000]
	if l.sill+l.h+FRAME>j.top+EPS: return "%s head framing short by %.1f mm" % [b.id,(l.sill+l.h+FRAME-j.top)*1000]
	return ""

static func _interference(doc:Dictionary) -> String:
	var slots := []
	for l:Dictionary in doc.links:
		var t := portal(doc,l)
		var half:float = l.w*.5 + (maxf(FRAME,l.travel) if l.kind=="door" else FRAME)
		for saved:Dictionary in slots:
			if absf(saved.normal.dot(t.basis.z))<.99999: continue
			var delta:Vector3 = t.origin-saved.point
			if absf(delta.dot(t.basis.z))>EPS: continue
			if absf(delta.dot(t.basis.x))>=half+saved.half-EPS: continue
			if delta.y>=saved.height+FRAME*2-EPS or delta.y<=-l.h-FRAME*2+EPS: continue
			return "%s · opening or leaf travel overlaps %s" % [l.id,saved.id]
		slots.append({"id":l.id,"normal":t.basis.z,"point":t.origin,"height":l.h,"half":half})
	return ""

static func _projection(r:Dictionary, dir:Vector3) -> float:
	var v := Basis(Vector3.UP,-r.yaw)*dir
	return (absf(v.x)*r.w+absf(v.z)*r.d)*.5

## Oriented separating axes. The roof and the upstairs floor each own a
## distinct slab. A shared exterior vertical wall needs only one thickness.
static func overlap(doc:Dictionary) -> String:
	for i in doc.rooms.size():
		var a:Dictionary = doc.rooms[i]
		var at := frame(doc,a.id)
		for n in i:
			var b:Dictionary = doc.rooms[n]
			var bt := frame(doc,b.id)
			var delta := bt.origin-at.origin
			if delta.y>=a.h+a.slab+b.slab-EPS or -delta.y>=b.h+a.slab+b.slab-EPS: continue
			var gap := -INF
			for dir:Vector3 in [at.basis.x,at.basis.z,bt.basis.x,bt.basis.z]:
				gap = maxf(gap,absf(dir.dot(delta))-_projection(a,dir)-_projection(b,dir))
			if gap>=a.t+b.t-EPS: continue
			var common := false
			for side:String in SIDES:
				if not joint(doc,a,side,b).is_empty():
					common = true
					break
			if common: continue
			# Two bays may meet only at a corner of a shared partition.
			if gap>=maxf(a.t,b.t)-EPS and side_of(doc,b.id,at.basis.x)!="": continue
			return "%s and %s · room shells overlap by %.1f mm" % [a.id,b.id,(maxf(a.t,b.t)-gap)*1000]
	return ""

## Move the full plane, including any bay joined across this side. Moving
## parts stay registered to their surveyed world position unless mounted
## against the moving face. Only publish a complete valid transaction.
static func resize(doc:Dictionary, id:String, side:String, amount:float) -> String:
	if side not in SIDES or not _number(amount): return "%s · invalid wall movement" % id
	var start := get_record(doc,id)
	if not start.has("floor"): return "%s · missing room" % id
	var staged := doc.duplicate(true)
	var frontier := [id]
	var movers := {id:side}
	var normal := facing(start.yaw,side)
	while not frontier.is_empty():
		var current := get_record(doc,frontier.pop_front())
		for other:Dictionary in doc.rooms:
			if movers.has(other.id): continue
			var match_info := joint(doc,current,movers[current.id],other)
			if not match_info.is_empty():
				movers[other.id] = match_info.side
				frontier.append(other.id)
	for owner:String in movers:
		var r := get_record(staged,owner)
		var wall:String = movers[owner]
		var shift := amount*normal.dot(facing(r.yaw,wall))
		var move := normal*amount*.5
		var delta:Vector3 = NORMAL[wall]*shift*.5
		var old_depth := half_depth(r,wall)
		var dimension := "w" if wall in ["E","W"] else "d"
		if r[dimension]+shift<.25: return "%s · %s wall leaves less than 250 mm" % [owner,wall]
		r[dimension] += shift
		# A cylindrical face movement changes the diameter, retaining the
		# opposite tangent. Validation checks all dependent joints together.
		if r.get("shape")=="cylinder": r["d" if dimension=="w" else "w"] = r[dimension]
		r.x += move.x
		r.z += move.z
		for obj:Dictionary in staged.items:
			if obj.room!=owner: continue
			var point := Vector3(obj.x,obj.y,obj.z)
			var extent := _projection(obj,NORMAL[wall])
			if absf(point.dot(NORMAL[wall])+extent-old_depth)<EPS and obj.kind!="spawn":
				# Keep the opposite end of a straight wall duct in place.
				if obj.kind=="duct" and absf(facing(obj.yaw,"S").dot(NORMAL[wall]))>.99999:
					obj.d += shift
					point += delta
				else:
					point += delta*2
			obj.x = point.x-delta.x
			obj.z = point.z-delta.z
		for l:Dictionary in staged.links:
			if l.a==owner: l.offset -= axis(l.side).dot(delta)
	var issue := validate(staged)
	if issue=="": issue = overlap(staged)
	if issue!="": return "Cannot move %s %s · %s. Cancel or unlink the dependent feature." % [id,side,issue]
	for field in ["rooms","items","links"]: doc[field] = staged[field]
	return ""

static func _target(id:String, label:String, point:Vector3, normal:=Vector3.UP) -> Dictionary:
	var up := Vector3.FORWARD if absf(normal.y)>.99 else Vector3.UP
	return {"owner":id,"label":label,"point":point,"normal":normal,
		"frame":Transform3D(Basis.looking_at(-normal,up),point)}

static func _port(id:String, label:String, point:Vector3, normal:Vector3, kind:String,
		clear:Vector2, mates:Array, occupied:bool, approach:float) -> Dictionary:
	var s := _target(id,label,point,normal)
	s.merge({"kind":kind,"clear":clear,"mates":mates,"occupied":occupied,"approach":approach})
	return s

## A snap list is rebuilt from the current design. Stable owner IDs and
## labels break ties independently of dictionary insertion order.
static func snaps(doc:Dictionary, ports_only:=false) -> Array:
	var points := []
	for r:Dictionary in doc.rooms:
		if ports_only: break
		var t := frame(doc,r.id)
		points.append(_target(r.id,"Floor centre",t.origin))
		for side:String in SIDES:
			var outward := facing(r.yaw,side)
			var mid := t.origin+outward*half_depth(r,side)
			points.append(_target(r.id,side+" edge midpoint",mid,outward))
			points.append(_target(r.id,side+" face",mid+Vector3.UP*r.h*.5,outward))
			if side in ["E","W"] and r.get("shape")!="cylinder":
				for sign_z in [-1,1]:
					points.append(_target(r.id,side+" corner "+("N" if sign_z<0 else "S"),mid+t.basis.z*r.d*.5*sign_z))
	for l:Dictionary in doc.links:
		var p := portal(doc,l)
		var s := _port(l.id,"Opening centre",p.origin+Vector3.UP*l.h*.5,
			p.basis.z,l.kind,Vector2(l.w,l.h),[l.kind],l.b!="",maxf(.35,l.w*.5))
		s["motion"] = l.travel if l.kind=="door" else 0.0
		s["room"] = l.a
		points.append(s)
		if not ports_only: points.append(_target(l.id,"Opening sill",p.origin,p.basis.z))
		if l.kind=="vent":
			var wall:float = get_record(doc,l.a).t*.5
			for peer:String in [l.a,l.b]:
				if peer=="": continue
				var n := p.basis.z*(-1.0 if peer==l.a else 1.0)
				var mouth := _port(l.id,"Vent mouth",s.point+n*wall,n,"vent",s.clear,["duct"],false,.15)
				mouth.room = peer
				points.append(mouth)
	for obj:Dictionary in doc.items:
		if ports_only and obj.kind not in ["stair","duct","bend","landing"]: continue
		var t := pose(doc,obj)
		var size := Vector3(obj.w,obj.h,obj.d)
		if not ports_only:
			points.append(_target(obj.id,"Column axis" if obj.kind=="column" else "Base centre",t.origin))
			points.append(_target(obj.id,"Top plane",t.origin+t.basis.y*size.y))
		for n:Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			if not ports_only: points.append(_target(obj.id,"Base edge",t*(size*n*.5),t.basis*n))
			if obj.kind=="landing":
				var cap := _port(obj.id,"Landing edge",t*(size*n*.5+Vector3.UP*size.y),t.basis*n,"landing",
					Vector2(size.z if n.x!=0 else size.x,2),["stair"],false,.65)
				points.append(cap)
		if obj.kind=="stair":
			points.append(_port(obj.id,"Lower stair datum",t*Vector3(0,0,-size.z*.5),-t.basis.z,"stair",
				Vector2(size.x,2),["landing","floor"],false,size.x))
			points.append(_port(obj.id,"Upper stair datum",t*Vector3(0,size.y,size.z*.5),t.basis.z,"stair",
				Vector2(size.x,2),["landing","floor"],false,size.x))
		if obj.kind in ["duct","bend"]:
			for n:Vector3 in [Vector3.FORWARD,Vector3.RIGHT if obj.kind=="bend" else Vector3.BACK]:
				points.append(_port(obj.id,"Duct end",t*(n*size*.5+Vector3.UP*size.y*.5),t.basis*n,"duct",
					Vector2(size.x,size.y),["vent","duct"],false,.15))
	_register_ports(points)
	return points

## Index the mating surfaces in metre space, so reconnecting and undo
## derive fresh occupancy without action history or scene-path tokens.
static func _register_ports(points:Array) -> void:
	var index := {}
	for slot:Dictionary in points:
		if slot.get("kind","") not in ["duct","vent","landing","stair"] or slot.label=="Opening centre": continue
		var key := Vector3i((slot.point/EPS).round())
		if index.has(key):
			for other:Dictionary in index[key]:
				if other.owner==slot.owner or slot.normal.dot(other.normal)>-.99999: continue
				var error := match_issue(slot,other)
				if error!="":
					if not slot.occupied: slot.issue = error
					if not other.occupied: other.issue = error
					continue
				slot.occupied = true
				other.occupied = true
				other.peer = slot.owner
				slot.peer = other.owner
				slot.erase("issue")
				other.erase("issue")
				break
		else: index[key] = []
		index[key].append(slot)

static func match_issue(first:Dictionary, second:Dictionary) -> String:
	if not first.has("kind") or not second.has("kind"): return "Choose two ports"
	if first.owner==second.owner: return "A port cannot connect to its own owner"
	if first.occupied or second.occupied: return "Connection is already occupied"
	if second.kind not in first.mates or first.kind not in second.mates: return "Incompatible port types"
	if first.normal.dot(second.normal)>-.99999: return "Ports must face each other"
	if first.kind=="stair" or second.kind=="stair":
		var excess:float = first.clear.x-second.clear.x if first.kind=="stair" else second.clear.x-first.clear.x
		if excess>EPS: return "Landing short by %.1f mm" % (excess*1000)
	elif first.clear.distance_to(second.clear)>EPS: return "Clear dimensions differ"
	var miss:float = first.point.distance_to(second.point)
	if miss>EPS: return "Connection offset %.1f mm" % (miss*1000)
	return ""

## Advisory installation checks. Interior duct discharge is intentional.
## Only a termination against a wall needs a matching ventilator.
static func access_issues(doc:Dictionary) -> Array:
	var warnings := []
	var fits := {}
	for obj:Dictionary in doc.items:
		if obj.kind not in ["rail","stair","landing","beam","duct","bend","partition","column"]: continue
		var t := pose(doc,obj)
		fits[obj.id] = {"r":obj,"t":t,"inv":t.affine_inverse()}
	for slot:Dictionary in snaps(doc,true):
		if slot.has("issue"):
			_note(warnings,slot.owner,"%s · %s" % [slot.label,slot.issue])
		elif not slot.occupied and slot.label=="Duct end":
			var room_id:String = fits[slot.owner].r.room
			var r := get_record(doc,room_id)
			var local:Vector3 = frame(doc,room_id).affine_inverse()*slot.point
			var side := side_of(doc,room_id,slot.normal)
			if side!="" and absf(local.dot(NORMAL[side])-half_depth(r,side))<.02:
				_note(warnings,slot.owner,"Duct end at %s wall needs a matching vent" % side)
	for id:String in fits:
		var rec:Dictionary = fits[id].r
		if rec.kind not in ["stair","landing"]: continue
		var room_info := get_record(doc,rec.room)
		var t:Transform3D = fits[id].t
		if rec.kind=="stair":
			var top := t*Vector3(0,rec.h,rec.d*.5)
			var span:Vector3 = t.basis.x*rec.w*.5
			var supported := false
			var clear:float = room_info.h-rec.h-rec.y
			var limit:String = rec.room
			for fixture:Dictionary in fits.values():
				var part:Dictionary = fixture.r
				if part.kind=="landing":
					supported = supported or (_on_deck(fixture,top+span) and _on_deck(fixture,top-span))
				if part.kind in ["beam","duct","bend","landing","rail","partition"] and part.room==rec.room:
					for sample in range(11):
						var step := t*Vector3(0,rec.h*sample*.1,rec.d*(sample*.1-.5))
						var u:Vector3 = fixture.inv*step
						if absf(u.x)>part.w*.5+EPS or absf(u.z)>part.d*.5+EPS: continue
						if part.kind=="landing" and absf(u.y-part.h)<.02: continue
						if u.y>part.h: continue
						if -u.y<clear:
							clear = maxf(-u.y,0)
							limit = part.id
			if not supported: _note(warnings,id,"Upper stair datum lacks full landing width at %.3f m" % top.y)
			if clear<1.80:
				_note(warnings,id,"Otis headroom at %s · %.0f mm clear · %.0f mm short" % [limit,clear*1000,(1.80-clear)*1000])
		else:
			_check_rails(warnings,doc,fits,room_info,rec,t)
	return warnings

static func _note(warnings:Array, id:String, message:String) -> void:
	warnings.append({"id":id,"message":id+" · "+message,"blocking":false})

static func _on_deck(fixture:Dictionary, point:Vector3) -> bool:
	var p:Vector3 = fixture.inv*point
	var deck:Dictionary = fixture.r
	return absf(p.x)<=deck.w*.5+.003 and absf(p.z)<=deck.d*.5+.003 and absf(p.y-deck.h)<.003

## Sample exposed edges for guard coverage or an intentionally clear
## stair mouth. A warning is deliberately distinct from a physical veto.
static func _check_rails(warnings:Array, doc:Dictionary, fits:Dictionary, r:Dictionary, deck:Dictionary, t:Transform3D) -> void:
	if deck.y+deck.h<.6: return
	var inv := frame(doc,r.id).affine_inverse()
	for side:String in SIDES:
		var span := half_span(deck,side)
		var samples := clampi(ceili(span*10),2,48)
		var missed := 0
		for i in samples:
			var x := (float(i)+.5)*2.0/samples-1.0
			var edge:Vector3 = t*(NORMAL[side]*half_depth(deck,side)+axis(side)*span*x+Vector3.UP*deck.h)
			var at := inv*edge
			if minf(r.w*.5-absf(at.x),r.d*.5-absf(at.z))<.18: continue
			var protected := false
			for part:Dictionary in fits.values():
				var p:Vector3 = part.inv*edge
				var item:Dictionary = part.r
				if item.kind=="rail" and absf(p.y)<.05 and absf(p.x)<item.w*.5+.05 and absf(p.z)<.15 and item.h>=.85:
					protected = true
				if item.kind=="stair" and absf(p.y-item.h)<.025 and absf(p.x)<item.w*.5+.07 and absf(p.z-item.d*.5)<.04:
					protected = true
				if item.kind=="landing" and item.id!=deck.id and _on_deck(part,edge): protected = true
				if protected: break
			if not protected: missed+=1
		if missed>0: _note(warnings,deck.id,"%s edge · about %.0f mm without a guard" % [side,missed*span*2000/samples])
