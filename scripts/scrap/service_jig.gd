extends RefCounted
## Stand-alone stock beside the normal MA-2 bench. The user brings a tool.
func order(source: ScrapSupply) -> Dictionary:
	var plan := OemPlatform.preview(0)
	var stock := {}
	for entry in source.catalog:
		stock[entry.recipe] = entry
	# Resting left station in the jig datum, with the wrist 22° outward.
	var normal := Vector3.LEFT.rotated(Vector3.UP,deg_to_rad(-22.))
	var frame := Basis.looking_at(normal)
	var heel := Vector3(-.929,0,-.286)
	for side in [-1.,1.]:
		var point: Vector3 = heel + normal*.208 + frame.x*.135*side + Vector3.UP*.045
		plan.append({"entry":stock.square_tube_400mm,"pose":Transform3D(frame*Basis(Vector3.UP,PI/2),point)})
	# A low toe stop locates the tool heel within the jaw opening.
	plan.append({"entry":stock.flat_bar_320mm,"pose":Transform3D(frame,heel+normal*.426+Vector3.UP*.0375)})
	for i in 2:
		var point := heel + normal*(.727+.018*i) + Vector3.UP*.215
		plan.append({"entry":stock.flat_plate_280mm,"pose":Transform3D(frame*Basis(Vector3.RIGHT,PI/2),point)})
	return OemPlatform.assemble_plan(source,plan,AABB(Vector3(-1.76,0,-.925),Vector3(2.96,.50,1.35)))
