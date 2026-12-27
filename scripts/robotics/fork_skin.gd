extends RefCounted
## Fixed rails, a vertical cross-slide and a machined blade carried by its
## physical link. The bearing block follows the guide, independent of tilt.
const Formed := preload("res://scripts/visual/formed.gd")
const Stamp := preload("res://scripts/visual/flat_cassette.gd")
const TOP := Basis(Vector3.RIGHT,-PI*.5)

static func build(body: VehicleModule,blade: RigidBody3D,entry: Dictionary) -> void:
	var side: float = entry.handedness
	var face := Basis(Vector3.UP,side*PI*.5)
	var plate := Vector3(side*.06,.46,-.224)
	if not MachineSkin.cached(body,"Mast",entry.recipe):
		var skin := Formed.new()
		skin.shell(Vector3.UP*.01,Vector3(.22,.22,.020),&"machined",.015,.003,TOP)
		for x: float in [-.0858,.0858]:
			for z: float in [-.0858,.0858]:
				var port := Vector3(x,.02,z)
				skin.tube(port,port+Vector3.UP*.001,.013,&"slate",16,.007)
		skin.round_box(Vector3(0,.054,-.088),Vector3(.115,.068,.28),&"cast",.007)
		skin.round_box(Vector3(0,.088,-.224),Vector3(.11,1.076,.067),&"service_green",.008)
		for x: float in [-.042,.042]:
			skin.round_box(Vector3(x,.088,-.258),Vector3(.018,1.04,.012),&"stainless",.002)
			skin.rod(Vector3(x,-.401,-.197),Vector3(x,.578,-.197),.012,&"graphite",.004,12)
		skin.round_box(Vector3(0,.10,-.261),Vector3(.042,.968,.005),&"graphite",.002)
		for y in 50:
			skin.block(Vector3(0,y*.019-.368,-.264),Vector3(.028,.005,.003),&"machined")
		for y in [-.430,.606]:
			skin.round_box(Vector3(0,y,-.224),Vector3(.12,.04,.078),&"yellow",.005)
			for x in [-.042,.042]:
				var center := Vector3(x,y,-.262)
				skin.rod(center,center+Vector3.FORWARD*.005,.009,&"cast",.001,6)
		skin.shell(plate-Vector3.RIGHT*side*.003,Vector3(.062,.192,.007),&"yellow",.005,.001,face)
		for i in 12:
			skin.block(Vector3(side*.056,-.365+i*.063,-.242),Vector3(.003,.006,.026 if i%2==0 else .016),&"ivory")
		skin.round_box(Vector3(0,.308,-.19),Vector3(.086,.160,.014),&"slate",.004)
		for i in 8:
			skin.block(Vector3(0,.253+i*.016,-.178),Vector3(.068,.007,.012),&"machined")
		skin.fit(body,"Mast",entry.recipe)
	var mark := "FL-3  "+("L" if side<0 else "R")+"    /    150 kg"
	Stamp._legend(body,mark,plate+Vector3.RIGHT*side*.001,.17,&"graphite",face*Basis(Vector3.BACK,-PI*.5))
	Stamp._legend(body,mark,Vector3(0,.021,.077),.126,&"graphite",TOP)
	var slide := Node3D.new()
	slide.name = "SideShift"
	slide.position = Vector3(0,blade.position.y+.133,-.274)
	body.add_child(slide)
	if not MachineSkin.cached(slide,"Guide","fl3_slide"):
		var shoe := Formed.new()
		shoe.round_box(Vector3.ZERO,Vector3(.194,.139,.034),&"slate",.008)
		for y in [-.039,.039]:
			shoe.rod(Vector3(-.105,y,-.014),Vector3(.105,y,-.014),.012,&"machined",.003)
			for x in [-.097,.097]:
				shoe.round_box(Vector3(x,y,0),Vector3(.02,.045,.048),&"yellow",.004)
		shoe.fit(slide,"Guide","fl3_slide")
	if MachineSkin.cached(blade,"Blade","fl3_blade"): return
	var tool := Formed.new()
	tool.round_box(Vector3(0,0,-.56),Vector3(.098,.038,1.12),&"graphite",.004)
	tool.round_box(Vector3(0,.006,-1.17),Vector3(.098,.026,.10),&"machined",.003)
	for z in [-1.095,-1.060,-.103]:
		tool.round_box(Vector3(0,0,z),Vector3(.099,.0384,.019),&"yellow",.004)
	for x in [-.049,.049]:
		tool.block(Vector3(x,0,-.602),Vector3(.001,.007,.865),&"slate")
		tool.block(Vector3(x,0,-.750),Vector3(.0014,.028,.018),&"yellow")
	tool.round_box(Vector3(0,.142,0),Vector3(.106,.322,.062),&"cast",.007)
	tool.round_box(Vector3(0,.19,.029),Vector3(.125,.164,.047),&"yellow",.008)
	tool.round_box(Vector3(0,.180,-.031),Vector3(.082,.214,.01),&"graphite",.005)
	for y in [.089,.272]:
		for x in [-.028,.028]:
			var pin := Vector3(x,y,-.036)
			tool.rod(pin,pin+Vector3.FORWARD*.003,.008,&"machined",.001,6)
	for i in 4:
		tool.block(Vector3(0,.129+i*.031,-.037),Vector3(.063,.014,.002),&"yellow",Basis(Vector3.BACK,.32))
	tool.rod(Vector3(-.058,.048,0),Vector3(.058,.048,0),.026,&"machined",.004)
	tool.fit(blade,"Blade","fl3_blade")
