class_name FusionEffects
extends Node3D
## All measurements are metres. Tool origin is the ceramic aperture, -Z forward.
const WHIP_M := 6.10
const TAIL := Vector3(0,0,.25)
const COIL_RADIUS := .135
const TURN_SEGMENTS := 20
var _tool: Node3D
var _cable: MultiMesh
var _last_socket := Transform3D.IDENTITY
var _last_tail := Vector3.INF
var _guide: MeshInstance3D
var _spot: MeshInstance3D
var _pool: Node3D
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _hiss: AudioStreamPlayer3D
var _active := false
var _clock := 0.0
var _afterglow := 0.0
static var _weld_finish: StandardMaterial3D
static var _loop: AudioStreamWAV

static func _part(parent: Node3D, mesh: Mesh, finish: Material, at: Vector3) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = finish
	shape.position = at
	parent.add_child(shape)
	return shape

## Turned profile dimensions in mm. Radii are specified front to back.
static func _turn(parent: Node3D, start: float, stop: float, fore: float, aft: float, finish: String, sides := 24) -> void:
	var sleeve := CylinderMesh.new()
	sleeve.top_radius = fore * .001
	sleeve.bottom_radius = aft * .001
	sleeve.height = (stop - start) * .001
	sleeve.radial_segments = sides
	sleeve.rings = 0
	var piece := _part(parent, sleeve, FacilityPalette.get_surface(finish), Vector3.BACK * (start + stop) * .0005)
	piece.rotation.x = -PI/2

static func handpiece() -> Node3D:
	var body := Node3D.new()
	body.name = "LF_Handpiece"
	_turn(body,0,2,4,4,"graphite")
	_turn(body,1,24,6,12,"ceramic")
	_turn(body,24,36,12,13,"stainless",8)
	_turn(body,36,67,12,15,"graphite")
	for i in 5:
		_turn(body,37+i*6,40+i*6,16,16,"machined")
	_turn(body,67,73,16,18,"yellow")
	_turn(body,73,100,18,25,"ivory")
	_turn(body,100,104,25,25,"rubber")
	_turn(body,104,178,25,25,"ivory")
	_turn(body,178,183,25,25,"yellow")
	_turn(body,183,202,25,21,"graphite")
	_turn(body,202,211,19,19,"machined",8)
	_turn(body,211,250,14,9,"rubber")
	for i in 4:
		_turn(body,213+i*8,217+i*8,15-i,15-i,"graphite")
	var grip := Node3D.new()
	body.add_child(grip)
	grip.position.z = .154
	grip.rotation.x = 1.37
	grip.scale.x = .76
	_turn(grip,12,44,28,22,"service_green")
	_turn(grip,44,121,22,21,"rubber")
	for i in 7:
		_turn(grip,52+i*9,54+i*9,22.6,22.6,"graphite")
	_turn(grip,121,129,21,24,"service_green")
	_turn(grip,129,133,24,22,"graphite")
	var trigger := BoxMesh.new()
	trigger.size = Vector3(.018,.03,.014)
	_part(body, trigger, FacilityPalette.get_surface("yellow"), Vector3(0,-.039,.135)).rotation.x = -.25
	for i in 3:
		var window := BoxMesh.new()
		window.size = Vector3(.014,.003,.006)
		_part(body, window, FacilityPalette.get_surface("sky_lens"), Vector3(0,.024,.132+i*.011))
	return body

static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.emission_enabled = true
	surface.emission = color
	surface.emission_energy_multiplier = energy
	return surface

