extends "res://tests/fixtures/rd025/flight_audit.gd"
## RD-025A physical handling. Test fixtures exist only in this SceneTree.
func boost(direction: Vector3, count: int) -> void:
	for tick in count:
		probe.set_command(direction,false,true)
		await physics_frame

func straight_line() -> void:
	await fresh(Vector3.ZERO)
	var shape := probe.get_node("CollisionShape3D").shape as SphereShape3D
	check(shape!=null and is_equal_approx(shape.radius,0.0375) and is_equal_approx(probe.mass,0.18) and probe.continuous_cd,"Production mass, spherical envelope and CCD")
	await command(Vector3.RIGHT,6)
	var ordinary_accel := probe.linear_velocity.x/(6*TICK)
	await command(Vector3.ZERO,60)
	await boost(Vector3.RIGHT,6)
	var boost_accel := probe.linear_velocity.x/(6*TICK)
	await boost(Vector3.RIGHT,100)
	var speed := probe.linear_velocity.x
	await command(Vector3.RIGHT,1)
	var released := probe.linear_velocity.x
	check(speed>=14.5 and speed<=18.5 and boost_accel>ordinary_accel*1.35,"Boost adds bounded acceleration and reaches high-speed cruise")
	check(released>speed-1.75 and released>10.0,"Releasing boost retains most of the previous tick's momentum")
	await command(Vector3.RIGHT,90)
	var normal := probe.linear_velocity.x
	check(normal>8 and normal<10.0,"Normal command restores ordinary cruise after boost")
	await boost(Vector3.RIGHT,80)
	var initial := probe.global_position
	var ticks := 0
	while probe.linear_velocity.length()>0.05 and ticks<120:
		await command(Vector3.ZERO,1)
		ticks += 1
	var stop := initial.distance_to(probe.global_position)
	check(ticks>5 and ticks<100 and stop>0.35,"Braking from boost traverses a finite measured distance")
	await boost(Vector3.RIGHT,90)
	var reverse_ticks := 0
	while probe.linear_velocity.x>0 and reverse_ticks<120:
		await boost(Vector3.LEFT,1)
		reverse_ticks += 1
	check(reverse_ticks>2 and reverse_ticks<75,"Full reversal passes physically through zero speed")
	print("Boost: normal/boost acceleration %.2f / %.2f m/s², boost %.3f m/s, first release tick %.3f, ordinary %.3f, stop %.3f m in %.3f s, reversal in %.3f s" % [ordinary_accel,boost_accel,speed,released,normal,stop,ticks*TICK,reverse_ticks*TICK])

func fixed_stock(recipe_id: String, pose: Transform3D) -> InteractableObject:
	var supply: ScrapSupply = facility.scrap_supply
	for row in supply.catalog:
		if row.recipe==recipe_id:
			var body := supply.create_article(row,supply.next_id,pose)
			body.set_mobility(ObjectDefinition.Mobility.FIXED)
			facility.fastening.sync_body_transform(body)
			return body
	return null

func fast_impact(vertical: bool, web: bool, aperture: bool, phase_offset: float) -> void:
	var normal := Vector3.UP if vertical else Vector3.BACK
	await fresh(normal*(10.0+phase_offset))
	var recipe_id := "industrial_w12x50_30ft" if web else "industrial_flat_20ft"
	var basis := Basis.IDENTITY if vertical or web else Basis(Vector3.RIGHT,PI/2)
	var stock := fixed_stock(recipe_id,Transform3D(basis,ORIGIN))
	var gate: Array[InteractableObject]=[]
	if aperture:
		for side: float in [-1.0,1.0]:
			gate.append(fixed_stock("industrial_flat_20ft",Transform3D(Basis(Vector3.RIGHT,PI/2),ORIGIN+Vector3(side*(3.048+0.060),0,2.30))))
	await frames(3)
	var closest := INF
	var approach := 0.0
	for tick in 120:
		await boost(-normal,1)
		var remaining := (probe.global_position-ORIGIN).dot(normal)
		if remaining>0.15: approach=maxf(approach,-probe.linear_velocity.dot(normal))
		closest=minf(closest,remaining)
	check(approach>14 and closest>0.01 and closest<0.12 and probe.linear_velocity.dot(normal)>-0.1,"Full-speed chassis remains on approach side of "+recipe_id)
	await boost(normal,25)
	check((probe.global_position-ORIGIN).dot(normal)>1.0,"Immediate powered recovery after "+recipe_id)
	print("CCD %s vertical=%s 120mm gate=%s phase=%.3f: %.3f m/s, nearest center %.4f m" % [recipe_id,vertical,aperture,phase_offset,approach,closest])
	stock.queue_free()
	for bar in gate: bar.queue_free()

