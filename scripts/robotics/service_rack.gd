extends RefCounted
## RS-1. Two matching shoulder seats, two foot hangers, and two independent
## battery backplates. A stand is loose stock, never a second controller.
const HIP := 1.085
const HEIGHT := HIP+.4712
const MASS := 56.
const SOCKET := Vector3(0,1.35,.300)
const GAP := .340

static func article() -> Dictionary:
	var row := VehicleCatalog.item("oem_rs1","service_stand","RS-1 · Exchange stand",MASS,Vector3(.814,1.735,.83))
	row.merge({"description":"E · Exchange at a parked RF-II. Upper pack feeds lower at 1 kW, 90% efficiency.",
		"rating":"Two 160 mm shoulders and two leg stations","interface":"RS-1 · RF-II",
		"center_of_mass":Vector3(0,.59,.075),"bounds":AABB(Vector3(-.407,0,-.42),row.size)},true)
	return row

static func build(body: VehicleModule) -> void:
	var skin := MachineSkin.new()
	_box(body,skin,Vector3(0,.014,0),Vector3(.700,.028,.28),&"slate")
	for side: float in [-1.,1.]:
		_box(body,skin,Vector3(.29*side,.021,-.280),Vector3(.108,.042,.280),&"graphite")
		_box(body,skin,Vector3(.29*side,.021,.275),Vector3(.108,.042,.270),&"graphite")
		_box(body,skin,Vector3(.29*side,.051,-.355),Vector3(.104,.018,.10),&"yellow")
		_box(body,skin,Vector3(.164*side,1.554,0),Vector3(.14,.112,.12),&"slate")
		_pad(body,skin,Vector3(.242*side,HEIGHT,0),Vector3(.016,.160,.160))
	_box(body,skin,Vector3(0,.061,.239),Vector3(.814,.056,.115),&"slate")
	_box(body,skin,Vector3(0,.832,.242),Vector3(.124,1.49,.082),&"teal")
	_box(body,skin,Vector3(0,HIP+.092,.125),Vector3(.212,.16,.24),&"slate")
	_pad(body,skin,Vector3(0,HIP+.008,0),Vector3(.40,.016,.28))
	_box(body,skin,Vector3(0,HEIGHT,.07),Vector3(.20,.14,.31),&"slate")
	_box(body,skin,Vector3(0,1.652,-.104),Vector3(.446,.164,.035),&"graphite")
	_box(body,skin,Vector3(0,1.716,-.123),Vector3(.384,.008,.006),&"yellow")
	for i in 2:
		var seat := SOCKET-Vector3.UP*GAP*i
		_pad(body,skin,seat-Vector3.BACK*.008,Vector3(.434,.314,.016))
		body.mark("IN  /  1 kW" if i==0 else "OUT  /  900 W",seat+Vector3(0,.146,.001),.00059).rotation = Vector3.ZERO
	var plate := body.mark("RS  /  01    •    E   SERVICE",Vector3(0,1.67,-.123),.00115)
	plate.rotation = Vector3(0,PI,0)
	body.mark("RF-II   /   PARK WITHIN  2 m",Vector3(0,1.61,-.123),.00078).rotation = plate.rotation
	skin.fit(body,"ExchangeStand","oem_rs1")

static func _box(body: VehicleModule,skin: MachineSkin,point: Vector3,size: Vector3,surface: StringName) -> void:
	body.collider(point,size)
	skin.casting(point,size,surface,minf(.007,size[size.min_axis_index()]*.2))

# Only the two shoulders, common hip plate and two battery backings are
# machined lands. Keep the frame, feet and sign out of the pad approach.
static func _pad(body: VehicleModule,skin: MachineSkin,point: Vector3,size: Vector3) -> void:
	_box(body,skin,point,size,&"machined")
	body.get_child(-1).set_meta(&"oem_pad",true)

static func tray(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT,PI*.5),SOCKET-Vector3.UP*GAP*i)

static func transfer(stand: VehicleModule,delta: float) -> void:
	if not stand.functional() or not stand.fastened: return
	var graph := stand.fastening_system
	var cells := {}
	for edge in graph.incident(stand):
		var dock := edge.other(stand) as VehicleModule
		if not dock or dock.module_kind!=&"battery_socket" or edge.empty(): continue
		var seat := stand.global_transform.affine_inverse()*dock.global_transform
		var index := 0 if seat.origin.y>SOCKET.y-GAP*.5 else 1
		if seat.origin.distance_to(tray(index).origin)>.006 or seat.basis.y.dot(Vector3.BACK)<.999: continue
		for link in graph.incident(dock):
			if link.latched and link.a==dock and RoboticsService.valid_supply(link.b):
				if cells.has(index): return
				cells[index] = link.b
	if cells.size()!=2: return
	for member in graph.articulated_members(stand):
		if member is VehicleModule and member.module_kind==&"cluster": return
	var donor: VehicleModule = cells[0]
	var sink: VehicleModule = cells[1]
	var watts := minf(1000.,minf(donor.power_w,sink.power_w))
	var wh := minf(watts*delta/3600.,minf(donor.charge_wh,(sink.capacity_wh-sink.charge_wh)/.9))
	if wh>0.:
		donor.charge_wh = maxf(0.,donor.charge_wh-wh)
		sink.charge_wh = minf(sink.capacity_wh,sink.charge_wh+wh*.9)
