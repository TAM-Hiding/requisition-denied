extends RefCounted
## The rotating collet, spring-loaded ring and fixed sleeve guide are
## independent subassemblies. +Z is rearward in muzzle coordinates.
const Formed := preload("res://scripts/visual/formed.gd")

func sleeve(tool: FasteningTool) -> MeshInstance3D:
	var ring := Formed.new()
	ring.tube(Vector3.ZERO,Vector3.BACK*.034,.020,&"machined",24,.015)
	ring.tube(Vector3.BACK*.004,Vector3.BACK*.010,.021,&"yellow",24,.020)
	var contact := ring.fit(tool,"ContactSleeve","uni75_contact")
	contact.position = FasteningTool.MUZZLE
	return contact

func driver(tool: FasteningTool) -> MeshInstance3D:
	var bit := Formed.new()
	bit.tube(Vector3.ZERO,Vector3.BACK*.054,.012,&"graphite",6,.005)
	bit.block(Vector3(0,.011,.013),Vector3(.008,.002,.026),&"yellow")
	bit.block(Vector3(0,.008,0),Vector3(.005,.005,.001),&"machined")
	var rotor := bit.fit(tool,"HexDriver","uni75_driver")
	rotor.position = FasteningTool.MUZZLE + Vector3.BACK*.003
	return rotor

func shell(tool: FasteningTool) -> void:
	var skin := Formed.new()
	var bore := FasteningTool.MUZZLE
	skin.tube(bore+Vector3.BACK*.026,bore+Vector3.BACK*.111,.024,&"graphite",24,.022)
	for z in [.029,.033,.037,.082]:
		skin.tube(bore+Vector3.BACK*z,bore+Vector3.BACK*(z+.002),.026,&"machined",24,.024)
	skin.round_box(Vector3(0,.013,-.032),Vector3(.089,.066,.046),&"machined",.009)
	skin.round_box(Vector3(0,-.054,.004),Vector3(.086,.069,.089),&"graphite",.010)
	skin.round_box(Vector3(0,-.084,.004),Vector3(.093,.014,.095),&"machined",.005)
	# Retain finger clearance at the trigger between charger and overmould.
	skin.round_box(Vector3(0,-.048,.062),Vector3(.019,.006,.040),&"machined",.002)
	skin.round_box(Vector3(0,-.105,.10),Vector3(.046,.008,.050),&"rubber",.003)
	for side in [-1.,1.]:
		for i in 5:
			skin.round_box(Vector3(.043*side,-.055,-.024+i*.014),Vector3(.004,.031,.005),&"machined",.001)
			skin.round_box(Vector3(.019*side,-.057-i*.009,.10),Vector3(.003,.005,.040),&"rubber",.001)
		skin.block(Vector3(.059*side,.018,.109),Vector3(.002,.067,.003),&"graphite")
		for y in [.002,.043]:
			skin.tube(Vector3(.058*side,y,.12),Vector3(.061*side,y,.12),.004,&"machined",8,.0015)
	skin.round_box(Vector3(0,.022,.154),Vector3(.078,.046,.010),&"rubber",.004)
	skin.round_box(Vector3(0,.022,.159),Vector3(.059,.029,.002),&"graphite",.0008)
	for i in 5:
		skin.block(Vector3(-.020+i*.010,.022,.160),Vector3(.007,.011,.001),&"yellow")
	skin.fit(tool,"ChassisDetail","uni75_shell")
