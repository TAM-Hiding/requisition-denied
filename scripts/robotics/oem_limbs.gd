class_name OemLimbs
extends RefCounted
## OEM metrology uses the outside mounting face as Y=0. The shoulder
## cartridge turns a common Y-axis spar into the hanging (+Z) arm frame.
const Formed := preload("res://scripts/visual/formed.gd")
const Link := preload("res://scripts/robotics/oem_link.gd")
const Starter := preload("res://scripts/visual/starter_limbs.gd")
const Fork := preload("res://scripts/robotics/fork.gd")
const W := [.100,.160,.220]
const T := [.012,.016,.020]
const H := [.049,.105,.146]
const SIDE := Basis(Vector3.UP,PI*.5)
const TOP := Basis(Vector3.RIGHT,-PI*.5)
const ADHESION_N := 160.0

static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for spec: Array in [
		["arm",2,"MA-2","Service arm",17.0,180,25,Vector3(.35,.19,.81),Vector3(.04,.09,.32)],
		["arm",3,"MA-3","Gantry arm",43.0,550,110,Vector3(.54,.27,1.19),Vector3(.07,.125,.48)],
		["leg",2,"LS-2","Stride leg",20.0,240,140,Vector3(.18,1.05,.42),Vector3(0,.46,.015)],
		["leg",3,"LD-3","Digitigrade leg",69.0,880,480,Vector3(.31,1.54,.92),Vector3(0,.68,.055)],
		["leg",1,"LR-1","Radial leg",2.8,32,24,Vector3(.10,.32,.46),Vector3(0,.134,.166)]]:
		var tier: int = spec[1]
		var arm: bool = spec[0]=="arm"
		for hand: int in ([0] if tier==1 else [1,-1]):
			var side := "left" if hand<0 else "right"
			var suffix := "radial" if tier==1 else "%d_%s" % [tier,side]
			var title := str(spec[2]) + (" " if tier==1 else "-"+side.left(1).to_upper()+" ") + str(spec[3])
			var row := VehicleCatalog.item("oem_"+spec[0]+"_"+suffix,spec[0],title,spec[4],spec[7])
			var mass_center: Vector3 = spec[8]
			mass_center.x *= hand
			var size: Vector3 = spec[7]
			var base := Vector3(-size.x*.5,0,-size.z*.5)
			if arm:
				base.x = -size.x*.365 if hand>0 else -size.x*.635
				base.z = -.5*W[tier-1]
			elif tier == 1:
				base.z = -.05
			row.merge({"stage":tier,"handedness":hand,"power_w":float(spec[5]),"center_of_mass":mass_center,
				"rating":"%d kg %s" % [spec[6],"payload" if arm else "support"],
				"interface":"%d mm square · %d mm land" % [roundi(1000*W[tier-1]),roundi(1000*T[tier-1])],
				"description":title+" · motorized linkage · "+("parallel grip" if arm else "support leg"),
				"bounds":AABB(base,size),"load_kg":spec[6]},true)
			if tier==1: row.description += " · radial mount only · use an outrigger frame"
			result.append(row)
	return result

# Side-mounted Wayfarer pattern. Use the existing MA-2 bearing datums
# and link IDs so the regular fabrication and persistence paths apply.
static func wayfarer_arms() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hand: int in [-1,1]:
		var side := "left" if hand<0 else "right"
		var title := "AW-2-%s Wayfarer arm" % side.left(1).to_upper()
		var size := Vector3(.72,.19,.49)
		var entry := VehicleCatalog.item("oem_arm_wayfarer_"+side,"arm",title,10.,size)
		entry.merge({"stage":2,"handedness":hand,"power_w":165.,"load_kg":18.,"arm_family":"WA-1","service_class":1,
			"rating":"18 kg payload","interface":"160 mm square · 16 mm land",
			"center_of_mass":Vector3(-.234*hand,.09,.098),
			"bounds":AABB(Vector3(-.64 if hand>0 else -.08,0,-.08),size),
			"description":title+" · WA-1 · six axes · fingered hand · side mount · +Z forward"},true)
		result.append(entry)
	return result

## All launch arms use the same service plate as the original AW-2.
## The stage describes bolt geometry, separately from electrical class.
static func starter_arms() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for spec: Array in [
		["PA-1","Precision",6.,105.,3.,"slow fine jaws","3 kg payload"],
		["GA-1","Grappler",10.,2000.,225.,"8 m drum · shoulder fairlead","2.2 kN line limit"],
		["TA-1","Technician",8.,210.,6.,"powered tool collet","6 kg tool"],
		["RA-1","Reach",12.,245.,12.,"600 mm telescoping stroke","12 → 4 kg payload"],
		["MA-1","Magnetic",11.,310.,20.,"ferrous pickup · releases without power","20 kg ferrous"]]:
		for hand: int in [-1,1]:
			var side := "left" if hand<0 else "right"
			var id := "oem_arm_%s_%s" % [String(spec[0]).to_lower().replace("-",""),side]
			var title := "%s-%s %s arm" % [spec[0],side.left(1).to_upper(),spec[1]]
			var size := Vector3(.80 if spec[0]=="GA-1" else .72,.19,.49)
			var row := VehicleCatalog.item(id,"arm",title,spec[2],size)
			row.merge({"stage":2,"handedness":hand,"arm_family":spec[0],"service_class":1,
				"power_w":spec[3],"load_kg":spec[4],"rating":spec[6],"interface":"160 mm square · 16 mm land",
				"center_of_mass":Vector3(-.234*hand,.09,.098),
				"bounds":AABB(Vector3(-.64 if hand>0 else .64-size.x,0,-.08),size),
				"description":title+" · "+spec[5]+" · side mount · +Z forward"},true)
			result.append(row)
	return result

static func spring_legs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hand: int in [1,-1]:
		var side := "right" if hand>0 else "left"
		var title := "LD-2-%s Springheel leg" % side.left(1).to_upper()
		var size := Vector3(.16,1.05,.42)
		var entry := VehicleCatalog.item("oem_leg_ld2_"+side,"leg",title,21.,size)
		entry.merge({"stage":2,"handedness":hand,"service_class":1,"power_w":720.,"load_kg":130.,
			"rating":"130 kg support","interface":"160 mm square · 16 mm land",
			"center_of_mass":Vector3(0,.46,.015),"bounds":AABB(Vector3(-.08,0,-.21),size),
			"description":title+" · high step · spring-assisted jump · 6 rad/s"+_trial("LD-2"),
			"leg_family":"LD-2","sole":Vector2(.142,.256),"torque_nm":610.,"speed_rad":6.},true)
		result.append(entry)
	return result

