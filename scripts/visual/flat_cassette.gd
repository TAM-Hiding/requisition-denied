extends RefCounted
## Formed pressings and contact hardware in metres. Only the pawls and
## gauge lamps change. Share every static casting between previews and stock.
const Formed := preload("res://scripts/visual/formed.gd")
const TOP := Basis(Vector3.RIGHT,-PI/2)
const SIDE := Basis(Vector3.UP,PI/2)
const PAINT := [&"ivory",&"teal",&"service_green",&"slate",&"olive"]
static var _legends := {}

class Gauge extends Node3D:
	var level := -1

	func refresh(wh: float,rating: float) -> void:
		var segments := clampi(ceili(wh*5./rating),0,5) if rating>0. else 0
		if level == segments: return
		level = segments
		for i in get_child_count():
			get_child(i).visible = i < level

static func build(body: VehicleModule,entry: Dictionary) -> void:
	var cached := MachineSkin.cached(body,"PowerHousing",entry.recipe)
	var s := Formed.new() if not cached else null
	if entry.kind=="battery_socket":
		_receiver(body,entry,s)
	else:
		_pack(body,entry,s)
	if s: s.fit(body,"PowerHousing",entry.recipe)

# Physical type also appears in the mesh-only OEM turntable.
static func _legend(body: VehicleModule,caption: String,at: Vector3,width: float,
		ink := &"ivory",pose := TOP) -> MeshInstance3D:
	if not _legends.has(caption):
		var text := TextMesh.new()
		text.text = caption
		text.depth = 0.
		text.font_size = 48
		text.pixel_size = .001
		_legends[caption] = text
	var mesh: TextMesh = _legends[caption]
	var box := mesh.get_aabb()
	var ratio := width/maxf(box.size.x,.001)
	var label := MeshInstance3D.new()
	label.name = "Stamped"
	label.mesh = mesh
	label.material_override = FacilityPalette.get_surface(ink)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.transform = Transform3D(pose.scaled(Vector3.ONE*ratio),at-pose*box.get_center()*ratio)
	body.add_child(label,true)
	return label

static func _arrow(s: Formed,at: Vector3,w: float) -> void:
	s.panel([Vector2(-w,0),Vector2(0,w),Vector2(w,0),Vector2(w,-w*.55),
		Vector2(0,w*.45),Vector2(-w,-w*.55)],.00025,at,&"yellow",TOP)

