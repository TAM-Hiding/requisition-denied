extends RefCounted
## One FL-3 mast, one moving body, one three-axis limited guide.
## The motor reacts against the current fastener island. Nothing attaches
## the carried article to either body. All loading is via Jolt contact.
const Link := preload("res://scripts/robotics/oem_link.gd")
const ForkSkin := preload("res://scripts/robotics/fork_skin.gd")
const TARE := 26.
const BLADE := 40.
const RATING := 150.
const STATION := Vector3(0,-.445,-.324)
const RANGE := .095
const STROKE := .84
const TILT := .174532925 # ten degrees in either direction
const SPEED := Vector3(.055,.17,.157)
const THRUST := Vector3(760.,1950.,1420.) # N, N, N m
const LENGTH := 1.22

static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for side: int in [-1,1]:
		var name := "left" if side<0 else "right"
		var size := Vector3(.22,1.103,1.654)
		var row := VehicleCatalog.item("oem_fork_"+name,"fork","FL-3-%s Loadmaster" % name.left(1).to_upper(),TARE+BLADE,size)
		row.merge({"stage":3,"handedness":side,"power_w":950.,"load_kg":RATING,
			"rating":"150 kg at 750 mm · 840 mm stroke","interface":"Class III · 220 mm square · 20 mm land",
			"center_of_mass":Vector3(0,.048,-.188),"bounds":AABB(Vector3(-.11,-.465,-1.544),size),
			"description":"Mast up (+Y), blade forward (−Z). Fit to a deck edge. Pair opposite hands on the same level. Enter fork mode while piloting."},true)
		rows.append(row)
	return rows

