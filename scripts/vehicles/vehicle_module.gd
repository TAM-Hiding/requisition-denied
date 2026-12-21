class_name VehicleModule
extends MachineComponent

var oem_label := ""
var oem_primary := false
var oem_slot := 0
var oem_pose := 0.0
var pose_goal := 0.0
var handedness := 0
## Mechanical selector on a control cluster. Propulsion requests never persist.
var pilot_steering := -1 # Unset chooses the default for the current build.
var parking_brake := false
var park_on_commission := true
var wheel_radius := 0.0
var motor_force_n := 0.0
var rated_capacity_kg := 0.0
const EYE_POINT := Vector3(0,0.085,0)
var eye_point := EYE_POINT
var occupant_kg := 0.0
var seat_point := Vector3(0,0.36,0)
var rotor: Node3D
var indicator: MeshInstance3D

func rider_center() -> Vector3:
	return seat_point + Vector3.UP*0.36

func _ready() -> void:
	super()
	add_to_group(&"vehicle_modules")
	if has_meta(&"oem_rig"):
		lock_rotation = false
		OemLimbs.rebind(self,null)

func configure(entry: Dictionary) -> void:
	module_kind = entry.kind
	parking_brake = module_kind == &"cluster"
	stage = entry.stage
	handedness = entry.handedness
	capacity_wh = entry.capacity_wh
	charge_wh = capacity_wh
	power_w = entry.power_w
	wheel_radius = entry.wheel_radius
	motor_force_n = entry.motor_force_n
	if String(entry.recipe).begins_with("oem_"):
		OemCatalog.build(self,entry)
		return
	var size: Vector3 = entry.size
	var skin := MachineSkin.new()
	match module_kind:
		&"wheel", &"caster":
			build_wheel(skin)
		&"cluster":
			plate(skin,size.x,size.z)
			skin.casting(Vector3(0,0.065,0),Vector3(0.18,0.102,0.14),&"teal",0.012)
			collider(Vector3(0,0.066,0),Vector3(0.18,0.102,0.14))
			skin.block(Vector3(0,0.118,0),Vector3(0.148,0.005,0.090),&"graphite")
			for i in 2:
				skin.tube(Vector3(-0.050+i*0.027,0.120,0.019),Vector3(-0.050+i*0.027,0.124,0.019),0.008,&"plastic",12)
			indicator = WorkshopEquipmentVisual.box(self,Vector3(0.039,0.005,0.009),Vector3(0.036,0.122,0.018),FacilityPalette.get_surface("plastic"))
			mark("↑  FWD  ↑",Vector3(0.006,0.122,-0.025),0.00036)
			mark("RD MOTIVE   VC-1",Vector3(0,0.009,-0.090),0.00033)
			skin.tube(Vector3(0.08,0.065,0),Vector3(0.099,0.065,0),0.023,&"machined",8,0.013)
		&"seat":
			plate(skin,size.x,size.z)
			skin.casting(Vector3(0,0.166,0),Vector3(0.08,0.308,0.10),&"cast")
			skin.casting(Vector3(0,0.325,0),Vector3(0.38,0.07,0.36),&"rubber")
			skin.casting(Vector3(0,0.52,0.166),Vector3(0.36,0.30,0.055),&"rubber",0.021)
			skin.casting(Vector3(0,0.287,0.012),Vector3(0.31,0.022,0.32),&"slate")
			for side: float in [-1,1]:
				skin.block(Vector3(side*0.115,0.389,0.176),Vector3(0.026,0.211,0.022),&"cast",Basis(Vector3.RIGHT,0.19))
				skin.casting(Vector3(side*0.167,0.361,0.006),Vector3(0.036,0.026,0.29),&"graphite",0.013)
			for level in 3:
				var rib_y := 0.42+level*0.068
				skin.casting(Vector3(0,rib_y,0.137),Vector3(0.295,0.025,0.012),&"graphite",0.006)
			skin.tube(Vector3(-0.060,0.147,0),Vector3(0.060,0.147,0),0.023,&"machined",12)
			skin.tube(Vector3(-0.076,0.147,0),Vector3(-0.057,0.147,0),0.031,&"graphite",8)
			collider(Vector3(0,0.16,0),Vector3(0.08,0.30,0.10))
			collider(Vector3(0,0.325,0),Vector3(0.38,0.07,0.36))
			collider(Vector3(0,0.52,0.166),Vector3(0.36,0.30,0.055))
			mark("RD MOTIVE   OS-1",Vector3(0,0.009,-0.222),0.00048)
		&"battery":
			plate(skin,size.x,size.z)
			var h := size.y - 0.026
			var at := Vector3(0,h*0.5+0.008,0)
			var shell := Vector3(size.x*0.77,h,size.z*0.82)
			var sprint: bool = entry.recipe==VehicleCatalog.SPRINT
			skin.casting(at,shell,&"teal" if sprint else &"olive",0.012)
			collider(at,shell)
			for side: float in [-1,1]:
				skin.block(Vector3(side*shell.x*0.33,h+0.012,0),Vector3(0.015,0.008,shell.z*0.95),&"graphite")
				skin.tube(Vector3(side*shell.x*0.30,h+0.016,-shell.z*0.34),Vector3(side*shell.x*0.30,h+0.024,-shell.z*0.34),0.014,&"red" if side>0 else &"cast",12)
			if sprint:
				# Keep cooling fins and the high-current bus markings inside
				# the original plate footprint and below the terminal guards.
				for sign_x: float in [-1.,1.]:
					skin.block(Vector3(sign_x*shell.x*.507,at.y,0),Vector3(.005,h*.82,shell.z*.86),&"graphite")
					for i in 12:
						var vent := Vector3(sign_x*(shell.x*.5+.006),at.y,(i-5.5)*.018)
						skin.block(vent,Vector3(.008,h*.74,.006),&"machined")
					skin.block(Vector3(0,h+.009,sign_x*.036),Vector3(.145,.002,.006),&"yellow")
					for i in 3:
						var stripe := Vector3((i-1)*.031,at.y,sign_x*(shell.z*.5+.001))
						skin.block(stripe,Vector3(.016,h*.48,.002),&"yellow",Basis(Vector3.BACK,-.33))
				mark("BP-II S   7 kW",Vector3(0,h+.010,-.013),.00055)
				mark("720 Wh",Vector3(0,h+.010,.013),.00059)
			else:
				mark("BP-%s  /  %d Wh" % [VehicleCatalog.STAGES[stage-1],capacity_wh],Vector3(0,h+0.009,0),0.00032*stage)
		&"eye":
			rated_capacity_kg = 1500.0
			plate(skin,size.x,size.z)
			skin.tube(eye_point-Vector3.BACK*0.013,eye_point+Vector3.BACK*0.013,0.051,&"yellow",20,0.028)
			for side: float in [-1,1]:
				var at := Vector3(side*0.027,0.034,0)
				skin.casting(at,Vector3(0.024,0.054,0.028),&"yellow",0.003)
				collider(at,Vector3(0.024,0.054,0.028))
			for i in 12:
				var a := TAU*i/12.0
				collider(eye_point+Vector3(cos(a),sin(a),0)*0.040,Vector3(0.022,0.021,0.026),Basis(Vector3.BACK,a))
			var point := Marker3D.new()
			point.name = "LiftingEyePoint"
			add_child(point)
			point.position = eye_point
	skin.fit(self,"ChassisHardware",entry.recipe)