const WAYFARER := [
	preload("res://scenes/character/upper_arm.tscn"),
	preload("res://scenes/character/forearm.tscn"),
	preload("res://scenes/character/hand.tscn")]

static func _wayfarer_skin(link: Node3D,index: int,hand: int) -> void:
	# Retarget the stock shoulder, elbow and hand scenes to +Y spars.
	# Only the axial span changes between Otis and the service bearings.
	var shell := WAYFARER[index].instantiate() as Node3D
	shell.set("side",hand)
	shell.basis = Basis(Vector3.FORWARD,Vector3.DOWN,Vector3.LEFT)
	shell.scale.y = [.30/.275,.264/.31,1.][index]
	link.add_child(shell)
	if index==1: return
	var s := Formed.new()
	_cross_bearing(s,.049 if index==0 else .033)
	s.rod(Vector3.UP*.007,Vector3.UP*.026,.033,&"machined",.003)
	s.rod(Vector3.UP*.023,Vector3.UP*.029,.034,&"yellow",.001)
	s.fit(link,"Trunnion","aw2_%d" % index)

## Map the actual Wayfarer skins to local +Y along the link. Variant
## silhouettes change across the side plates, rods, boot and toe guard.
const BOOT := [
	preload("res://scenes/character/thigh.tscn"),
	preload("res://scenes/character/shin.tscn"),
	preload("res://scenes/character/foot.tscn")]

static func _leg_skin(link: Node3D,key: String,entry: Dictionary,index: int) -> void:
	var variant := String(entry.leg_family)
	var side: int = entry.handedness
	if variant=="LD-2" and index==1:
		Starter.spring_shin(link,side)
		return
	var shell := BOOT[index].instantiate() as Node3D
	var width := 1.0
	if variant=="LW-1": width = .82
	if variant=="LW-3": width = 1.15
	shell.set("side",side)
	shell.basis = Basis(Vector3.RIGHT,PI)
	if index==2:
		shell.scale = Vector3(entry.sole.x/.134,.086/.0895,entry.sole.y/.254)
		shell.position.z = .035-.058*shell.scale.z
	else:
		shell.scale = Vector3(width,.410/(.43 if index==0 else .42),width)
	link.add_child(shell)
	if MachineSkin.cached(link,"LimbTrim",key): return
	var s := Formed.new()
	if index==2:
		# Raised heel bridge carries the ankle above the offset tread.
		s.round_box(Vector3(0,.017,-.011),Vector3(.078,.035,.056),&"machined",.006)
		for face: float in [-1.,1.]:
			var cap := Vector3.BACK*.046*face
			s.rod(cap*.43,cap,.021,&"cast",.002)
			s.rod(cap,cap*1.08,.014,&"yellow",.001,10)
		if variant=="LW-2H":
			# Reinforced cuff and high-visibility heel on the standard pad.
			s.shell(Vector3(0,.036,-.056),Vector3(.106,.034,.039),&"yellow",.011,.003,TOP)
			s.rod(Vector3.RIGHT*side*.039,Vector3.RIGHT*side*.066,.027,&"graphite",.002)
			s.rod(Vector3.RIGHT*side*.064,Vector3.RIGHT*side*.070,.019,&"yellow",.002,12)
		if variant=="LW-3":
			s.shell(Vector3(0,.044,.125),Vector3(.148,.089,.026),&"service_green",.018,.005,TOP)
	else:
		if index==0:
			s.rod(Vector3.DOWN*.063,Vector3.DOWN*.039,.047*width,&"machined",.004)
			s.rod(Vector3.DOWN*.048,Vector3.DOWN*.043,.049*width,&"yellow",.001)
			for face: float in [-1.,1.]:
				var cap := Vector3.BACK*.065*face*width
				s.rod(cap*.55,cap,.031*width,&"slate",.002)
				s.rod(cap,cap*1.06,.023*width,&"machined",.002)
				s.rod(cap*1.06,cap*1.12,.012*width,&"yellow",.001,8)
		if variant=="LW-2H":
			_sprint_drive(s,side,index)
		elif variant=="LW-3":
			s.shell(Vector3(side*.056,.196,0),Vector3(.087,.238,.032),&"service_green",.024,.005,SIDE)
			for edge: float in [-1.,1.]:
				var offset := Vector3(edge*.044,0,-.058)
				s.rod(offset+Vector3.UP*.105,offset+Vector3.UP*.331,.012,&"machined",.002)
				s.rod(offset+Vector3.UP*.080,offset+Vector3.UP*.224,.019,&"cast",.003)
		else:
			var base := Vector3(side*.050*width,.178,.012)
			s.shell(base,Vector3(.054,.124,.013),&"machined",.012,.003,SIDE)
			var marks := 1 if variant=="LW-1" else 2
			for j in marks:
				s.block(base+Vector3(side*.008,j*.014-.007,0),Vector3(.004,.008,.039),&"yellow")
	s.fit(link,"LimbTrim",key)

# Outboard reduction housing and finned oil cooler. All detail stays
# inside the same 160 mm flange width, with no added contact proxies.
static func _sprint_drive(s: Formed,side: int,index: int) -> void:
	var outboard := Vector3.RIGHT*side
	var end := outboard*.067
	s.rod(outboard*.050,end,.051,&"graphite",.004,24)
	s.rod(end,outboard*.075,.047,&"yellow",.002,24)
	s.rod(outboard*.074,outboard*.078,.027,&"machined",.001,12)
	for i in 6:
		var screw := outboard*.075+Vector3.UP.rotated(Vector3.RIGHT,TAU*i/6.)*.037
		s.rod(screw,screw+outboard*.003,.004,&"graphite",.0005,6)
	var plate := outboard*(.064 if index==0 else .049)+Vector3(0,.184,.009)
	s.shell(plate,Vector3(.082,.216,.024),&"slate",.020,.004,SIDE)
	var fins := plate+outboard*.012
	for i in 7:
		s.block(fins+Vector3.UP*(i*.015-.055),Vector3(.005,.006,.068),&"machined")
	for sign_z: float in [-1.,1.]:
		var rail := plate+Vector3.BACK*sign_z*.046
		s.rod(rail-Vector3.UP*.089,rail+Vector3.UP*.089,.009,&"yellow",.002,12)
		for sign_y: float in [-1.,1.]:
			var cap := rail+Vector3.UP*sign_y*.078
			s.rod(cap,cap+Vector3.UP*sign_y*.016,.012,&"graphite",.001,12)
	s.block(fins+Vector3.UP*.069,Vector3(.006,.014,.054),&"yellow")

