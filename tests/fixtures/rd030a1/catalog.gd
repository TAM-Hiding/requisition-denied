extends "res://tests/fixtures/rd029/seam.gd"
## Probe actual dispensed collision owners. The oracle uses manufacturing
## dimensions and ordered extrusion vertices, never the seam candidate list.
const TURN := Basis(Vector3.UP,.41) * Basis(Vector3.RIGHT,-.29) * Basis(Vector3.BACK,.63)
const GRAZING := Vector3(0,.0001,-.4)
var rows := {}
var cases := 0

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var catalog := ScrapCatalog.entries()
	check(catalog.size() == 31,"Update the documented recipe matrix after a catalog change")
	for entry in catalog:
		var recipe: String = entry.recipe
		check(not rows.has(recipe),"Duplicate recipe "+recipe)
		var part := article(recipe, Vector3.ZERO)
		var base := article("flat_plate_500mm",Vector3.DOWN)
		await physics_frame
		var forms := {}
		for child in part.get_children():
			if child is CollisionShape3D:
				var family: String = child.shape.get_class()
				forms[family] = forms.get(family,0)+1
		var size: Vector3 = entry.size
		rows[recipe] = []
		if forms.has("CylinderShape3D") or entry.category == "Round tubing":
			var tangent := Transform3D(Basis.IDENTITY,Vector3.UP*size.y*.5)
			exercise(part,base,tangent,size.x,"generator",GRAZING)
			exercise(part,base,tangent,size.x,"partial",GRAZING,TURN,.25)
			exercise(part,base,tangent,size.x,"gap",GRAZING)
			# Put the rim on the middle of a broad plate. No polygon strip,
			# mesh facet or cap spoke is a longitudinal line of contact.
			var upright := Transform3D(Basis(Vector3.BACK,PI*.5),Vector3(0,size.x*.5,size.y*.5))
			exercise(part,base,upright,size.x,"rim",Vector3(0,.25,-.25))
		else:
			var edge := Transform3D(Basis.IDENTITY,Vector3(0,size.y*.5,size.z*.5))
			var length := size.x
			if forms.has("ConvexPolygonShape3D"):
				var points: PackedVector3Array = entry.shapes[0][0].points
				var count := points.size() >> 1
				for i in count:
					var a := points[i]
					var b := points[(i+1)%count]
					var axis := a.direction_to(b)
					edge = Transform3D(Basis(axis,Vector3.UP,axis.cross(Vector3.UP)),(a+b)*.5).affine_inverse()
					length = a.distance_to(b)
					exercise(part,base,edge,length,"perimeter%d" % i,Vector3(0,.25,-.25),TURN)
			exercise(part,base,edge,length,"lap",Vector3(0,.25,-.25))
			exercise(part,base,edge,length,"butt",Vector3.DOWN*.3)
			exercise(part,base,edge,length,"corner",Vector3(0,.25,-.25))
			exercise(part,base,edge,length,"T",Vector3(0,.25,.25))
			exercise(part,base,edge,length,"lean",Vector3(0,.12,-.3),TURN)
			exercise(part,base,edge,length,"partial",Vector3(0,.25,-.25),TURN,.25)
			exercise(part,base,edge,length,"gap",Vector3(0,.25,-.25))
		print("STOCK ",recipe," ",forms," ",rows[recipe])
		part.queue_free()
		base.queue_free()
		await physics_frame
	world.queue_free()
	await physics_frame
	print("RD-030A.1 stock audit · %d recipes · %d trials · %d checks, %d failures" % [rows.size(),cases,checks,failures])
	quit(int(failures>0))

## In the test frame the target lies on the X axis. Before any lean
## the source extends into +Y and +Z. The deck is 500 mm along X.
func exercise(part: InteractableObject, base: InteractableObject, edge: Transform3D,
		length: float, label: String, view: Vector3, turn := Basis.IDENTITY, slide := 0.0) -> void:
	var recipe: String = part.get_meta(&"stock_recipe")
	var frame := Transform3D(turn,center)
	var deck := Vector3(slide,-.009,0)
	var sample := Vector3.ZERO
	match label:
		"butt": deck = Vector3(0,.009,-.215)
		"corner": deck.z = .215
		"T": edge = Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3.ZERO) * edge
		"lean": edge = Transform3D(Basis(Vector3.RIGHT,-deg_to_rad(32)),Vector3.ZERO) * edge
		"gap": edge.origin.y += .008
		"partial": sample.x = minf(.05,length*.2)
	part.global_transform = frame*edge
	base.global_transform = frame.translated_local(deck)
	world.fastening.sync_body_transform(part)
	world.fastening.sync_body_transform(base)
	var target := frame*sample
	var hit := Seam.find(world,target+turn*view,target)
	var message := recipe+" "+label
	var valid := false
	if label in ["gap","rim"]:
		valid = not hit.ok and not Seam.valid_pair(part,base,target)
	elif hit.ok:
		var low := maxf(-length*.5,slide-.25)
		var high := minf(length*.5,slide+.25)
		var start := frame*(Vector3.RIGHT*low)
		var finish := frame*(Vector3.RIGHT*high)
		valid = part in [hit.a,hit.b] and base in [hit.a,hit.b] and hit.point.distance_to(target)<.0001 \
			and absf(hit.tangent.dot(turn.x))>.9999 and absf(hit.start.distance_to(hit.end)-(high-low))<.0001 \
			and Seam.valid_pair(part,base,target) and Seam.valid_span(hit,start) and Seam.valid_span(hit,finish) \
			and not Seam.valid_span(hit,finish+turn.x*.002)
		if not valid:
			var local := frame.affine_inverse()
			print(message," target ",local*hit.point," span ",local*hit.start," to ",local*hit.end,
				" expected X interval ",Vector2(low,high))
	cases += 1
	rows[recipe].append(label if valid else "FAIL "+label)
	check(valid,message+" "+hit.get("error",""))