func plate(skin: MachineSkin, width: float, depth: float, y := 0.0) -> void:
	var size := Vector3(width,0.016,depth)
	skin.casting(Vector3.UP*y,size,&"slate",0.007)
	collider(Vector3.UP*y,size)
	get_child(-1).set_meta(&"oem_pad",true)
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			var center := Vector3(x*(width*0.5-0.017),y+0.008,z*(depth*0.5-0.017))
			skin.tube(center,center+Vector3.UP*0.0018,0.008,&"machined",12,0.0048)

func build_wheel(skin: MachineSkin) -> void:
	var r := wheel_radius
	var powered := module_kind == &"wheel"
	var width := 0.135*r/0.17 if powered else 0.065
	var plate_w := 0.23*r/0.17 if powered else 0.16
	var mount_y := r+0.032
	plate(skin,plate_w,r*0.92,mount_y)
	for sign_x: float in [-1,1]:
		var at := Vector3(sign_x*(width/2+0.010),mount_y*0.5,0)
		var arm := Vector3(0.014,mount_y,0.052)
		skin.casting(at,arm,&"cast",0.004)
		collider(at,arm)
	if powered:
		var gear := Vector3(width/2+0.027,0.032,0)
		skin.casting(gear,Vector3(0.044,r*0.65,r*0.85),&"teal",0.010)
		collider(gear,Vector3(0.044,r*0.65,r*0.85))
		for z in 5:
			skin.block(gear+Vector3(0.024,0,(z-2)*0.016),Vector3(0.008,r*0.5,0.006),&"cast")
	var tire := CylinderShape3D.new()
	tire.radius = r-0.016
	tire.height = width
	add_shape(tire,Vector3.ZERO,Basis(Vector3.BACK,PI/2))
	rotor = Node3D.new()
	rotor.name = "WheelRotor"
	add_child(rotor)
	var rotor_key := "wheel_rotor_%s_%d_%d" % [module_kind,stage,handedness]
	if powered:
		var legend := "MW-%s   %s   ↑" % [VehicleCatalog.STAGES[stage-1],"LH" if handedness == 1 else "RH"]
		mark(legend,Vector3(0,mount_y+0.009,0),0.00034)
		# On an installed wheel the deck covers the upper marking. Repeat
		# the model and handedness on a fixed, recessed gearbox plate.
		var badge := Vector3(width/2+0.055,0.032,0)
		skin.block(badge,Vector3(0.003,r*0.18,r*0.68),&"graphite")
		var side_label := mark(legend.left(-3),badge+Vector3.RIGHT*0.002,0.00027*r/0.17)
		side_label.rotation = Vector3(0,PI/2,0)
	if MachineSkin.cached(rotor,"WheelAndRollers",rotor_key):
		return
	var tread := MachineSkin.new()
	var hub_r := r*(0.68 if powered else 1.0)
	tread.tube(Vector3.LEFT*width*0.46,Vector3.RIGHT*width*0.46,hub_r,&"graphite" if powered else &"rubber",24)
	for side: float in [-1,1]:
		tread.tube(Vector3.RIGHT*side*width*0.45,Vector3.RIGHT*side*width*0.53,r*0.46,&"machined",18)
		tread.tube(Vector3.RIGHT*side*width*0.53,Vector3.RIGHT*side*width*0.57,r*0.23,&"yellow",6)
	if powered:
		for i in 10:
			var a := i*TAU/10.0
			var radial := Vector3(0,cos(a),sin(a))
			var tangent := Vector3(0,-sin(a),cos(a))
			var center := radial*(r*0.79)
			var shaft := (Vector3.RIGHT - tangent*handedness).normalized()
			var length := width*0.78
			tread.tube(center-shaft*length,center+shaft*length,r*0.065,&"machined",8)
			tread.tube(center-shaft*length*0.77,center+shaft*length*0.77,r*0.205,&"rubber",12)
	tread.fit(rotor,"WheelAndRollers",rotor_key)