# Reference measurements from the RF-II trials, not gait multipliers.
# Sprint uses the separate 72-tick B.7.5 acceptance run.
static func _trial(family: String) -> String:
	var mps: float = {"LW-1":.228,"LW-2":.670,"LW-3":.216,"LW-2H":3.644,"LD-2":.505}[family]
	return "\nRF-II + BP-II S trial · %.2f m/s · %.0f%% of Otis" % [mps,mps*25.]

static func wayfarer_legs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for spec: Array in [
		[2,"Wayfarer",22.,360.,165.,Vector2(.154,.260),510.,3.4],
		[1,"Scout",14.,210.,85.,Vector2(.116,.211),290.,4.],
		[3,"Shop",32.,540.,245.,Vector2(.186,.315),810.,2.5],
		["2H","Wayfarer Sprint",24.,3000.,180.,Vector2(.154,.260),720.,24.]]:
		for hand: int in [1,-1]:
			var side := "right" if hand>0 else "left"
			var family := "LW-%s" % spec[0]
			var title := "%s-%s %s leg" % [family,side.left(1).to_upper(),spec[1]]
			var size := Vector3(maxf(.16,spec[5].x),1.05,.42)
			var entry := VehicleCatalog.item("oem_leg_lw%s_%s" % [str(spec[0]).to_lower(),side],"leg",title,spec[2],size)
			entry.merge({"stage":2,"handedness":hand,"power_w":spec[3],"load_kg":spec[4],
				"rating":"%d kg support" % spec[4],"interface":"160 mm square · 16 mm land",
				"center_of_mass":Vector3(0,.46,.015),"bounds":AABB(Vector3(-size.x*.5,0,-.21),size),
				"description":title+" · three-axis hip · knee · two-axis ankle",
				"leg_family":family,"sole":spec[5],"torque_nm":spec[6],"speed_rad":spec[7]},true)
			if family=="LW-2H":
				entry.description += " · high-speed reduction · 24 rad/s · 720 Nm · 3 kW per leg"
			if family=="LW-3": entry.description += " · reinforced"
			entry.description += _trial(family)
			result.append(entry)
	return result

const LEG_LIMIT := Vector3(25.,35.,30.)

static func leg_stops(family: String) -> Vector3:
	if family=="LW-3": return Vector3(18.,23.,20.)
	if family in ["LW-2","LW-2H"]: return Vector3(22.,30.,25.)
	return LEG_LIMIT

static func leg_angles(leg: VehicleModule,angles: Vector3) -> void:
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	if not rig.has("leg_angles"):
		if angles.is_zero_approx(): return
		for i in [0,rig.joints.size()-1]:
			var link: Link = rig.joints[i]
			if link.hinge.is_valid(): link.bind_spatial()
	var travel := leg_stops(rig.family)
	rig.leg_angles = angles.clamp(-travel,travel)

static func _chain(arm: bool,tier: int) -> Dictionary:
	# Nominal angle and signed travel to the extremes of the pose control.
	if arm:
		return {"lengths":[.451,.410] if tier==3 else [.30,.264],"neutral":[-8.0,42.0,-12.0],"travel":[14.0,40.0,-22.0]}
	match tier:
		1:
			var a := rad_to_deg(atan2(.18,.030))
			var b := rad_to_deg(atan2(.18,.185))
			return {"lengths":[Vector2(.18,.03).length(),Vector2(.18,.185).length()],"neutral":[a,b-a,-b],"travel":[12.0,-17.0,5.0]}
		3:
			return {"lengths":[.555,.590,.363],"neutral":[33.0,-74.0,67.0,-26.0],"travel":[19.0,-33.0,26.0,-12.0]}
	return {"lengths":[.410,.410],"neutral":[16.0,-32.0,16.0],"travel":[14.0,-28.0,14.0]}