static func _pack(body: VehicleModule,entry: Dictionary,s: Formed) -> void:
	var size: Vector3 = entry.size
	var i := int(entry.recipe.right(2))-1
	var w := size.x-.026
	var d := size.z-.010
	var h := size.y
	var face := h-minf(h*.083,.006)
	var plate := Vector3(0,face,-d*.166)
	var gauge := Gauge.new()
	gauge.name = "FuelGauge"
	body.add_child(gauge)
	for k in 5:
		var at := plate+Vector3((k-2)*w*.055,.0006,d*.117)
		var lens := Vector3(w*.046,d*.037,.0005)
		if s: s.shell(at,lens,&"plastic",.0007,.0001,TOP,2)
		var key: String = entry.recipe+"_lamp"
		if not MachineSkin.cached(gauge,"Bar",key):
			var led := Formed.new()
			led.shell(Vector3.ZERO,lens,&"sky_lens",.0007,.0001,TOP,2)
			led.fit(gauge,"Bar",key)
		gauge.get_child(-1).position = at+Vector3.UP*.00035
	body.charge_changed.connect(gauge.refresh)
	gauge.refresh(body.charge_wh,body.capacity_wh)
	var title := String(entry.title).to_upper().replace(" · ","   ")
	_legend(body,title,plate+Vector3(0,.00054,-d*.105),w*.366)
	_legend(body,"%d Wh   /   %d W" % [entry.capacity_wh,entry.power_w],plate+Vector3(0,.00054,d*.014),w*.389,&"cream")
	if not s: return
	var color: StringName = PAINT[i]
	# Rolled base edges with exposed, 10 mm latch lands on both sides.
	s.shell(Vector3.UP*.0057,Vector3(size.x,size.z,.0086),&"slate",.006,.0012,TOP)
	s.shell(Vector3(0,.0014,-size.z*.275),Vector3(w*.68,.025,.0006),&"rubber",.003,.0001,TOP,2)
	s.shell(Vector3(0,.00075,size.z*.23),Vector3(w*.88,size.z*.38,.0015),&"graphite",.004,.0004,TOP,2)
	for side: int in [-1,1]:
		s.shell(Vector3(side*(w*.5+.003),.00075,0),Vector3(.013,d*.893,.0015),&"graphite",.003,.0004,TOP,2)
		var shoe := Vector3(side*(w*.5+.006),.01005,0)
		s.shell(shoe,Vector3(.010,d*.42,.00015),&"machined",.003,0.,TOP)
	# Socket blades engage a recessed, asymmetric two-pole well at -Z.
	# Opposing combs each reach .535 mm into a 1.07 mm protected gap.
	_contacts(s,Vector3(0,.00107,-size.z*.275),size.x,PI)
	var shoulder := h*.52+.004
	s.shell(Vector3.UP*(.01+shoulder)*.5,Vector3(w,d,shoulder-.010),&"graphite",d*.087,.0015,TOP)
	# Riveted service cover below the carry recess. The larger chassis
	# gain deeper side vents and multiple pull tabs for a two-hand lift.
	var wall := shoulder-.010
	var rear := Vector3(0,.010+wall*.52,d*.5-.00025)
	s.shell(rear,Vector3(w*.718,wall*.64,.00045),&"slate",wall*.095,.0001,Basis.IDENTITY,2)
	for k in i+1:
		s.block(rear+Vector3((k-i*.5)*w*.045,0,.00035),Vector3(w*.019,wall*.45,.00022),&"yellow",Basis(Vector3.BACK,-.32))
	for side: int in [-1,1]:
		var stud := rear+Vector3(side*w*.318,0,.00021)
		s.rod(stud,stud+Vector3.BACK*.0004,wall*.155,&"stainless",.0002,8)
		s.rod(stud+Vector3.BACK*.0004,stud+Vector3.BACK*.0005,wall*.084,&"rubber",0.,6)
		for j in range(3+i*2):
			var rib := Vector3(side*(w*.5-.00017),rear.y,(float(j)/(2.+i*2.)-.5)*d*.62)
			s.shell(rib,Vector3(d*.025,wall*.66,.00065),&"cast",.0006,.0001,SIDE,2)
	var deck := face-shoulder
	s.shell(Vector3(0,shoulder+deck*.5,-d*.198),Vector3(w,d*.604,deck),color,d*.063,.0013,TOP)
	s.shell(plate,Vector3(w*.46,d*.341,.00085),&"graphite",d*.029,.0002,TOP)
	# A true recessed pocket. A pair of full-size lifting bails replaces
	# the single pull on industrial and heavy cartridges.
	var handles := 1 if i < 3 else 2
	var band := w*.753/handles
	for k in handles:
		var x := (k-.5*(handles-1))*band
		var p := Vector3(x,shoulder,d*.296)
		s.shell(p,Vector3(band*.94,d*.298,.001),&"rubber",.005,.0004,TOP)
		var end := band*.365
		var r := minf((h-shoulder)*.206,.009)
		var lift := h-shoulder-r*1.7
		for dir: int in [-1,1]:
			var lug := Vector3(x+end*dir,shoulder,d*.296)
			s.rod(lug,lug+Vector3.UP*lift,r*.81,&"machined",.0005,12)
			s.rod(lug,lug+Vector3.UP*r*.68,r*1.53,&"cast",.0005,12)
		var mid := p+Vector3.UP*lift
		s.rod(mid-Vector3.RIGHT*(end+r*.72),mid+Vector3.RIGHT*(end+r*.72),r,&"yellow",.001,16)
		s.rod(mid-Vector3.RIGHT*end*.83,mid+Vector3.RIGHT*end*.83,r*1.25,&"rubber",.001,16)
		for rib in 7:
			var loc := mid+Vector3.RIGHT*(rib-3)*end*.199
			s.ring(loc,Vector3.RIGHT,r*1.25,r*.051,&"graphite",12,4)
	# Chamfered skids project past the controls, with cast end returns.
	for side: int in [-1,1]:
		var rail := Vector3(side*w*.444,shoulder+deck*.5,d*.290)
		s.shell(rail,Vector3(w*.109,d*.413,deck),color,.004,.001,TOP)
		var guard := Vector3(side*w*.443,face,-d*.002)
		s.shell(guard,Vector3(w*.080,d*.955,(h-face-.00055)*2),&"machined",.004,.001,TOP,3)
		s.shell(guard+Vector3.UP*(h-face-.0005),Vector3(w*.041,d*.59,.001),&"graphite",.0015,.0002,TOP,2)
		for end: int in [-1,1]:
			var stud := Vector3(guard.x,h-.00055,end*d*.389)
			s.rod(stud-Vector3.UP*.0003,stud+Vector3.UP*.0002,w*.022,&"stainless",.00012,12)
			s.rod(stud+Vector3.UP*.0002,stud+Vector3.UP*.00046,w*.013,&"graphite",0,6)
		# Raised louvres with open channels over the dark heat spreader.
		var sink := Vector3(side*w*.317,face,-d*.178)
		s.shell(sink,Vector3(w*.113,d*.412,.0006),&"graphite",.002,.0002,TOP,2)
		var fins := 4+i*2
		for j in fins:
			var rib := sink+Vector3(0,.0004,d*.374*((j+.5)/fins-.5))
			s.block(rib,Vector3(w*.101,(h-face)*.94,d*.128/fins),&"aluminum")
		var shoe := Vector3(side*w*.145,face+.00005,-d*.413)
		s.shell(shoe,Vector3(d*.080,d*.078,.0004),&"red" if side>0 else &"graphite",.0014,.00015,TOP,2)
		s.block(shoe+Vector3.UP*.00031,Vector3(d*.050,.0002,d*.010),&"ivory")
		if side > 0:
			s.block(shoe+Vector3.UP*.00032,Vector3(d*.010,.0002,d*.050),&"ivory")
	_arrow(s,Vector3(0,face+.00020,-d*.403),d*.046)