static func _collide(link: Link, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.position = at
	collider.shape = shape
	link.add_child(collider)

static func build(body: VehicleModule,entry: Dictionary) -> void:
	body.rated_capacity_kg = RATING
	body.collider(Vector3.UP*.010,Vector3(.22,.020,.22))
	body.get_child(-1).set_meta(&"oem_pad",true)
	body.collider(Vector3(0,.054,-.088),Vector3(.115,.068,.28))
	body.collider(Vector3(0,.088,-.224),Vector3(.12,1.076,.078))
	var link := Link.new()
	link.name = "Tine"
	link.set_meta(&"oem_cartridge",body)
	link.set_meta(&"no_fasteners",true)
	link.definition = ObjectDefinition.new()
	var id := "Preview"
	if body.definition:
		id = String(body.definition.object_id)
		body.definition.mass_kg = TARE
	link.definition.object_id = id+"-L0"
	link.definition.display_name = entry.title+" · moving tine"
	link.definition.mass_kg = BLADE
	link.definition.mobility = ObjectDefinition.Mobility.MOVABLE
	link.position = STATION
	body.add_child(link)
	_collide(link,Vector3(0,0,-.56),Vector3(.098,.038,1.12))
	_collide(link,Vector3(0,.006,-1.17),Vector3(.098,.026,.10))
	_collide(link,Vector3(0,.142,0),Vector3(.106,.322,.062))
	_collide(link,Vector3(0,.19,.029),Vector3(.125,.164,.047))
	var point := Marker3D.new()
	point.name = "Tip"
	point.position = Vector3(0,.019,-LENGTH)
	link.add_child(point)
	ForkSkin.build(body,link,entry)
	body.set_meta(&"oem_rig",{"joints":[link],"datum":point,"hand":entry.handedness,
		"contacts":0,"error_deg":0.,"targets":[],"locked":false,"pinned":false,
		"input":Vector3.ZERO,"applied":Vector3.ZERO,"stall":0.,"last":Vector3.ZERO})

static func position(body: VehicleModule) -> Vector3:
	var link: Link = body.get_meta(&"oem_rig").joints[0]
	var pose := body.global_transform.affine_inverse()*link.global_transform
	return Vector3(pose.origin.x,pose.origin.y-STATION.y,pose.basis.get_euler(EULER_ORDER_XYZ).x)

static func valid_links(records: Dictionary,id: String) -> bool:
	var row: Dictionary = records[id]
	var link: Dictionary = records.get(id+"-L0",{})
	if row.where!="world" or not is_equal_approx(row.mass,TARE) or link.get("kind")!="oem_link" \
			or not is_equal_approx(link.mass,BLADE) or link.get("cartridge")!=id: return false
	var base: Transform3D = InventoryItem.parse_pose(row.pose)
	var tine: Transform3D = InventoryItem.parse_pose(link.pose)
	var local := base.affine_inverse()*tine
	var p := local.origin-STATION
	var a := local.basis.get_euler(EULER_ORDER_XYZ)
	# Accept limited solver compliance, never reparent a detached blade.
	return absf(p.x)<=RANGE+.012 and p.y>=-.012 and p.y<=STROKE+.012 and absf(p.z)<.012 \
		and absf(a.x)<=TILT+.04 and absf(a.y)<.04 and absf(a.z)<.04

static func rebind(body: VehicleModule,graph: FasteningSystem) -> void:
	var rig: Dictionary = body.get_meta(&"oem_rig")
	var blade: Link = rig.joints[0]
	blade.top_level = true
	blade.solver = graph.physics_root(body) if graph else body
	blade.linear_damp = .12
	blade.max_contacts_reported = 24
	_bind(body,rig,blade)

static func _bind(body: VehicleModule,rig: Dictionary,blade: Link) -> void:
	# Pawls engage at the attained pose. No target error or remembered
	# command survives unlatching, loss of authority or a graph rebuild.
	var parent := blade.solver
	var frame := parent.global_transform.affine_inverse()
	rig.pinned = rig.locked
	frame *= blade.global_transform if rig.locked else body.global_transform.translated_local(STATION)
	if blade.hinge.is_valid():
		PhysicsServer3D.joint_disable_collisions_between_bodies(blade.hinge,false)
	else:
		blade.hinge = PhysicsServer3D.joint_create()
	var rid := blade.hinge
	PhysicsServer3D.joint_make_generic_6dof(rid,parent.get_rid(),frame,blade.get_rid(),Transform3D.IDENTITY)
	PhysicsServer3D.joint_disable_collisions_between_bodies(rid,true)
	for i in 3:
		var lo := -RANGE if i==0 and not rig.locked else 0.
		var hi := 0. if rig.locked else Vector3(RANGE,STROKE,0)[i]
		var angle := TILT if i==0 and not rig.locked else 0.
		PhysicsServer3D.generic_6dof_joint_set_param(rid,i,PhysicsServer3D.G6DOF_JOINT_LINEAR_LOWER_LIMIT,lo)
		PhysicsServer3D.generic_6dof_joint_set_param(rid,i,PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT,hi)
		PhysicsServer3D.generic_6dof_joint_set_flag(rid,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_LIMIT,true)
		PhysicsServer3D.generic_6dof_joint_set_param(rid,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT,-angle)
		PhysicsServer3D.generic_6dof_joint_set_param(rid,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT,angle)
		PhysicsServer3D.generic_6dof_joint_set_flag(rid,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT,true)
		if hi>0.:
			PhysicsServer3D.generic_6dof_joint_set_flag(rid,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_MOTOR,true)
		if angle>0.:
			PhysicsServer3D.generic_6dof_joint_set_flag(rid,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_MOTOR,true)
	if not rig.locked: _motor(rid,Vector3.ZERO)
	blade.sleeping = false

static func _motor(rid: RID,speed: Vector3) -> void:
	for i in 2:
		PhysicsServer3D.generic_6dof_joint_set_param(rid,i,PhysicsServer3D.G6DOF_JOINT_LINEAR_MOTOR_FORCE_LIMIT,THRUST[i])
		PhysicsServer3D.generic_6dof_joint_set_param(rid,i,PhysicsServer3D.G6DOF_JOINT_LINEAR_MOTOR_TARGET_VELOCITY,speed[i])
	PhysicsServer3D.generic_6dof_joint_set_param(rid,0,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_FORCE_LIMIT,THRUST.z)
	PhysicsServer3D.generic_6dof_joint_set_param(rid,0,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_TARGET_VELOCITY,-speed.z)

static func drive(body: VehicleModule,delta: float,scale: float) -> void:
	var rig: Dictionary = body.get_meta(&"oem_rig")
	var blade: Link = rig.joints[0]
	if not blade.hinge.is_valid() or not is_instance_valid(blade.solver): return
	if rig.locked!=rig.pinned: _bind(body,rig,blade)
	var p := position(body)
	var v: Vector3 = (p-rig.last)/delta
	rig.last = p
	body.get_node("SideShift").position.y = STATION.y+.133+p.y
	rig.contacts = blade.get_contact_count()
	var command: Vector3 = rig.input if not rig.locked and body.functional() and body.fastened else Vector3.ZERO
	var speed := command*SPEED*clampf(scale,0,1)
	var shortage: float = rig.applied.length()*.3 - v.dot(rig.applied.normalized())
	rig.stall = minf(.6,rig.stall+delta) if shortage>.001 and not command.is_zero_approx() else maxf(0.,rig.stall-4.*delta)
	if not speed.is_zero_approx(): blade.sleeping = false
	if not rig.locked: _motor(blade.hinge,speed)
	rig.applied = speed
	blade.commanded_w = speed.abs().dot(THRUST)

static func inspect_tine(body: VehicleModule) -> String:
	var rig: Dictionary = body.get_meta(&"oem_rig")
	var p := position(body)
	var state := "LOCK" if rig.locked else "Free"
	if rig.stall>.18 and not rig.locked:
		var input: Vector3 = rig.input
		var stop := signf(input.x)*p.x>=RANGE-.002 or signf(input.z)*p.z>=TILT-.004 or (input.y>0 and p.y>=STROKE-.002) or (input.y<0 and p.y<=.002)
		state = "Limit" if stop else "STALL · check load"
	return "%s · %d mm · %+.1f° · %+.0f mm · %d contacts · 150 kg max" % [
		state,roundi(1000.*p.y),rad_to_deg(p.z),1000.*p.x,rig.contacts]