static func build(body: VehicleModule, entry: Dictionary) -> void:
	var tier: int = entry.stage
	var arm: bool = entry.kind == "arm"
	var hand: int = entry.handedness
	body.rated_capacity_kg = entry.load_kg
	body.configure_power(entry)
	var width: float = W[tier-1]
	var depth: float = T[tier-1]
	var rise: float = H[tier-1]
	var r: float = [.022,.052,.084][tier-1]
	body.collider(Vector3.UP*depth*.5, Vector3(width,depth,width))
	body.get_child(-1).set_meta(&"oem_pad",true)
	# The flange and actuator base remain one rigid service cartridge.
	# Each moving link has its own solver body and attachment geometry.
	body.collider(Vector3.UP*(rise+depth)*.5,Vector3(1.65*r,rise-depth,1.65*r))
	_base(body,tier,width,depth,rise)
	var chain := _chain(arm,tier)
	var wayfarer := entry.has("arm_family")
	var family: String = entry.get("arm_family","")
	var specialist := wayfarer and family!="WA-1"
	if wayfarer:
		chain.neutral = [-75.,28.,20.]
		chain.travel = [5.,24.,-20.]
	var joints: Array[Node3D] = []
	var weights := masses(tier,arm,entry.mass)
	if body.definition != null:
		body.definition.mass_kg = weights[0]
		body.definition.properties[&"center_of_mass_local"] = Vector3.UP*rise*.5
	for i in chain.neutral.size():
		var joint := Link.new()
		joint.name = "Pivot%d" % i
		joint.set_meta(&"oem_cartridge",body)
		joint.definition = ObjectDefinition.new()
		var serial := String(body.definition.object_id) if body.definition else "Preview"
		joint.definition.object_id = "%s-L%d" % [serial,i]
		joint.definition.display_name = "%s · link %d" % [entry.title,i+1]
		joint.definition.mass_kg = weights[i+1]
		joint.definition.mobility = ObjectDefinition.Mobility.MOVABLE
		body.add_child(joint)
		joints.append(joint)
		var key: String = "%s_%d" % [entry.recipe,i]
		if i < chain.lengths.size():
			var length: float = chain.lengths[i]
			if specialist and i==1: Starter.forearm(joint,family,hand)
			elif wayfarer: _wayfarer_skin(joint,i,hand)
			elif entry.has("leg_family"):
				_leg_skin(joint,key,entry,i)
			else: _spar(joint,key,tier,hand,r,length,i,arm)
			# Keep both bearing caps in the contact envelope but expose only
			# the structural yoke between them to bolts and seam discovery.
			var guard := .8*r
			_shape(joint,Vector3.UP*length*.5,Vector3(r*1.90,length-2*guard,r*1.72))
			for station in [guard*.5,length-guard*.5]:
				_shape(joint,Vector3.UP*station,Vector3(r*1.84,guard,r*1.66),false)
		elif arm and specialist:
			Starter.endpoint(joint,family,hand)
			joint.set_meta(&"no_fasteners",true)
		elif arm:
			if wayfarer: _wayfarer_skin(joint,i,hand)
			else: _gripper(joint,key,r,hand)
			joint.set_meta(&"no_fasteners",true)
			_shape(joint,Vector3.UP*1.45*r,Vector3(2*r,2.9*r,2*r),false)
		else:
			if entry.has("leg_family"): _leg_skin(joint,key,entry,i)
			else: _foot(joint,key,tier,r)
	var datum := Marker3D.new()
	datum.name = "GripCenter" if arm else "SoleCenter"
	datum.position = Vector3.UP*2.55*r if arm else Vector3(0,[.056,.086,.123][tier-1],[0.0,.035,.050][tier-1])
	var tip: Node3D = joints.back()
	tip.add_child(datum)
	if not arm:
		var pad: Vector3 = [Vector3(.064,.028,.064),Vector3(.136,.050,.245),Vector3(.278,.080,.410)][tier-1]
		if entry.has("sole"):
			pad.x = entry.sole.x
			pad.z = entry.sole.y
		_shape(tip,datum.position-Vector3.UP*pad.y*.5,pad)
		tip.set_meta(&"sole",true)
	body.set_meta(&"oem_rig",{"chain":chain,"joints":joints,"arm":arm,"hand":hand,"datum":datum,
		"targets":[],"angles":chain.neutral.duplicate(),"error_deg":0.0,"contacts":0})
	if not arm:
		var rig: Dictionary = body.get_meta(&"oem_rig")
		rig.family = entry.get("leg_family",["LR-1","LS-2","LD-3"][tier-1])
		rig.sole = entry.get("sole",[Vector2(.064,.064),Vector2(.136,.245),Vector2(.278,.410)][tier-1])
		rig.torque_nm = entry.get("torque_nm",[86.,420.,2300.][tier-1])
		rig.speed_rad = entry.get("speed_rad",3.)
	if wayfarer:
		body.set_meta(&"wayfarer_arm",true)
		var rig: Dictionary = body.get_meta(&"oem_rig")
		rig.family = family
		if family=="GA-1":
			rig.fairlead = Starter.fairlead(body,hand)
			rig.hoist = body.get_node("HoistExit")
		if family=="RA-1":
			rig.sleeves = Starter.sleeves(joints[1])
			_shape(joints[1],Vector3(0,.244,0),Vector3(.06,.040,.06),false)
			rig.guard = joints[1].get_child(-1)
			rig.extension = 0.
			rig.extension_goal = 0.
		_enable(rig)
	pose(body,0.0)

static func masses(tier: int,arm: bool,total: float) -> Array[float]:
	var weights: Array[float] = [.28,.30,.25,.17]
	if tier == 3 and not arm:
		weights.assign([.22,.24,.22,.16,.16])
	for i in weights.size(): weights[i] *= total
	return weights

static func limits(tier: int,arm: bool,index: int) -> Vector2:
	var chain := _chain(arm,tier)
	var angle: float = chain.neutral[index]
	var travel: float = absf(chain.travel[index])
	if not arm and tier == 2:
		# LS-2 walking envelope. Keep the service pose and neutral geometry unchanged.
		return [Vector2(-10,42),Vector2(-72,0),Vector2(-10,42)][index]
	return Vector2(angle-travel,angle+travel)

static func anchor(tier: int,arm: bool,index: int) -> Transform3D:
	if index == 0:
		return Transform3D(Basis(Vector3.RIGHT,PI*.5) if arm else Basis.IDENTITY,Vector3(0,H[tier-1],.01 if tier==1 else 0.0))
	return Transform3D(Basis.IDENTITY,Vector3.UP*_chain(arm,tier).lengths[index-1])

static func _axis(rig: Dictionary) -> Vector3:
	return Vector3.FORWARD*rig.hand if rig.arm else Vector3.RIGHT

## Off-tree previews use the same frame convention as the hinge solver.
## Live poses are commands only. Never teleport the links through obstacles.
static func pose(body: VehicleModule,value: float, initialize := false) -> void:
	if body.module_kind==&"fork": return
	if (body.is_inside_tree() and not initialize) or not body.has_meta(&"oem_rig"): return
	var rig: Dictionary = body.get_meta(&"oem_rig")
	var local := Transform3D.IDENTITY
	for i in rig.joints.size():
		var angle := deg_to_rad(float(rig.chain.neutral[i])+clampf(value,-1,1)*float(rig.chain.travel[i]))
		local = local*anchor(body.stage,rig.arm,i)
		if i==2 and rig.has("extension"): local.origin += local.basis.y * REACH_STROKE * rig.extension
		local.basis *= Basis(_axis(rig),angle)
		rig.joints[i].transform = body.global_transform*local if body.is_inside_tree() else local

static func rebind(body: VehicleModule,graph: FasteningSystem) -> void:
	if body.module_kind==&"fork":
		Fork.rebind(body,graph)
		return
	if not body.has_meta(&"oem_rig"): return
	var rig: Dictionary = body.get_meta(&"oem_rig")
	var previous: PhysicsBody3D = body
	for i in rig.joints.size():
		var child: Link = rig.joints[i]
		child.top_level = true
		if rig.arm:
			rig.graph = graph
			if rig.has("swing"): _rotor(child,body.stage,graph)
		# Reflected gearbox inertia keeps small, light links stable under load.
		if not rig.arm:
			var inertia: float = [0.065,0.5,3.5][body.stage-1]
			if rig.family=="LW-1": inertia = .29
			child.inertia = Vector3.ONE*inertia + child.attachment_inertia(graph)
		var root := graph.physics_root(previous) if graph else previous
		var relative := root.global_transform.affine_inverse()*previous.global_transform
		child.mount = anchor(body.stage,rig.arm,i)
		child.axis = _axis(rig)
		child.range_deg = span(rig,body.stage,i)
		child.bind_hinge(root,relative*child.mount)
		if i==2 and rig.has("extension"):
			rig.rail = child.socket
			_guide(child,rig,true)
		elif rig.has("swing") and i != 1: child.bind_spatial()
		if rig.has("leg_angles") and (i==0 or i==rig.joints.size()-1): child.bind_spatial()
		previous = child