func tight_gate(gap: float, phase_offset: float, loose := false, lateral := 0.0) -> void:
	await fresh(Vector3(lateral,0,8.0+phase_offset))
	if loose: box(Vector3(0,-0.1762,0),Vector3(14,0.2,24))
	var bars: Array[InteractableObject] = []
	for side: float in [-1.0,1.0]:
		var center := ORIGIN+Vector3(side*(3.048+gap*0.5),0,0)
		var bar := fixed_stock("industrial_flat_20ft",Transform3D(Basis(Vector3.RIGHT,PI/2),center))
		if loose: bar.set_mobility(ObjectDefinition.Mobility.MOVABLE)
		bars.append(bar)
	await frames(3)
	var peak := 0.0
	var closest := INF
	var max_opening := gap
	for tick in 150:
		await boost(Vector3.FORWARD,1)
		var z := probe.global_position.z-ORIGIN.z
		if z>0.4: peak=maxf(peak,-probe.linear_velocity.z)
		closest=minf(closest,z)
		var left_tip := bars[0].to_global(Vector3(3.048,0,0))
		var right_tip := bars[1].to_global(Vector3(-3.048,0,0))
		max_opening=maxf(max_opening,left_tip.distance_to(right_tip))
		if z< -0.4: break
	if gap>0.075:
		check(peak>15 and closest< -0.4,"The 75 mm probe clears an 80 mm stock opening under boost")
	else:
		check(peak>15 and (closest>=0 or (loose and max_opening>=0.075)),"Boost cannot traverse undersized gates unless it physically opens them")
	print("Gate %.1f mm at phase %.3f, lateral %.3f, loose=%s: %.3f m/s, minimum center z %.4f m, max tip separation %.3f mm" % [gap*1000,phase_offset,lateral,loose,peak,closest,max_opening*1000])
	for bar in bars: bar.queue_free()

func platform(normal: Vector3, dimensions: Vector3, body: PhysicsBody3D=null) -> PhysicsBody3D:
	var surface := box(-normal*dimensions.y*0.5,dimensions,body)
	surface.basis = Basis(Quaternion(Vector3.UP,normal))
	return surface

func normal_jump(normal: Vector3) -> void:
	await fresh(normal*0.17)
	platform(normal,Vector3(7,0.15,7))
	await frames(3)
	check(probe.attach_surface(-normal) and await settle("surface"),"Acquire jump surface "+str(normal))
	var tangent := Vector3.BACK
	await command(tangent,55)
	var normal_walk := probe.linear_velocity.dot(tangent)
	await command(tangent,45,true)
	var fine_walk := probe.linear_velocity.dot(tangent)
	await command(tangent,50)
	var before := probe.linear_velocity
	var pose := probe.global_position
	var jumped := probe.jump_from_surface()
	check(jumped and probe.mode=="flight" and probe.support==null and probe.global_position.distance_to(pose)<0.001,"Jump releases adhesion without a pose step")
	await physics_frame
	var outgoing := probe.linear_velocity
	check((outgoing-before).dot(normal)>1.0 and outgoing.dot(tangent)>0.45*before.dot(tangent),"Jump retains travel and launches along local normal")
	check(not probe.jump_from_surface(),"No repeated launch impulse in flight")
	check(normal_walk>0.68 and normal_walk<1.2 and fine_walk<normal_walk*0.65,"Surface speed increases and precision stays slower")
	await command(tangent,30)
	check(probe.shell.deploy<0.05 and probe.linear_velocity.dot(tangent)>5,"Feet retract and forward flight redirects after jump")
	print("Jump %s: walk %.3f, fine %.3f, outward gain %.3f, tangent %.3f→%.3f m/s" % [normal,normal_walk,fine_walk,(outgoing-before).dot(normal),before.dot(tangent),outgoing.dot(tangent)])

func moving_jump() -> void:
	await fresh(Vector3(0.17,0,0))
	var plate := RigidBody3D.new()
	plate.mass=1.8
	plate.lock_rotation=true
	plate.axis_lock_linear_y=true
	plate.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	plate.linear_damp=0
	platform(Vector3.RIGHT,Vector3(4,0.12,4),plate)
	await frames(3)
	check(probe.attach_surface(Vector3.LEFT) and await settle("surface"),"Acquire horizontally free dynamic wall")
	plate.apply_central_impulse(Vector3.BACK*0.55*plate.mass)
	await frames(60)
	var carrier := plate.linear_velocity
	var before := probe.linear_velocity
	check(probe.jump_from_surface(),"Jump releases moving wall")
	await physics_frame
	var reaction := (plate.linear_velocity-carrier).x*plate.mass
	var outgoing := probe.linear_velocity
	check(carrier.z>0.35 and outgoing.z>0.75*carrier.z and reaction < -0.1 and outgoing.x>1.0,"Moving support supplies tangent velocity and receives opposite normal impulse")
	print("Moving wall: before probe/support %.3f / %.3f, outgoing tangent %.3f, outward %.3f m/s, wall reaction %.4f N·s" % [before.z,carrier.z,outgoing.z,outgoing.x,reaction])