## One draw per run. Rippled crown falls off to a temper band along both toes.
## A dark fissure replaces the crown after failure. The host owns the local mesh.
static func bead(start: Vector3, end: Vector3, normal: Vector3, failed: bool, hot: bool) -> Node3D:
	var axis := start.direction_to(end)
	if axis.is_zero_approx():
		return Node3D.new()
	var n := normal.slide(axis).normalized()
	if n.is_zero_approx():
		n = (Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).slide(axis).normalized()
	var side := axis.cross(n)
	var steps := clampi(ceili(start.distance_to(end)/.00135), 3, 128)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := [Color("9d825e"),Color("6a6079"),Color("868e93"),Color("b3bfc1"),Color("868e93"),Color("6a6079"),Color("9d825e")]
	if failed:
		tint = [Color("745348"),Color("55413b"),Color("8f7061"),Color("211e20"),Color("81635a"),Color("55413b"),Color("745348")]
	var widths := [-.008,-.0055,-.003,0.0,.003,.0055,.008]
	var heights := [.00024,.0008,.0038,.005,.0038,.0008,.00024]
	for i in steps+1:
		var t := float(i)/steps
		for j in 7:
			var ripple := sin(i*1.75 - absf(j-3)*.75)
			var height := float(heights[j]) * (1.0 + .09*ripple)
			if failed and j == 3:
				height = .0003
			var base := start.lerp(end,t)
			var lateral := float(widths[j]) + (.00065*ripple if failed and j == 3 else 0.0)
			surface.set_color(tint[j])
			surface.add_vertex(base + side*lateral + n*height)
			if i > 0 and j > 0:
				var p := i*7+j
				for index in [p-8,p-1,p,p-8,p,p-7]:
					surface.add_index(index)
	surface.generate_normals()
	if _weld_finish == null:
		_weld_finish = StandardMaterial3D.new()
		_weld_finish.vertex_color_use_as_albedo = true
		_weld_finish.roughness = .42
		_weld_finish.metallic = .58
		_weld_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var run := MeshInstance3D.new()
	run.mesh = surface.commit()
	run.material_override = _weld_finish
	run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if hot and not failed:
		var warm := _weld_finish.duplicate() as StandardMaterial3D
		warm.emission_enabled = true
		warm.emission = Color("ff6424")
		warm.emission_energy_multiplier = 2.5
		run.material_override = warm
		run.tree_entered.connect(func():
			var cooling := run.create_tween()
			cooling.tween_property(warm, "emission_energy_multiplier", 0.0, .86).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			cooling.tween_property(run, "material_override", _weld_finish, 0.0)
		, CONNECT_ONE_SHOT)
	return run

func _ready() -> void:
	_tool = handpiece()
	add_child(_tool)
	_tool.hide()
	var jacket := CylinderMesh.new()
	jacket.height = 1.0
	jacket.top_radius = .008
	jacket.bottom_radius = .008
	jacket.radial_segments = 8
	jacket.rings = 0
	jacket.material = FacilityPalette.get_surface("rubber")
	_cable = MultiMesh.new()
	_cable.mesh = jacket
	_cable.transform_format = MultiMesh.TRANSFORM_3D
	_cable.instance_count = 192
	_cable.visible_instance_count = 0
	var tether := MultiMeshInstance3D.new()
	tether.multimesh = _cable
	add_child(tether)
	var line := CylinderMesh.new()
	line.top_radius = .00045
	line.bottom_radius = .00045
	line.height = 1
	line.radial_segments = 6
	var pilot := _glow(Color("ff291c"),.7)
	_guide = _part(self,line,pilot,Vector3.ZERO)
	_guide.hide()
	_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool = Node3D.new()
	add_child(_pool)
	_pool.hide()
	var dot := SphereMesh.new()
	dot.radius = .003
	dot.height = .006
	_spot = _part(_pool,dot,pilot,Vector3.ZERO)
	var point := SphereMesh.new()
	point.radius = .007
	point.height = .014
	_part(_pool,point,_glow(Color("fff3bb"),3.0),Vector3.ZERO).name = "FusionPoint"
	_light = OmniLight3D.new()
	_light.light_color = Color("ffab65")
	_light.omni_range = .46
	_light.shadow_enabled = false
	_pool.add_child(_light)
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.amount = 15
	_sparks.lifetime = .19
	_sparks.lifetime_randomness = .45
	_sparks.direction = Vector3.UP
	_sparks.spread = 65
	_sparks.gravity = Vector3.DOWN * 9.81
	_sparks.initial_velocity_min = .65
	_sparks.initial_velocity_max = 1.9
	_sparks.particle_flag_align_y = true
	_sparks.local_coords = false
	var fleck := BoxMesh.new()
	fleck.size = Vector3(.0014,.014,.0014)
	fleck.material = _glow(Color("ff972e"),1.8)
	_sparks.mesh = fleck
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.add_child(_sparks)
	_hiss = AudioStreamPlayer3D.new()
	_hiss.bus = &"Equipment"
	_hiss.max_distance = 14.0
	_hiss.volume_db = -12
	_pool.add_child(_hiss)

## One cached, seamless second of inverter harmonics, filtered hiss and
## occasional short decaying pops. Use a private seed to avoid changing gameplay.
static func _buzz() -> AudioStreamWAV:
	if _loop != null:
		return _loop
	const RATE := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 29031
	var data := PackedByteArray()
	data.resize(RATE*2)
	var prev := 0.0
	var pop := 0.0
	for i in RATE:
		var phase := float(i)*TAU/RATE
		var noise := rng.randf_range(-1,1)
		pop = .43 if rng.randf()<.0012 else pop*.988
		var hiss := (.12 + .04*sin(phase*97)) * (noise-.6*prev)
		var hum := .105*sin(phase*194) + .052*sin(phase*582) + .032*sin(phase*1358)
		data.encode_s16(i*2,roundi((hiss+noise*pop+hum)*31500))
		prev = noise
	_loop = AudioStreamWAV.new()
	_loop.format = AudioStreamWAV.FORMAT_16_BITS
	_loop.mix_rate = RATE
	_loop.data = data
	_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_loop.loop_end = RATE
	return _loop