# The original three IDs also serve as the bodies for the spatial chain.
# Widen the two bearings only on demand, keeping the service hinges and
# their load paths intact on older builds until a spatial command arrives.
const EXTRA_STOPS := Vector3(70,82,155)

static func span(rig: Dictionary,tier: int,index: int) -> Vector2:
	if rig.has("swing"):
		if index==1: return limits(tier,true,index)
		return Vector2(-80,80) if index==0 else Vector2(-125,125)
	return limits(tier,rig.arm,index)

# Reflected motor and reduction train inertia, with attached stock's
# parallel-axis contribution. Without this a loaded jaw oscillates against
# the small bearing's bare inertia, shaking the optical mount.
static func _rotor(link: Link,tier: int,graph: FasteningSystem) -> void:
	link.inertia = Vector3.ONE*(.13 if tier==2 else .72)+link.attachment_inertia(graph)

static func _enable(rig: Dictionary) -> void:
	if rig.has("swing"): return
	rig.swing = Vector3.ZERO
	rig.actual_swing = Vector3.ZERO
	for i in 3:
		var link: Link = rig.joints[i]
		_rotor(link,link.get_meta(&"oem_cartridge").stage,rig.get("graph"))
		if i==1: continue
		link.range_deg = span(rig,0,i)
		if link.hinge.is_valid(): link.bind_spatial()

static func extra(arm: VehicleModule,axes: Vector3,delta: float) -> void:
	if axes.is_zero_approx(): return
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	_enable(rig)
	if rig.targets.is_empty(): rig.targets = rig.angles.duplicate()
	rig.swing = (rig.swing+axes*delta*55.).clamp(-EXTRA_STOPS,EXTRA_STOPS)

static func home(arm: VehicleModule) -> void:
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	if rig.has("swing"): rig.swing = Vector3.ZERO
	rig.targets = rig.chain.neutral.duplicate()

static func _bearing(rig: Dictionary,i: int,target: float) -> Basis:
	var bend: float = rig.swing.x if i==0 else rig.swing.y
	var roll: float = 0. if i==0 else rig.swing.z
	return Basis.from_euler(Vector3(bend,roll,-target*rig.hand)*PI/180.,EULER_ORDER_ZXY)

# Global GripCenter goal. The shoulder-local spar runs along Y, with
# mirrored Z yaw and an X trunnion. At fixed elbow flexion the wrist
# center traces a circle about shoulder X, then about shoulder Z.
static func direct(arm: VehicleModule,goal: Transform3D,orientation := 1.,probe := false) -> float:
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var frame := arm.global_transform*anchor(arm.stage,true,0)
	var local := frame.affine_inverse()*goal
	if not local.is_finite(): return INF
	if not probe: _enable(rig)
	var a: float = rig.chain.lengths[0]
	var b: float = rig.chain.lengths[1]
	var tip: float = rig.datum.position.y
	var h := float(rig.hand)
	var point := local.origin
	if orientation > 0.: point -= local.basis.y*tip
	else: b += tip
	var elbow := clampf(acos(clampf((point.length_squared()-a*a-b*b)/(2.*a*b),-1.,1.)),deg_to_rad(2.),deg_to_rad(82.))
	var y := a+b*cos(elbow)
	var pitch := clampf(asin(clampf(point.z/y,-1.,1.)),deg_to_rad(-70.),deg_to_rad(70.))
	var yaw := deg_to_rad(float(rig.angles[0]))
	if Vector2(point.x,point.y).length_squared()>.000001:
		yaw = clampf(atan2(h*point.x,point.y)-atan2(b*sin(elbow),y*cos(pitch)),deg_to_rad(-80.),deg_to_rad(80.))
	var upper := Basis(Vector3.FORWARD,h*yaw)*Basis(Vector3.RIGHT,pitch)
	var lower := upper*Basis(Vector3.FORWARD,h*elbow)
	var wrist := Vector3.ZERO
	if orientation>0.:
		wrist = (lower.inverse()*local.basis).orthonormalized().get_euler(EULER_ORDER_ZXY)*180./PI
	var swing := Vector3(rad_to_deg(pitch),wrist.x,wrist.y).clamp(-EXTRA_STOPS,EXTRA_STOPS)
	var roll := clampf(-h*wrist.z,-125.,125.)
	var bearing := Basis.from_euler(Vector3(swing.y,swing.z,-roll*h)*PI/180.,EULER_ORDER_ZXY)
	var predicted := upper.y*a + lower.y*float(rig.chain.lengths[1]) + (lower*bearing).y*tip
	if probe:
		# A dock requires an oriented grip, even when two solutions
		# coincide at the wrist. Never wake a bearing in a dry run.
		if (lower*bearing).get_rotation_quaternion().angle_to(local.basis.get_rotation_quaternion()) > .08: return INF
	else:
		rig.swing = swing
		rig.targets = [rad_to_deg(yaw),clampf(rad_to_deg(elbow),2.,82.),roll]
	return predicted.distance_to(local.origin)

## RA-1 guide. Pivot2 is both a spherical wrist and a bounded prismatic
## bearing. Keep its original link/serial, including for attached cargo.
const REACH_STROKE := .600
const REACH_SPEED := .34
const REACH_FORCE := 245.

# Reuse the same RID, locking only travel along the guide. A zero-speed
# motor would drift as the chassis pitches. This lock bears load at the
# measured offset until a new powered stroke starts.
static func _guide(wrist: Link,rig: Dictionary,locked: bool) -> void:
	rig.locked = locked
	wrist.socket = rig.rail
	if locked:
		wrist.socket = wrist.socket.translated_local(Vector3.UP * rig.extension * REACH_STROKE)
	wrist.bind_spatial()
	if locked: return
	var rid := wrist.hinge
	PhysicsServer3D.generic_6dof_joint_set_param(rid,1,PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT,REACH_STROKE)
	PhysicsServer3D.generic_6dof_joint_set_flag(rid,1,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_MOTOR,true)
	PhysicsServer3D.generic_6dof_joint_set_param(rid,1,PhysicsServer3D.G6DOF_JOINT_LINEAR_MOTOR_FORCE_LIMIT,REACH_FORCE)

