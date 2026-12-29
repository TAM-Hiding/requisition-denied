extends RefCounted
## Each bin entry is a real design article. The production history owns
## consumed IDs until the test ends, so a cold load cannot mint more steel.
const ROUND := "round_tube_800mm"
const BOX := "square_tube_750mm"
const SHORT := "round_tube_400mm"
const SQ := "square_tube_400mm"
const PIN := "steel_rod_350mm"
const FLAT := "flat_bar_320mm"
const MATERIALS := {
	ROUND:"Round tube · 800 mm", BOX:"Square tube · 750 mm", SHORT:"Round tube · 400 mm",
	SQ:"Square tube · 400 mm", PIN:"Steel rod · 350 mm", FLAT:"Flat bar · 320 mm"
}
const RECIPES := {
	"left_arm":[SHORT,PIN], "right_arm":[SHORT,PIN], "grip":[SQ,PIN],
	"left_leg":[BOX,PIN], "right_leg":[BOX,PIN], "ankle":[FLAT,PIN],
	"lift_left":[ROUND,BOX], "lift_right":[ROUND,BOX]
}
const CLASS := {"lift_left":"left_leg","lift_right":"right_leg","grip":"left_arm"}
const NAMES := {
	"left_arm":"L · Forearm", "right_arm":"R · Forearm", "grip":"L · Power grip",
	"left_leg":"L · Shin", "right_leg":"R · Shin", "ankle":"L · Ankle",
	"lift_left":"L · Lift leg", "lift_right":"R · Lift leg"
}
const INDEX := ["left_arm","right_arm","left_leg","right_leg","lift_left","lift_right","grip","ankle"]
var bins := []
var work := []
var articles := {}

static func slot(kind:String) -> String:
	return CLASS.get(kind,kind)

static func catalog(doc:Dictionary) -> Dictionary:
	var found := {}
	for item:Dictionary in doc.items:
		if item.kind=="stock" and not item.has("spare") and MATERIALS.has(item.get("recipe","")):
			found[item.id]=item.recipe
	return found

func setup(doc:Dictionary) -> void:
	articles=catalog(doc)

static func serial(index:int) -> String:
	return "FAB-%03d" % (index+1)

static func validate(doc:Dictionary, data:Dictionary, kinds:Dictionary) -> String:
	if data.get("version")==1:
		return "Unexpected press data." if data.has("bins") or data.has("work") else ""
	if not data.get("bins") is Array or not data.get("work") is Array or data.work.size()>20:
		return "Invalid service press history."
	var available:=catalog(doc)
	if not doc.items.any(func(row): return row.kind=="cradle") and (data.bins or data.work):
		return "No service press for this stock."
	for id in data.bins:
		if not id is String or not available.erase(id): return "Unknown or duplicate feedstock."
	for i in data.work.size():
		var job:Variant=data.work[i]
		if not job is Dictionary or not job.get("kind") is String or not RECIPES.has(job.kind) or not job.get("inputs") is Array:
			return "Unrecognised fabrication order."
		var recipe:Array=RECIPES[job.kind]
		if job.inputs.size()!=recipe.size(): return "Missing materials."
		for j in recipe.size():
			var id:Variant=job.inputs[j]
			if not id is String or available.get(id)!=recipe[j]: return "Incorrect or reused stock."
			available.erase(id)
		kinds[serial(i)]=job.kind
	return ""

static func committed(data:Dictionary) -> Array:
	var ids:Array=data.get("bins",[]).duplicate()
	for job in data.get("work",[]): ids.append_array(job.inputs)
	return ids

static func validate_owners(data:Dictionary) -> String:
	for id in committed(data.wake.service):
		var uid:String=data.items[id]
		var row:Dictionary=data.entities.records[uid]
		if row.where!="world" or not row.frozen:
			return "Press stock still in use."
		for bolt in data.connections.bolts:
			if uid in [bolt.a,bolt.b,bolt.root]: return "Fastened press stock."
		for record in data.entities.records.values():
			if record.get("probe",{}).get("support","")==uid: return "Probe attached to press stock."
	return ""

func ingredients(kind:String) -> Array:
	var result:=[]
	for recipe in RECIPES[kind]:
		for id in bins:
			if articles[id]==recipe and id not in result:
				result.append(id)
				break
	return result

func counts() -> Dictionary:
	var summary:={}
	for id in bins:
		var r:String=articles[id]
		summary[r]=summary.get(r,0)+1
	return summary

func fabricate(kind:String) -> String:
	var used:=ingredients(kind)
	if used.size()!=RECIPES[kind].size(): return ""
	var name:=serial(work.size())
	for id in used: bins.erase(id)
	work.append({"kind":kind,"inputs":used})
	return name

func can_load(s, item) -> bool:
	if not is_instance_valid(item) or not item is InteractableObject or not item.is_inside_tree(): return false
	var id:String=item.get_meta("design_id","")
	if not articles.has(id) or item.has_meta("press_owned") or item.fastened or item.has_meta(CraneRigging.ATTACHED_META): return false
	if item.equipment_owner!=null or item.storage_owner!=null or item.get_meta("stock_recipe","")!=articles[id]: return false
	if s.world.builder_items.get(id)!=item: return false
	var held:bool=s.actor.placement.is_grabbing() and s.actor.placement._grab==item
	if held:
		if item.global_position.distance_to(s.cradle.global_position)>2.35: return false
	else:
		if item.state!=InteractableObject.State.WORLD or item.freeze or item.support_carrier!=null: return false
		var p:Vector3=s.cradle.to_local(item.global_position)
		if absf(p.x)>.91 or p.z<.375 or p.z>1.99 or p.y<-.02 or p.y>.82 or item.linear_velocity.length()>.4: return false
	for probe in s.world.builder_items.values():
		if probe is ObservationProbe and probe.support==item: return false
	return true

func nearby(s) -> Array:
	var ids:=[]
	for id in articles:
		if can_load(s,s.world.builder_items[id]): ids.append(id)
	ids.sort()
	return ids

func feed(s,ids:Array) -> int:
	if not s.docked or s.busy or not s.on_pad(): return 0
	var loaded:=0
	for id in ids:
		if not articles.has(id): continue
		var body:InteractableObject=s.world.builder_items[id]
		if not can_load(s,body): continue
		if s.actor.placement.is_grabbing() and s.actor.placement._grab==body:
			s.actor.placement.cancel()
			s.actor.placement.set_input_suspended(false)
		if body.state!=InteractableObject.State.WORLD: continue
		_store(s,body)
		bins.append(id)
		loaded+=1
	return loaded

# Keep the authored body's stable record for the Builder graph. Its live
# physics, interactions and visuals retire when the press takes ownership.
func _store(s,body:InteractableObject) -> void:
	body.set_meta("press_owned",true)
	body.freeze=true
	body.linear_velocity=Vector3.ZERO
	body.angular_velocity=Vector3.ZERO
	body.collision_layer=0
	body.collision_mask=0
	body.process_mode=Node.PROCESS_MODE_DISABLED
	body.hide()
	body.global_transform=s.cradle.global_transform.translated_local(Vector3(0,.25,-.14))
	body.sleeping=true

func restore(s,data:Dictionary) -> void:
	bins=data.get("bins",[]).duplicate()
	work=data.get("work",[]).duplicate(true)
	for id in committed(data): _store(s,s.world.builder_items[id])