static func _span(a: Vector3,b: Vector3) -> Transform3D:
	var y := a.direction_to(b)
	var x := y.cross(Vector3.RIGHT if absf(y.x)<.9 else Vector3.UP).normalized()
	return Transform3D(Basis(x,b-a,x.cross(y)),(a+b)*.5)

func _link(index: int,a: Vector3,b: Vector3) -> int:
	if a.distance_squared_to(b)<.000001:
		return index
	var pose := _span(a,b)
	pose.basis.y += pose.basis.y.normalized()*.003
	_cable.set_instance_transform(index,pose)
	return index+1

## Reserve slack for a hanging free span and pay out the rest from the reel.
## This visual approximation applies no forces and has no persistent state.
func _whip(socket: Vector3, basis: Basis, tail: Vector3) -> void:
	var inverse := global_transform.affine_inverse()
	var frame := inverse * Transform3D(basis,socket)
	if _last_tail == tail and _last_socket == frame:
		return
	_last_tail = tail
	_last_socket = frame
	var spare := maxf(0,WHIP_M-socket.distance_to(tail))
	var turns := maxf(0,spare-.85)/(TAU*COIL_RADIUS)
	var count := 0
	var previous := inverse*socket
	var last := socket
	# Lead out past the connector before wrapping around the reel.
	var offset := Vector3(.095,0,.022) * minf(1,turns*2)
	last += basis*offset
	count = _link(count,previous,inverse*last)
	previous = inverse*last
	for i in ceili(TURN_SEGMENTS*turns):
		var turn := minf(turns,float(i+1)/TURN_SEGMENTS)
		var angle := turn*TAU
		var spiral := Vector3(COIL_RADIUS*sin(angle),COIL_RADIUS*(cos(angle)-1),.017*turn)
		last = socket + basis*(spiral+offset)
		var at := inverse*last
		count = _link(count,previous,at)
		previous = at
	var slack := clampf(WHIP_M - turns*TAU*COIL_RADIUS - offset.length() - last.distance_to(tail),0.0,1.1)
	var droop := .42*sqrt(slack*(2*last.distance_to(tail)+slack))
	var bow := (basis.z*.35+Vector3.DOWN*droop)*minf(1.0,slack*2)
	for step in range(1,29):
		var t := float(step)/28
		var world := last.lerp(tail,t)+bow*(4*t*(1-t))
		world.y = maxf(.012,world.y)
		var at := inverse*world
		count = _link(count,previous,at)
		previous = at
	_cable.visible_instance_count = count

func update_tool(delta: float, socket: Vector3, nozzle: Transform3D, target: Vector3, normal: Vector3, equipped: bool, firing: bool, socket_basis := Basis.IDENTITY, dock := Vector3.INF) -> void:
	_clock += delta
	_tool.visible = equipped
	if equipped:
		_tool.global_transform = nozzle
	var tail := nozzle * TAIL if equipped else dock
	_whip(socket,socket_basis,tail if tail.is_finite() else socket)
	var guide := equipped and target.is_finite() and nozzle.origin.distance_to(target) < .65
	_guide.visible = guide and nozzle.origin.distance_to(target) > .001
	_pool.visible = guide
	if guide:
		var n := normal.normalized() if normal.length_squared()>.001 else nozzle.basis.z
		_pool.global_position = target+n*.002
		_light.position = n*.035
		_sparks.direction = n
		if _guide.visible:
			_guide.global_transform = _span(nozzle.origin,target)
	# Smooth sub-millimetre gaps between samples without extending deposition.
	_afterglow = .055 if firing else maxf(0.0,_afterglow-delta)
	if not guide:
		_afterglow = 0.0
	firing = _afterglow > 0.0
	_spot.visible = not firing
	_pool.get_node("FusionPoint").visible = firing
	_light.visible = firing
	_light.light_energy = .57+.075*sin(_clock*133.0)
	if firing == _active:
		return
	_active = firing
	_sparks.emitting = firing
	if firing:
		FacilitySound.play(_pool,&"switch",.75)
		_hiss.stream = _buzz()
		_hiss.play()
	else:
		_hiss.stop()
		FacilitySound.play(_pool,&"latch",.38)