func relative_approach() -> void:
	await fresh(Vector3(0.13,0,0))
	var slide := RigidBody3D.new()
	slide.mass=15
	slide.lock_rotation=true
	slide.axis_lock_linear_y=true
	slide.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	slide.linear_damp=0
	platform(Vector3.RIGHT,Vector3(25,0.10,25),slide)
	await frames(3)
	slide.apply_central_impulse(Vector3.BACK*slide.mass*5.0)
	await frames(1)
	check(not probe.nest(Vector3.LEFT) and probe.mode=="flight","Stationary probe cannot seize a fast passing support")
	await frames(32)
	probe.apply_central_impulse((slide.linear_velocity-probe.linear_velocity)*probe.mass)
	await frames(1)
	var error := probe.linear_velocity.distance_to(slide.linear_velocity)
	check(probe.attach_surface(Vector3.LEFT) and await settle("surface"),"Co-moving probe can acquire the same moving face")
	print("Relative acquisition: carrier %.3f m/s; matched relative speed %.3f m/s" % [slide.linear_velocity.length(),error])

func rolling_attempt(normal: Vector3, nesting: bool) -> void:
	await fresh(normal*0.12)
	platform(normal,Vector3(80,0.15,80))
	var tangent := Vector3.FORWARD
	var direction := (tangent-normal*0.75).normalized()
	await command(direction,73)
	var before := probe.linear_velocity
	var spin := probe.angular_velocity
	var pose := probe.global_position
	var accepted := probe.nest(-normal) if nesting else probe.attach_surface(-normal)
	var instant := probe.linear_velocity.distance_to(before)
	var angular_step := probe.angular_velocity.distance_to(spin)
	check(not accepted and probe.mode=="flight" and not is_instance_valid(probe.support),"High-speed oblique contact declines stable purchase")
	check(instant<0.001 and angular_step<0.001 and probe.global_position.distance_to(pose)<0.001,"Failed purchase preserves pose and instantaneous momenta")
	var peak_deploy := 0.0
	var least_tangent := INF
	var angle_sum := 0.0
	var last_axis := probe.global_basis.get_rotation_quaternion()
	for tick in 45:
		await command(direction,1)
		var axis := probe.global_basis.get_rotation_quaternion()
		angle_sum+=last_axis.angle_to(axis)
		last_axis=axis
		peak_deploy=maxf(peak_deploy,probe.shell.deploy)
		least_tangent=minf(least_tangent,probe.linear_velocity.dot(tangent))
	check(spin.length()>2 and angle_sum>1.5 and least_tangent>1.0 and peak_deploy>0.25 and probe.shell.deploy<0.1,"Physical rolling continues through a visible failed deployment and retraction")
	await command(Vector3.ZERO,100)
	check(probe.attach_surface(-normal) and await settle("surface"),"Retry succeeds once speed and rotation settle")
	print("Failed %s against %s: tangential %.3f m/s, spin %.2f rad/s, instantaneous Δv %.5f and Δω %.5f; deploy %.2f, rotation %.2f rad in 0.75s" % ["Nest" if nesting else "Attach",normal,before.dot(tangent),spin.length(),instant,angular_step,peak_deploy,angle_sum])

func run() -> void:
	facility=preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed=25
	root.add_child(facility)
	current_scene=facility
	while not facility.world_ready: await physics_frame
	await straight_line()
	for offset: float in [0.0,0.09,0.18]:
		await fast_impact(false,false,true,offset)
		await fast_impact(true,false,false,offset)
		await fast_impact(false,true,false,offset)
	for gap: float in [0.065,0.072,0.080]:
		for offset: float in [0.0,0.12]:
			await tight_gate(gap,offset)
	await tight_gate(0.065,0,false,0.015)
	await tight_gate(0.065,0,true)
	await tight_gate(0.072,0,true)
	for normal: Vector3 in [Vector3.UP,Vector3.RIGHT,Vector3.DOWN,Vector3(0.6,0.8,0)]:
		await normal_jump(normal)
	await moving_jump()
	await relative_approach()
	await rolling_attempt(Vector3.UP,false)
	await rolling_attempt(Vector3.RIGHT,true)
	facility.queue_free()
	await frames(3)
	print("RD-025A handling audit: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
