extends RefCounted
## Swept joint envelopes, independent of the upright navigation capsule.
## At 14 m/s a single 60 Hz step spans 233 mm, longer than a whole foot.
## Use a sphere cast and evaluate the relative point velocity before slide.
var _sphere := SphereShape3D.new()
var _near := SphereShape3D.new()
var _previous := PackedVector3Array()

static func pads(rig: WayfarerRig) -> Array:
	var out := [
		{"region":"head","pad":"crown","point":rig.head.to_global(Vector3(0,.091,0)),"radius":.096},
		{"region":"torso","pad":"chest","point":rig.core.to_global(Vector3(0,.405,0)),"radius":.155},
		{"region":"torso","pad":"pelvis","point":rig.core.to_global(Vector3(0,.133,0)),"radius":.133}]
	for limb in rig.limbs:
		var side := "left_" if limb.side<0 else "right_"
		var arm := side+"arm"
		var leg := side+"leg"
		out.append({"region":arm,"pad":"shoulder","point":limb.shoulder.global_position,"radius":.082})
		out.append({"region":arm,"pad":"elbow","point":limb.forearm.global_position,"radius":.067})
		out.append({"region":arm,"pad":"wrist","point":limb.hand.global_position,"radius":.056})
		out.append({"region":arm,"pad":"palm","point":limb.hand.get_node("PrimaryGrip").global_position,"radius":.046})
		out.append({"region":leg,"pad":"knee","point":limb.shin.global_position,"radius":.069})
		out.append({"region":leg,"pad":"ankle","point":limb.foot.global_position,"radius":.049})
		out.append({"region":leg,"pad":"toe","point":limb.foot.to_global(Vector3(0,-.046,-.137)),"radius":.044})
		out.append({"region":leg,"pad":"heel","point":limb.foot.to_global(Vector3(0,-.046,.021)),"radius":.044})
	return out

static func before(a:Dictionary,b:Dictionary) -> bool:
	if a.fraction != b.fraction: return a.fraction<b.fraction
	if a.region != b.region: return a.region<b.region
	if a.pad != b.pad: return a.pad<b.pad
	return a.counterpart<b.counterpart

func trace(actor:OtisController,rig:WayfarerRig,delta:float) -> Array:
	var points := pads(rig)
	var local := PackedVector3Array()
	for i in points.size():
		var present := actor.to_local(points[i].point)
		local.append(present)
		if i<_previous.size():
			# Segment motion relative to the chassis. Keep the root yaw
			# independent so a fast mouse turn cannot invent impact speed.
			var shift := (present-_previous[i]).limit_length(4.5*delta)
			points[i].point -= actor.global_basis*shift
			points[i].joint_velocity = actor.global_basis*shift/delta
	_previous = local
	return survey(actor,points,actor.velocity,delta)

func survey(actor:OtisController,points:Array,velocity:Vector3,delta:float) -> Array:
	var space := actor.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = actor.collision_mask | 4
	query.exclude = actor.physical_tool_exclusions()
	_near.radius = 2.4+velocity.length()*delta
	query.shape = _near
	query.transform.origin = actor.global_position+Vector3.UP*.9
	var adjacent := space.intersect_shape(query,96)
	if adjacent.is_empty(): return []
	var moving := {}
	var except := query.exclude
	for entry in adjacent:
		var body := entry.collider as RigidBody3D
		if body and not body.freeze and not body.sleeping:
			moving[body.get_rid()] = body
			if not except.has(body.get_rid()): except.append(body.get_rid())
	# One exclusion set per independently moving counterpart, reused for
	# every joint instead of rebuilding the body list on each sweep.
	var exclusions := {}
	for rid:RID in moving:
		var skip := except.duplicate()
		skip.erase(rid)
		for entry in adjacent:
			if entry.rid!=rid and entry.rid not in skip: skip.append(entry.rid)
		exclusions[rid] = skip
	query.shape = _sphere
	var hits := []
	var kg := actor.supporting_load_kg()
	for pad:Dictionary in points:
		var speed:Vector3 = velocity+pad.get("joint_velocity",Vector3.ZERO)
		_sphere.radius = pad.radius
		query.exclude = except
		_cast(space,query,pad,speed,Vector3.ZERO,kg,delta,hits)
		for rid:RID in moving:
			var target:RigidBody3D = moving[rid]
			# Cast relative to this member, omitting the rest of the nearby
			# scene so the earlier world-space cast cannot shadow this hit.
			query.exclude = exclusions[rid]
			var drift := ContactPush.point_velocity(target,pad.point)
			_cast(space,query,pad,speed,drift,kg,delta,hits)
	return hits

func _cast(space:PhysicsDirectSpaceState3D,query:PhysicsShapeQueryParameters3D,
		pad:Dictionary,speed:Vector3,drift:Vector3,kg:float,delta:float,hits:Array) -> void:
	var travel := (speed-drift)*delta
	if travel.length_squared()<.0000001: return
	query.transform.origin = pad.point
	query.motion = travel
	var fraction := space.cast_motion(query)
	if fraction.size()!=2 or fraction[0]>=1.: return
	query.motion = Vector3.ZERO
	# Probe on the contacting side of the conservative Jolt boundary.
	query.transform.origin += travel*fraction[1]+travel.normalized()*.0015
	var detail := space.get_rest_info(query)
	if detail.is_empty(): return
	var other := instance_from_id(detail.collider_id) as PhysicsBody3D
	if not other: return
	var n:Vector3 = detail.normal
	var point:Vector3 = detail.point
	var comotion := Vector3.ZERO
	var reduction := 1.
	if other is RigidBody3D and not other.freeze:
		comotion = ContactPush.point_velocity(other,point)
		var mass := ContactPush.effective_mass(other,point,n)
		reduction = mass/(mass+kg)
	elif other is StaticBody3D:
		comotion = other.constant_linear_velocity
	var approach := maxf(0.,-(speed-comotion).dot(n))
	var key := String(other.get_meta("design_id"))+"/"+String(other.name) if other.has_meta("design_id") else String(other.name)
	hits.append({"region":pad.region,"pad":pad.pad,"fraction":fraction[0],"normal":n,
		"counterpart":key,"point":point+drift*delta*fraction[0],
		"speed":approach,"load":approach*reduction})