static func set_extension(arm: VehicleModule,fraction: float) -> void:
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	if rig.has("extension") and is_finite(fraction):
		rig.extension_goal = clampf(fraction,0.,1.)

static func restore_extension(arm: VehicleModule,fraction: float) -> void:
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	if not rig.has("extension") or not is_finite(fraction): return
	set_extension(arm,fraction)
	_sleeves(arm,rig,rig.extension_goal)

static func _sleeves(arm: VehicleModule,rig: Dictionary,fraction: float) -> void:
	rig.extension = fraction
	arm.rated_capacity_kg = lerpf(12.,4.,fraction)
	rig.chain.lengths[1] = .264+fraction*REACH_STROKE
	# Three sliding sleeves retain a common overlap at full throw.
	# Their guard follows the measured stroke, never the requested one.
	var guard: CollisionShape3D = rig.guard
	var travel := fraction*REACH_STROKE
	if absf(guard.position.y-(.244+.5*travel))<.0001: return
	guard.position.y = .244+.5*travel
	guard.shape.size.y = .040+travel
	for i in 3:
		rig.sleeves[i].position.y = (i+1)*travel/3.

static func _slide(arm: VehicleModule,rig: Dictionary,scale: float,available: float) -> float:
	var wrist: Link = rig.joints[2]
	var stop := scale<=0. or available<=0. or absf(rig.extension_goal-rig.extension)<=.002
	if rig.locked and stop:
		rig.extension_goal = rig.extension
		return 0.
	var frame: Transform3D = wrist.solver.global_transform*rig.rail
	var at := frame.affine_inverse()*wrist.global_position
	_sleeves(arm,rig,clampf(at.y/REACH_STROKE,0.,1.))
	if stop or absf(rig.extension_goal-rig.extension)<=.002:
		rig.extension_goal = rig.extension
		_guide(wrist,rig,true)
		return 0.
	if rig.locked: _guide(wrist,rig,false)
	# Reserve force times velocity before sharing the remaining watts.
	var limit := minf(REACH_SPEED,available/REACH_FORCE)*scale
	var speed := clampf((rig.extension_goal*REACH_STROKE-at.y)*10.,-limit,limit)
	PhysicsServer3D.generic_6dof_joint_set_param(wrist.hinge,1,PhysicsServer3D.G6DOF_JOINT_LINEAR_MOTOR_TARGET_VELOCITY,speed)
	return absf(speed)*REACH_FORCE / maxf(.001,scale)

const Tread := preload("res://scripts/robotics/oem_tread.gd")

static func drive(body: VehicleModule,delta: float,scale: float) -> void:
	if body.module_kind==&"fork":
		Fork.drive(body,delta,scale)
		return
	var rig: Dictionary = body.get_meta(&"oem_rig")
	var previous: PhysicsBody3D = body
	var rated: float = rig.get("torque_nm",0.)
	if rig.arm: rated = 260. if body.stage==2 else 1500.
	rig.error_deg = 0.
	rig.contacts = 0
	if not rig.arm:
		var foot: RigidBody3D = rig.joints.back()
		if not rig.has("rubber"): rig.rubber = Tread.new(foot)
		rig.rubber.update(foot)
	# A tool servo reserves part of this tick's cartridge allocation.
	var available := maxf(0.,body.power_w-float(rig.get("tool_w",0.)))
	if rig.arm: rig.tool_w = 0.
	if rig.has("extension"): available = maxf(0.,available-_slide(body,rig,scale,available))
	if rig.get("family","")=="PA-1": scale *= .45
	# The sprint transmission has a low range for fitting and extraction.
	# Retain the installed weight, plate inertia, supply scale and support.
	var sprint: bool = rig.get("family","")=="LW-2H"
	var precision := sprint and bool(rig.get("precision_walk",false))
	if precision:
		available = minf(available,360.)
		rated = minf(rated,510.)
	for i in rig.joints.size():
		var link: Link = rig.joints[i]
		var target: float = rig.chain.neutral[i] + body.oem_pose*rig.chain.travel[i]
		if rig.targets.size() == rig.joints.size():
			target = clampf(rig.targets[i],link.range_deg.x,link.range_deg.y)
			rig.targets[i] = target
		var watts: float = available * [.48,.36,.16][i] if rig.arm and scale > 0. else INF
		if not rig.arm:
			link.rate = 3.4 if precision else rig.speed_rad
			link.response = 24. if sprint and not precision else 6.
			if rig.family=="LD-2": link.response = 10.
			# Reserve torque to carry the chassis while supporting weight.
			# Unloaded swing can trade that torque for a higher rate.
			var fraction: float = clampf(rig.get("load_fraction",0.),0.,1.)
			var floor_nm: float = [6.,52.,165.][body.stage-1]
			var stance_nm: float = [61.,350.,1380.][body.stage-1]
			if rig.family=="LW-1":
				stance_nm = 270.
				floor_nm = 24.
			elif sprint and not precision:
				stance_nm = 600.
				floor_nm = [36.,32.,20.][i]
			link.hold_nm = lerpf(floor_nm,stance_nm,fraction)
			if rig.has("leg_angles") or rig.family.begins_with("LW-") or rig.family=="LD-2":
				watts = available * ([.36,.33,.16,.15][i] if body.stage==3 else [.41,.39,.20][i])
				if body.stage==1:
					watts = available * [.70,.24,.06][i]
					# A radial hip at full extension carries a long lever.
					# Reserve stall torque until the sole actually unloads.
					if fraction>0.: link.hold_nm = [86.,50.,7.][i]
		if rig.has("leg_angles") and (i==0 or i==rig.joints.size()-1):
			var joint_goal := Vector3(target,rig.leg_angles.y,rig.leg_angles.x) if i==0 else Vector3(target,0,rig.leg_angles.z)
			# The radial hip carries weight in pitch. Spend less torque
			# on yaw and roll to sweep a planted foot at the same watts.
			var ratio := Vector3.ONE
			if i==0 and rig.get("radial_swing",false) and rig.load_fraction>0. and watts>0.:
				ratio = Vector3(1.,.065,.25)
			var measured := link.leg_servo(Basis.from_euler(joint_goal*PI/180.,EULER_ORDER_YZX),rated,scale,watts,ratio)
			rig.angles[i] = measured.x
			var error := (joint_goal-measured).abs()
			rig.error_deg = maxf(rig.error_deg,maxf(error.y,error.z))
		elif rig.has("swing") and i != 1:
			var actual := link.spatial_servo(_bearing(rig,i,target),rated,scale,watts)
			rig.angles[i] = -actual.z*rig.hand
			if i==0: rig.actual_swing.x = actual.x
			else:
				rig.actual_swing.y = actual.x
				rig.actual_swing.z = actual.y
				for j in 3:
					rig.error_deg = maxf(rig.error_deg,absf(rig.swing[j]-rig.actual_swing[j]))
		else:
			# The elbow of a side-mounted arm raises the entire distal
			# chain against gravity. Slow its hinge under limited power
			# rather than outrunning the minimum available lift torque.
			if rig.arm and i==1:
				var load := absf(body.global_basis.x.y)
				link.hold_nm = load*(124. if body.stage==3 else 48.)
			rig.angles[i] = link.servo(previous,target,rated,delta,scale,watts)
		if i==1 and rig.get("family","")=="LD-2":
			var compression := clampf((-rig.angles[i]-32.)*.0038,0.,.065)
			link.get_node("Accumulator").scale.y = 1.-compression/.227
			link.get_node("Follower").position.y = .304-compression
		rig.error_deg = maxf(rig.error_deg,absf(target-rig.angles[i]))
		rig.contacts += link.get_contact_count()
		previous = link