static func _contacts(s: Formed,center: Vector3,w: float,angle: float) -> void:
	var pose := Basis(Vector3.RIGHT,angle)
	var face := pose*TOP
	for dir: int in [-1,1]:
		var at := center+Vector3(w*.181*dir,0,0)
		var rail := w*.086 if dir<0 else w*.112
		s.shell(at,Vector3(rail,.016,.0003),&"graphite",.002,.00008,face,2)
		s.shell(at+pose*Vector3.UP*.00017,Vector3(rail*.82,.013,.0003),&"red" if dir>0 else &"rubber",.001,.00008,face,2)
		for j in 3:
			var pin := at+pose*Vector3((j-1)*rail*.208,.00041,0)
			s.block(pin,Vector3(rail*.149,.00025,.009),&"yellow")

static func _receiver(body: VehicleModule,entry: Dictionary,s: Formed) -> void:
	var size: Vector3 = entry.size
	var x := size.x*.5-.032
	var z := size.z*.5-.030
	if s:
		s.shell(Vector3.UP*.008,Vector3(size.x,size.z,.016),&"slate",.009,.0015,TOP)
		for side: int in [-1,1]:
			var center := Vector3(side*(x+.012),.031,0)
			s.shell(center,Vector3(z*1.80,.030,.016),&"service_green",.004,.001,SIDE)
			s.rod(center,center+Vector3.UP*.022,.0054,&"machined",.0008,12)
			for end: int in [-1,1]:
				var pin := center+Vector3(0,.015,end*z*.66)
				s.rod(pin-Vector3.UP*.002,pin+Vector3.UP*.0004,.0045,&"stainless",.0005,12)
				s.rod(pin+Vector3.UP*.00035,pin+Vector3.UP*.00055,.0023,&"graphite",0.,6)
			s.shell(Vector3(0,.024,side*(z+.010)),Vector3(x*1.08,.016,.012),&"cast",.004,.001)
			for end: int in [-1,1]:
				var corner := Vector3(side*(x+.015),.016,end*(z+.013))
				s.tube(corner,corner+Vector3.UP*.0005,.007,&"stainless",16,.004)
				s.rod(corner,corner+Vector3.UP*.0002,.004,&"graphite",0.,12)
		_contacts(s,Vector3(0,.016,-2*z*.275),x*2,0.)
		_arrow(s,Vector3(0,.03225,-z-.010),.005)
		s.shell(Vector3(0,.0163,z+.022),Vector3(x*.96,.012,.0006),&"graphite",.002,.0001,TOP,2)
	var code: String = entry.recipe.right(2)
	_legend(body,"BS-"+code+"   /   RELEASE",Vector3(0,.0168,z+.022),minf(x*.87,.120),&"yellow")
	for side: int in [-1,1]:
		var keeper := Node3D.new()
		keeper.name = "Keeper%d" % (side+1)
		keeper.position = Vector3(side*(x+.012),.049,0)
		body.add_child(keeper)
		if not MachineSkin.cached(keeper,"Pawl","flat_dog"):
			var dog := Formed.new()
			dog.shell(Vector3(-.005,0,0),Vector3(.030,.015,.006),&"yellow",.005,.001,TOP)
			dog.shell(Vector3(-.016,-.011,0),Vector3(.008,.022,.013),&"yellow",.002,.0008)
			dog.rod(Vector3.UP*.003,Vector3.UP*.005,.004,&"cast",0,6)
			dog.fit(keeper,"Pawl","flat_dog")
	var empty := _legend(body,"BP-"+code+"    /    OPEN",Vector3(0,.017,z*.15),x*1.11,&"yellow")
	empty.name = "EmptyTray"
	OemFrames.latch(body,false)