func animate_wheel(angular_speed_rad_s: float, delta: float) -> void:
	if rotor != null and is_finite(angular_speed_rad_s):
		rotor.rotation.x = fmod(rotor.rotation.x+angular_speed_rad_s*delta,TAU)

func collider(at: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = size
	add_shape(box,at,orientation)

func add_shape(shape_resource: Shape3D, at: Vector3, orientation: Basis) -> void:
	var hit := CollisionShape3D.new()
	hit.name = "CollisionShape3D"
	hit.shape = shape_resource
	hit.transform = Transform3D(orientation,at)
	add_child(hit,true)

func mark(caption: String, at: Vector3, pixels: float) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 24
	label.pixel_size = pixels
	label.outline_size = 0
	label.double_sided = false
	label.rotation.x = -PI/2
	label.position = at
	add_child(label)
	return label

func inspection_information() -> Dictionary:
	var info := super()
	match module_kind:
		&"battery":
			info.description += "\nTraction supply · %.1f / %.0f Wh · %.0f W continuous" % [charge_wh,capacity_wh,power_w]
		&"wheel":
			info.description += "\n%s-hand roller set · %.0f N · %.0f W" % ["Left" if handedness == 1 else "Right",motor_force_n,power_w]
		&"eye":
			info.description += "\nMarked lifting capacity · %.0f kg" % rated_capacity_kg
	return info