static func _shape(joint: Node3D,center: Vector3,size: Vector3,pad := true) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = center
	if pad:
		shape.set_meta(&"oem_pad",true)
		joint.definition.properties[&"center_of_mass_local"] = center
	joint.add_child(shape)

static func _base(body: VehicleModule,tier: int,w: float,t: float,h: float) -> void:
	var key := "oem_joint_base_%d" % tier
	if MachineSkin.cached(body,"Flange",key):
		return
	var s := Formed.new()
	s.shell(Vector3.UP*t*.5,Vector3(w,w,t),&"slate",w*.094,.0025,TOP)
	for x: float in [-.39,.39]:
		for z: float in [-.39,.39]:
			var p := Vector3(x*w,t,z*w)
			s.tube(p,p+Vector3.UP*.0015,w*.069,&"machined",20,w*.040)
	var up := Vector3.UP
	s.rod(up*t,up*h*.42,w*.366,&"cast",.003,32)
	s.rod(up*h*.42,up*h*.53,w*.324,&"machined",.0018,32)
	s.rod(up*h*.53,up*h*.64,w*.310,&"graphite",.002,32)
	s.rod(up*h*.64,up*h,w*.256,&"service_green",.003,28)
	for i in 8:
		var stud := Vector3.RIGHT.rotated(up,TAU*i/8)*w*.310+up*h*.42
		s.rod(stud,stud+up*t*.22,w*.027,&"stainless",.0006,6)
	s.block(Vector3(0,h*.48,-w*.325),Vector3(.013,.013,.003),&"yellow")
	s.fit(body,"Flange",key)

## Bearing with turned seal, removable encoder lid, travel index and driver tabs.
static func _pivot(s: Formed,r: float,axis: Vector3,hand: int) -> void:
	var cap := axis*r
	s.rod(-cap*.82,cap*.82,r,&"graphite",r*.13,28)
	for side: float in [-1,1]:
		var a := cap*side
		s.rod(a*.73,a*.90,r*.90,&"machined",r*.042)
		s.rod(a*.89,a*.99,r*.74,&"cast",r*.07)
		s.rod(a*.99,a*1.018,r*.43,&"rubber",r*.025)
		s.rod(a*1.016,a*1.082,r*.316,&"yellow" if side==hand else &"slate",r*.035,12)
		for i in 6:
			var v := Vector3.UP.rotated(axis,i*PI/3)*r*.58
			s.rod(a*.985+v,a*1.026+v,r*.067,&"stainless",0,6)
	s.round_box(Vector3.UP*.86*r+axis*.71*r,Vector3(.27,.34,.27)*r,&"yellow",r*.042)

static func _spar(joint: Node3D,key: String,tier: int,hand: int,r: float,length: float,index: int,arm: bool) -> void:
	var axis := Vector3.BACK if arm else Vector3.RIGHT
	var mount := Basis.IDENTITY if arm else SIDE
	var out := mount.x
	var handed := -1 if arm else (1 if hand==0 else hand)
	var m := Vector3.UP*length*.5
	if not MachineSkin.cached(joint,"Transmission",key):
		var s := Formed.new()
		_pivot(s,r,axis,handed)
		if arm and index==0: _cross_bearing(s,r)
		if not arm and index==0: _roll_hub(s,r)
		# Open yoke, necked between the pivot bosses. One cheek carries
		# the geared cylinder, the other exposes replaceable coolant lines.
		var gap := length-r*1.28
		for side: float in [-1,1]:
			var shift := axis*side*r*.69
			s.shell(m+shift,Vector3(1.13*r,length*.94,.26*r),&"cast",r*.42,r*.052,mount)
			s.shell(m+shift*1.21,Vector3(.68*r,gap*.87,.14*r),&"graphite",r*.20,r*.04,mount)
		var paint := &"service_green" if tier==3 else &"ivory"
		s.shell(m,Vector3(1.39*r,gap,1.34*r),paint,r*.36,r*.19,mount)
		var at := m+axis*r*.892*handed
		s.shell(at,Vector3(1.14*r,gap*.71,.12*r),&"ivory",r*.14,r*.035,mount)
		for i in 3:
			s.block(at+axis*.065*r*handed+Vector3.UP*(gap*.2+i*r*.111),Vector3(.68*r,r*.052,r*.024),&"graphite",mount)
		for side: float in [-1,1]:
			var pin := at+axis*r*.06*handed + out*side*.42*r-Vector3.UP*gap*.27
			s.rod(pin,pin+axis*r*.066*handed,r*.072,&"stainless",0,6)
		# Linear drive and polished extension rod. Heavy booms use twins.
		var extension := out*r*(.88 if index%2==0 else -.88)
		for lateral: float in ([-.32,.32] if tier==3 else [0.0]):
			var y := Vector3.UP
			var p := extension + axis*lateral*r
			s.rod(p+y*r*.72,p+y*(length-r*.72),r*.137,&"stainless",.001)
			s.rod(p+y*r*.68,p+y*length*.60,r*.263,&"slate",r*.055)
			s.rod(p+y*length*.53,p+y*length*.61,r*.285,&"yellow",r*.022)
			s.rod(p+y*length*.61,p+y*length*.64,r*.198,&"rubber")
			for t: float in [.19,.81]:
				s.round_box(p*.89+y*length*t,Vector3(.58,.33,.59)*r,&"machined",r*.067,mount)
		var start := Vector3.UP*r*.84 - extension*.65
		var end := Vector3.UP*(length-r*.84)-extension*.65
		s.sweep([start,start-extension*.33,m-extension*.97,end-extension*.33,end],r*.094,&"rubber",10)
		s.round_box(m-extension*.92,Vector3(.24,.28,.47)*r,&"galvanized",r*.043,mount)
		s.fit(joint,"Transmission",key)
	var plate := Label3D.new()
	plate.text = "%s%d / %02d" % ["A" if arm else "L",tier,index+1]
	plate.pixel_size = r*.009
	plate.font_size = 24
	plate.outline_size = 0
	plate.modulate = Color("213536")
	plate.shaded = true
	plate.basis = mount*Basis(Vector3.UP,PI if handed<0 else 0.0)
	plate.position = m + axis*r*.966*handed
	joint.add_child(plate)

static func _roll_hub(s: Formed,r: float) -> void:
	for side: float in [-1.,1.]:
		var axis := Vector3.BACK*side*r
		s.rod(axis*.66,axis*.95,.47*r,&"slate",.035*r)
		s.rod(axis*.95,axis,.36*r,&"machined",.018*r)
		s.rod(axis,axis*1.035,.21*r,&"yellow",.012*r,8)

static func _cross_bearing(s: Formed,r: float) -> void:
	for sign_x in [-1.,1.]:
		var x: Vector3 = Vector3.RIGHT*r*sign_x
		s.rod(x*.62,x*.90,r*.58,&"slate",.002)
		s.rod(x*.90,x*.96,r*.41,&"machined",.001)
		s.rod(x*.96,x*.99,r*.22,&"yellow",.001,8)

static func _gripper(joint: Node3D,key: String,r: float,hand: int) -> void:
	if MachineSkin.cached(joint,"ParallelJaw",key):
		return
	var s := Formed.new()
	_pivot(s,.76*r,Vector3.BACK,hand)
	_cross_bearing(s,.88*r)
	s.rod(Vector3.UP*.50*r,Vector3.UP*.62*r,r*.78,&"machined",.001)
	s.rod(Vector3.UP*.62*r,Vector3.UP*.71*r,r*.75,&"yellow",.001)
	s.rod(Vector3.UP*.48*r,Vector3.UP*.87*r,r*.58,&"machined",.003)
	s.shell(Vector3.UP*1.0*r,Vector3(1.9,.72,1.23)*r,&"service_green",.17*r,.098*r)
	for side: float in [-1,1]:
		var x := Vector3.RIGHT*side*r
		s.shell(Vector3.UP*1.69*r+x*.72,Vector3(.47,1.55,.94)*r,&"ivory",r*.17,.05*r)
		s.round_box(Vector3.UP*2.42*r+x*.604,Vector3(.47,1.1,.78)*r,&"slate",r*.08,Basis(Vector3.BACK,.27*side))
		for i in 6:
			s.block(x*.32+Vector3.UP*r*(2.3+.12*i),Vector3(.175,.084,.84)*r,&"rubber")
		s.rod(x*.73+Vector3.UP*1.6*r-Vector3.BACK*.51*r,x*.73+Vector3.UP*1.6*r+Vector3.BACK*.51*r,.15*r,&"yellow",.001,12)
	s.fit(joint,"ParallelJaw",key)

static func _foot(joint: Node3D,key: String,tier: int,r: float) -> void:
	if MachineSkin.cached(joint,"Terminal",key):
		MachineSkin.cached(joint,"Tread",key+"_tread")
		return
	var pad := Formed.new()
	var s := Formed.new()
	_pivot(s,.79*r,Vector3.RIGHT,1)
	_roll_hub(s,.79*r)
	if tier==1:
		s.rod(Vector3.UP*.012,Vector3.UP*.032,.021,&"stainless",.002)
		s.rod(Vector3.UP*.025,Vector3.UP*.046,.038,&"yellow",.005,28)
		pad.rod(Vector3.UP*.045,Vector3.UP*.056,.040,&"rubber",.002,32)
		for i in 3:
			pad.ring(Vector3.UP*.055,Vector3.UP,.009+i*.012,.001,&"machined",32)
	else:
		var heavy := tier==3
		var w := .278 if heavy else .136
		var depth := .410 if heavy else .245
		var height := .123 if heavy else .086
		var center := Vector3(0,height*.51,.05 if heavy else .035)
		s.shell(center,Vector3(w*.93,depth*.94,height*.46),&"cast",w*.17,height*.12,TOP)
		s.shell(center + Vector3.UP*height*.21,Vector3(w,depth,height*.13),&"yellow",w*.12,height*.03,TOP)
		for i in 8:
			var at := center+Vector3(0,height*.365,depth*(i-3.5)/8.0)
			pad.round_box(at,Vector3(w*.94,height*.25,depth*.103),&"rubber",height*.06)
		for x: float in [-1,1]:
			s.round_box(center+Vector3(w*.31*x,-height*.22,depth*.026),Vector3(.19*w,.50*height,.56*depth),&"service_green",.009)
	s.fit(joint,"Terminal",key)
	pad.fit(joint,"Tread",key+"_tread")

static func neutral(arm: VehicleModule) -> Transform3D:
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var pose_frame := arm.global_transform
	for i in 3:
		pose_frame *= anchor(arm.stage,true,i)
		if i==2 and rig.has("extension"): pose_frame.origin += pose_frame.basis.y * REACH_STROKE * rig.extension
		pose_frame.basis *= Basis(_axis(rig),deg_to_rad(rig.chain.neutral[i]))
	return pose_frame*rig.datum.transform
