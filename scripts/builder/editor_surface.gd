extends Control
## The editor has an isolated preview world. The overlay and hit tests
## use the same surveyed transforms as the committed geometry.
const Plan = preload("res://scripts/builder/plan.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Shell = preload("res://scripts/builder/shell.gd")
const SKY := Color("24363c")
const LIGHT := Color("f3f5e8")
const CYAN := Color("70f1e7")
const GOLD := Color("ffce76")
const BAD := Color("ff8064")
const INK := Color("101c20e8")
const UP := Vector3.UP
const CORNERS := [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]
const AXES := {"X":Vector3.RIGHT,"Y":Vector3.UP,"Z":Vector3.BACK}

var host
var viewport := SubViewport.new()
var camera := Camera3D.new()
var overlay := Control.new()
var model: Node3D
var hide_roof := true
var isolate := false
var view := "Plan"
var focus := Vector3.ZERO
var yaw := 0.0
var tilt := -PI/2
var span := 17.0
var flying := false
var panning := false
var down := false
var dragging := false
var hover := false
var cursor := Vector2.ZERO
var point := Vector3.ZERO
var drag_start := Vector3.ZERO
var down_at := Vector2.ZERO
var shift := false
var delta_world := Vector3.ZERO
var measure := []
var targets := []
var nearby := []
var cycle_index := 0
var hint := ""
var connection_error := ""
var _bounds := {}
var _id_floor := {}
var _roofs := []

func setup(editor) -> void:
	host = editor
	focus_mode = FOCUS_CLICK
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	viewport.own_world_3d = true
	viewport.disable_3d = false
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_2X
	holder.add_child(viewport)
	viewport.gui_disable_input = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e2ece7")
	env.ambient_light_energy = .82
	camera.environment = env
	camera.near = .03
	camera.far = 22000.0
	camera.fov = 54
	viewport.add_child(camera)
	camera.current = true
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-61,-31,-15)
	key.light_energy = 1.15
	key.light_color = Color("ffe7c1")
	viewport.add_child(key)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(overlay)
	overlay.draw.connect(_guides)
	resized.connect(_layout)
	mouse_exited.connect(func(): hover = false; queue_redraw())

func resume() -> void:
	camera.current = true
	_layout()

func rebuild(data: Dictionary) -> void:
	if model:
		viewport.remove_child(model)
		model.free()
	model = Node3D.new()
	model.name = "DepartmentPreview"
	model.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(model)
	Shell.build(model,data,true)
	Kit.preview(model,data)
	_roofs.clear()
	_id_floor.clear()
	_bounds.clear()
	for room in data.rooms:
		_id_floor[room.id] = room.floor
		_bounds[room.id] = envelope(data,room)
	for key in ["items","links"]:
		for rec in data[key]:
			_id_floor[rec.id] = _id_floor[host.owner_room(rec)]
			_bounds[rec.id] = envelope(data,rec)
	for body in model.find_children("*","Node3D",true,false):
		if body.is_in_group("builder_roof"): _roofs.append(body)
	targets = Plan.snaps(data)
	update_visibility()

func update_visibility() -> void:
	if not model: return
	for body in model.get_children():
		if body is Node3D and body.has_meta("design_id"):
			body.visible = not isolate or _id_floor.get(body.get_meta("design_id")) == host.active_floor
	for roof in _roofs: roof.visible = not hide_roof
	nearby.clear()
	_layout()

func clear_motion() -> void:
	flying = false
	panning = false
	down = false
	dragging = false
	hint = ""
	connection_error = ""
	delta_world = Vector3.ZERO
	nearby.clear()
	cycle_index = 0
	queue_redraw()

func reset_measure() -> void:
	measure.clear()
	queue_redraw()

func pose() -> Dictionary:
	return {"view":view,"yaw":yaw,"tilt":tilt,"focus":focus,"span":span}

func set_pose(state: Dictionary) -> void:
	view = state.view
	yaw = state.yaw
	tilt = state.tilt
	focus = state.focus
	span = state.span
	_layout()

func set_view(value: String) -> void:
	view = value
	match view:
		"Plan":
			tilt = -PI/2
			yaw = 0
		"Front":
			tilt = 0
			yaw = 0
		"Side":
			tilt = 0
			yaw = PI/2
		"Orbit":
			yaw = -.52
			tilt = -.76
	_layout()
	if host != null and not host.doc.is_empty(): host.panels.tool_changed()

func _layout() -> void:
	if not camera.is_inside_tree(): return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if view=="Orbit" else Camera3D.PROJECTION_ORTHOGONAL
	camera.size = span
	var basis := Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,tilt)
	var distance := span / (2*tan(deg_to_rad(camera.fov)*.5)) if view=="Orbit" else 1200.0
	camera.transform = Transform3D(basis,focus+basis.z*distance)
	queue_redraw()

func envelope(data: Dictionary, rec: Dictionary) -> Dictionary:
	var t: Transform3D
	var dimensions := Vector3(absf(rec.w),absf(rec.h),absf(rec.get("d",.25)))
	if rec.has("floor"):
		t = Plan.frame(data,rec.id)
	elif rec.has("a"):
		t = Plan.portal(data,rec)
		dimensions.z = Plan.get_record(data,rec.a).t + .15
	else:
		t = Plan.pose(data,rec)
		if rec.kind == "pack" and rec.get("mounted","") != "":
			t = Kit.article_pose(data,rec)
	var half := dimensions*.5
	var anchor := t.origin
	if rec.get("kind")=="stock" and rec.get("floating",false):
		# The authored datum is the bottom of the rotated envelope. The
		# visual box extends equally either side of the actual mass origin.
		t = Kit.article_pose(data,rec).translated_local(Vector3.DOWN*half.y)
	return {"frame":t,"anchor":anchor,"size":dimensions,"box":AABB(Vector3(-half.x,0,-half.z),dimensions)}

func frame(all := false) -> void:
	var data: Dictionary = host.current()
	var fit := AABB()
	var first := true
	var chosen: Array = data.rooms if all or host.selection.is_empty() else []
	if not all and not host.selection.is_empty():
		for id in host.selection: chosen.append(Plan.get_record(data,id))
	for rec in chosen:
		if rec.is_empty() or not rec.has("w"): continue
		if isolate and Plan.get_record(data,host.owner_room(rec)).floor != host.active_floor: continue
		var env := envelope(data,rec)
		var bounds: AABB = env.frame * env.box
		fit = bounds if first else fit.merge(bounds)
		first = false
	focus = fit.get_center() if not first else Vector3(0,host.floor_y(),0)
	var aspect := size.x/maxf(1,size.y) if size.x>4 and size.y>4 else 1.38
	var extent := maxf(fit.size.z,fit.size.x/aspect)
	if view == "Orbit": extent = fit.size.length()*1.2
	if view == "Front": extent = maxf(fit.size.y,fit.size.x/aspect)
	if view == "Side": extent = maxf(fit.size.y,fit.size.z/aspect)
	span = clampf(extent*1.30+1.0,2,2000) if not first else 17.0
	_layout()

func _process(delta: float) -> void:
	if not flying or view != "Orbit": return
	var x := float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	var y := float(Input.is_key_pressed(KEY_E))-float(Input.is_key_pressed(KEY_Q))
	var z := float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	var movement := Vector3(x,y,z)
	if not movement.is_zero_approx():
		focus += camera.basis*movement.normalized()*delta*(11.0 if Input.is_key_pressed(KEY_SHIFT) else 3.8)
		_layout()

func _units() -> float:
	return span / maxf(1,size.y)

func _gui_input(e: InputEvent) -> void:
	if host == null or host.doc.is_empty(): return
	if e is InputEventMouseButton:
		hover = true
		cursor = e.position
		shift = e.shift_pressed
		if e.pressed: grab_focus()
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed:
					var old := span
					span = clampf(span*(.83 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.205),.35,2000)
					if view != "Orbit":
						var offset := (cursor-size*.5)/maxf(size.y,1)
						focus += camera.basis * Vector3(offset.x,-offset.y,0)*(old-span)
					_layout()
			MOUSE_BUTTON_MIDDLE: panning = e.pressed
			MOUSE_BUTTON_RIGHT:
				if e.pressed and (host.tool != "Select" or down):
					host.cancel()
					return
				flying = e.pressed
				if flying and view!="Orbit": set_view("Orbit")
			MOUSE_BUTTON_LEFT:
				if not flying and not panning:
					if e.pressed: _press(e)
					else: _release()
		queue_redraw()
		accept_event()
	if e is InputEventMouseMotion:
		cursor = e.position
		hover = true
		shift = e.shift_pressed
		if panning:
			focus += camera.basis * Vector3(-e.relative.x,e.relative.y,0) * _units()
			_layout()
		elif flying:
			yaw -= e.relative.x*.006
			tilt = clampf(tilt-e.relative.y*.006,-1.56,1.56)
			_layout()
		else:
			if down and cursor.distance_to(down_at)>3: dragging = true
			cycle_index = 0
			_update_cursor()
		queue_redraw()
		accept_event()

func _press(e: InputEventMouseButton) -> void:
	_update_cursor()
	down_at = cursor
	drag_start = point
	match host.tool:
		"Draw": down = true
		"Measure":
			if measure.size() == 2: measure.clear()
			measure.append(point)
			if measure.size() == 2:
				var v: Vector3 = measure[1]-measure[0]
				host.notice("%.2f mm   ·   ΔX %+.2f   ΔY %+.2f   ΔZ %+.2f mm" % [v.length()*1000,v.x*1000,v.y*1000,v.z*1000],false)
		"Place":
			if connection_error != "":
				host.notice(connection_error+". Rotate with R, cycle with Tab or hold Shift for free placement.")
				return
			host.place(point,_room_at(point))
		"Test":
			if _room_at(point)=="":
				host.notice("Choose a point inside the active floor.")
			else:
				host.test_point = point
				host.play(false,"@point")
		"Select":
			var id := _pick()
			if id not in host.selection or e.ctrl_pressed or e.alt_pressed:
				host.select_record(id,e.ctrl_pressed,e.alt_pressed)
			if e.double_click and id!="":
				host.select_record(id,false,true)
				host.surface.frame()
				return
			if id!="" and id in host.selection and not e.ctrl_pressed:
				down = true
				drag_start = _on_plane()
				delta_world = Vector3.ZERO

func _release() -> void:
	if not down: return
	_update_cursor()
	down = false
	var moved := dragging
	dragging = false
	if not moved: return
	if host.tool=="Draw":
		var size_m := (point-drag_start).abs()
		if size_m.x < .25 or size_m.z < .25:
			host.notice("Drag a room rectangle at least 250 mm along X and Z.")
		else:
			host.new_room((drag_start+point)*.5,size_m.x,size_m.z)
	elif host.tool=="Select" and not delta_world.is_zero_approx():
		host.preview(host.translated(delta_world),host.selection,"Move selection")
	delta_world = Vector3.ZERO

func _on_plane() -> Vector3:
	var plane := Plane(UP,host.floor_y()+host.datum)
	if view == "Front": plane = Plane(Vector3.BACK,focus.z)
	if view == "Side": plane = Plane(Vector3.RIGHT,focus.x)
	var ray := camera.project_ray_origin(cursor)
	var dir := camera.project_ray_normal(cursor)
	var hit = plane.intersects_ray(ray,dir)
	if hit == null:
		return Vector3(focus.x,host.floor_y()+host.datum,focus.z)
	return hit

func _room_at(p: Vector3) -> String:
	var data: Dictionary = host.current()
	for room in data.rooms:
		if room.floor != host.active_floor: continue
		var v := Plan.frame(data,room.id).affine_inverse()*p
		var edge := Plan.outline(data,room) if room.get("shape")=="cylinder" else PackedVector2Array()
		if Plan.inside_room(room,v,edge): return room.id
	return ""

# A bounding box alone would select the four empty corners. Intersect
# the projected ray with the same footprint between the floor and roof.
func _arc_hit(data:Dictionary, room:Dictionary, eye:Vector3, dir:Vector3) -> float:
	var edge := Plan.outline(data,room)
	var ray := Vector2(dir.x,dir.z)
	var best := INF
	if absf(dir.y)>.00001:
		for y in [0.,room.h]:
			var d:float = (y-eye.y)/dir.y
			if d>=0. and Geometry2D.is_point_in_polygon(Vector2(eye.x,eye.z)+d*ray,edge):
				best = minf(best,d)
	for i in edge.size():
		var span := edge[i]-edge[i-1]
		var den := ray.cross(span)
		if absf(den)<.00001: continue
		var gap := edge[i-1]-Vector2(eye.x,eye.z)
		var u := gap.cross(ray)/den
		var d := gap.cross(span)/den
		var y := eye.y+dir.y*d
		if u>=0. and u<=1. and d>=0. and y>=0. and y<=room.h: best = minf(best,d)
	return best

func _pick() -> String:
	var ray := camera.project_ray_origin(cursor)
	var dir := camera.project_ray_normal(cursor)
	var data: Dictionary = host.current()
	var id := ""
	var nearest := INF
	var fallback := ""
	var far_room := INF
	for key in ["links","items","rooms"]:
		for r in data[key]:
			if Plan.get_record(data,host.owner_room(r)).floor != host.active_floor: continue
			var env := envelope(data,r)
			var local: Transform3D = env.frame.affine_inverse()
			var hit = env.box.grow(minf(_units()*3,.045)).intersects_ray(local*ray,local.basis*dir)
			if hit == null: continue
			var depth: float = hit.distance_to(local * ray)
			if key=="rooms":
				if r.get("shape")=="cylinder":
					depth = _arc_hit(data,r,local*ray,local.basis*dir)
				if depth < far_room:
					far_room = depth
					fallback = r.id
			elif depth < nearest:
				nearest = depth
				id = r.id
	return id if id!="" else fallback

func cycle() -> void:
	if nearby.is_empty(): return
	cycle_index = (cycle_index+1) % nearby.size()
	_update_cursor()
	queue_redraw()

func refresh_cursor() -> void:
	if hover and camera.is_inside_tree(): _update_cursor()
	queue_redraw()

func _update_cursor() -> void:
	var raw := _on_plane()
	point = raw
	delta_world = Vector3.ZERO
	var move: bool = down and host.tool=="Select" and not host.selection.is_empty()
	if move:
		var rec: Dictionary = host.selected()
		if rec.is_empty(): return
		var origin: Vector3 = envelope(host.current(),rec).anchor
		raw = origin + raw-drag_start
		if host.axis == "Y": raw = origin+UP*(down_at.y-cursor.y)*_units()
		point = raw
	var enabled: bool = host.snapping and not shift
	var use_geometry: bool = enabled and (host.tool!="Select" or move)
	# A plan projection collapses every elevation onto one pixel. A vertical
	# drag must remain independent of the snap points sharing that column.
	var suspended:bool = move and (host.selected().get("floating",false) or host.selected().get("kind")=="conduit")
	if suspended and view=="Plan" and host.axis=="Y": use_geometry=false
	if enabled:
		var step: float = host.grid
		point.x = snappedf(point.x,step)
		point.z = snappedf(point.z,step)
		if view in ["Front","Side"] or (move and host.axis=="Y"):
			var level:float = host.floor_y() if suspended else 0.
			point.y = level+snappedf(point.y-level,step)
	nearby.clear()
	hint = ""
	connection_error = ""
	if use_geometry:
		var probe := camera.unproject_position(raw)
		for target in targets:
			if move and target.owner in host.selection: continue
			if _id_floor.get(target.owner)!=host.active_floor: continue
			if camera.is_position_behind(target.point): continue
			var px := camera.unproject_position(target.point).distance_to(probe)
			if px > 13: continue
			if host.tool=="Draw" and absf(target.point.y-raw.y)>.001: continue
			var priority := 0
			if host.tool=="Place" and _mates(host.placement,target.get("kind","")) and target.label!="Opening centre":
				priority = -14
			nearby.append({"target":target,"distance":px+.1*absf(target.point.y-raw.y)+priority,
				"key":"%s/%s/%s" % [target.owner,target.label,target.point]})
		nearby.sort_custom(func(a,b): return a.key<b.key if a.distance==b.distance else a.distance<b.distance)
		if not nearby.is_empty():
			cycle_index = cycle_index % nearby.size()
			var hit: Dictionary = nearby[cycle_index].target
			point = hit.point
			hint = "%s   %d/%d  ·  %.1f mm" % [hit.label,cycle_index+1,nearby.size(),raw.distance_to(point)*1000]
			if host.tool=="Place" and _mates(host.placement,hit.get("kind","")):
				connection_error = _join(hit)
				if connection_error!="": hint = hit.label+"  ·  "+connection_error
	if move:
		var start: Vector3 = envelope(host.current(),host.selected()).anchor
		delta_world = point-start
		if view=="Plan" and (nearby.is_empty() or suspended) and host.axis!="Y": delta_world.y = 0
		if AXES.has(host.axis): delta_world *= AXES[host.axis]
		if host.selected().has("floor"): delta_world.y = 0.0
		point = start+delta_world
	elif down and host.tool=="Draw" and AXES.has(host.axis):
		hint += "   ·   Drawing both axes"
	if host.tool=="Measure" and measure.size()==1 and AXES.has(host.axis):
		point = measure[0]+(point-measure[0])*AXES[host.axis]
	host.panels.coords.text = ("Δ  " if move else "") + "X %.3f   Y %.3f   Z %.3f m" % [
		delta_world.x if move else point.x, delta_world.y if move else point.y, delta_world.z if move else point.z]

func _mates(part: String, target: String) -> bool:
	return (part in ["duct","bend"] and target in ["duct","vent"]) or \
		(part=="stair" and target=="landing") or (part=="landing" and target=="stair")

## Mate a fitting's attachment point rather than its centre. The editor and
## generated architecture share the same occupancy and clearance checks.
func _join(hit: Dictionary) -> String:
	if hit.label=="Opening centre": return "Choose a vent mouth"
	var room: String = hit.get("room",_room_at(hit.point))
	if room=="": return "Choose an interior connection"
	var basis := Plan.frame(host.doc,room).basis * Basis(UP,host._insert_yaw)
	var dimensions: Vector3 = host.catalog[host.placement].size
	var directions := [Vector3.FORWARD,Vector3.BACK]
	var kind: String = host.placement
	if kind=="bend":
		kind = "duct"
		directions = [Vector3.FORWARD,Vector3.RIGHT]
	if kind=="landing": directions.append_array([Vector3.LEFT,Vector3.RIGHT])
	var side: Vector3 = directions[0]
	for dir: Vector3 in directions:
		if (basis*dir).dot(hit.normal) < (basis*side).dot(hit.normal): side = dir
	var clear := Vector2(dimensions.x,dimensions.y)
	var rise := dimensions.y*.5
	var mates := ["vent","duct"]
	if kind=="landing":
		mates = ["stair"]
		rise = dimensions.y
		clear = Vector2(dimensions.z if side.x else dimensions.x,2)
	elif kind=="stair":
		mates = ["landing"]
		rise = dimensions.y if side.z>0 else 0.0
		clear = Vector2(dimensions.x,2)
	var port := {"owner":"@new","kind":kind,"point":hit.point,"occupied":false,
		"normal":basis*side,"mates":mates,"clear":clear}
	var issue := Plan.match_issue(hit,port)
	if issue!="": return issue
	point = hit.point - basis*(side*dimensions*.5) - UP*rise
	if _room_at(point)!=room: return "Fitting centre is outside the room"
	return ""

func _draw() -> void:
	if is_instance_valid(overlay): overlay.queue_redraw()

func _line(a: Vector3,b: Vector3,color: Color,thickness := 1.0) -> void:
	if camera.is_position_behind(a) or camera.is_position_behind(b): return
	overlay.draw_line(camera.unproject_position(a),camera.unproject_position(b),color,thickness,true)

func _tag(at: Vector2, text: String, fg: Color, font_size := 13) -> void:
	var font := ThemeDB.fallback_font
	var rect := Rect2(Vector2.ZERO,font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)+Vector2(12,5))
	rect.position = (at-rect.size*.5).round()
	if not rect.intersects(Rect2(Vector2.ZERO,size)): return
	overlay.draw_rect(rect,INK)
	overlay.draw_string(font,rect.position+Vector2(6,2+font.get_ascent(font_size)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,fg)

func _grid() -> void:
	if view != "Plan": return
	var n: float = host.grid
	while n/_units() < 14: n *= 5.
	var x0 := floorf((focus.x-size.x*_units()*.5)/n)*n
	var z0 := floorf((focus.z-size.y*_units()*.5)/n)*n
	var finish_x := x0+size.x*_units()+2*n
	var finish_z := z0+size.y*_units()+2*n
	var y: float = host.floor_y()
	for axis in 2:
		var k := x0 if axis==0 else z0
		while k < (finish_x if axis==0 else finish_z):
			var c := Color("96bac020") if roundi(k/n)%5 else Color("96bac03e")
			if is_zero_approx(k): c = Color("78cad177") if axis==0 else Color("efa87877")
			if axis==0: _line(Vector3(k,y,z0),Vector3(k,y,finish_z),c)
			else: _line(Vector3(x0,y,k),Vector3(finish_x,y,k),c)
			k += n
	var distance := n*maxf(1,floorf(95*_units()/n))
	var start := Vector2(20,size.y-18)
	var finish := start+Vector2.RIGHT*distance/_units()
	overlay.draw_line(start,finish,LIGHT,2)
	for p in [start,finish]: overlay.draw_line(p-Vector2(0,4),p+Vector2(0,4),LIGHT,2)
	_tag((start+finish)*.5-Vector2(0,17),"%s m" % String.num(distance,4),LIGHT,12)

func _wire(t: Transform3D, whd: Vector3, color: Color, thick := 1.8, dimensions := false) -> void:
	var v := UP*whd.y
	for i in 4:
		var a: Vector3 = CORNERS[i-1]*whd*.5
		var b: Vector3 = CORNERS[i]*whd*.5
		_line(t*a,t*b,color,thick)
		if view!="Plan":
			_line(t*(a+v),t*(b+v),color,thick)
			_line(t*a,t*(a+v),color,thick)
		if dimensions and view=="Plan" and i in [0,1] and not camera.is_position_behind(t*a):
			var k := camera.unproject_position(t*((a+b)*.5))
			_tag(k,"%s m" % String.num(whd.x if i==1 else whd.z,4),color)
	if dimensions and view!="Plan" and not camera.is_position_behind(t.origin):
		_tag(camera.unproject_position(t.origin),"%s × %s × %s m" % [String.num(whd.x,3),String.num(whd.y,3),String.num(whd.z,3)],color)

func _measure(a: Vector3,b: Vector3) -> void:
	_line(a,b,GOLD,2)
	for p in [a,b]: overlay.draw_circle(camera.unproject_position(p),4,GOLD)
	_tag(camera.unproject_position((a+b)*.5)-Vector2(0,15),"%.2f mm" % (a.distance_to(b)*1000),GOLD)

func _guides() -> void:
	if host == null or host.doc.is_empty() or not camera.is_inside_tree(): return
	_grid()
	var data: Dictionary = host.current()
	var faults := {}
	for issue in host.issues: faults[issue.id] = BAD if issue.blocking else GOLD
	for key in ["rooms","items","links"]:
		for rec in data[key]:
			var selected: bool = rec.id in host.selection
			var visible_level: bool = Plan.get_record(data,host.owner_room(rec)).floor == host.active_floor
			if not visible_level and (isolate or not selected): continue
			if not selected and key=="items" and not faults.has(rec.id): continue
			var e: Dictionary = _bounds[rec.id] if host.draft_error=="" and _bounds.has(rec.id) else envelope(data,rec)
			var t: Transform3D = e.frame
			var c: Color = faults.get(rec.id,CYAN if selected else Color("d1e3df7f"))
			if selected and host.draft_error!="": c = BAD
			if rec.get("shape")=="cylinder" and host.draft_error=="":
				var contour := Plan.outline(data,rec)
				var height:Vector3 = UP*rec.h
				for i in contour.size():
					var a:Vector3 = t*Vector3(contour[i-1].x,0,contour[i-1].y)
					var b:Vector3 = t*Vector3(contour[i].x,0,contour[i].y)
					if selected or view=="Plan": _line(a,b,c,2.2 if selected else 1.)
					if selected and view!="Plan":
						_line(a+height,b+height,c,1.8)
						if i%9==0: _line(a,a+height,c,1.)
					if selected and dragging: _line(a+delta_world,b+delta_world,GOLD,2.)
				if selected: _tag(camera.unproject_position(t.origin),"Ø %.3f m   /   H %.3f m" % [rec.w,rec.h],c)
			elif selected or faults.has(rec.id):
				if selected and rec.get("floating",false) and not camera.is_position_behind(t.origin):
					var lift:float = rec.y+(delta_world.y if dragging else 0.)
					_tag(camera.unproject_position(t.origin)+Vector2(0,-26),"Base %+.3f m" % lift,c)
				_wire(t,e.size,c,2.2,selected and host.selection.size()==1)
				if selected and dragging and host.tool=="Select":
					_wire(t.translated(delta_world),e.size,GOLD,2)
			elif view=="Plan": _wire(t,e.size,c,1)
			if key=="rooms" and view=="Plan" and not camera.is_position_behind(t.origin):
				var pos := camera.unproject_position(t.origin)
				var width: float = minf(rec.w,rec.d)/_units()
				if width>90:
					_tag(pos+Vector2(0,minf(width*.28,54)),rec.name.left(26),c if selected else LIGHT)
			if key=="links" and selected and rec.kind=="door":
				_wire(t,Vector3(rec.w+2*rec.travel,rec.h,.09),Color("ffc06199"),1.3)
	if not measure.is_empty():
		_measure(measure[0],measure[1] if measure.size()>1 else point)
	if hover and host.tool == "Place":
		var room := _room_at(point)
		if room!="":
			var ghost: Dictionary = host.fill_item(point,room,"ghost")
			_wire(Plan.pose(data,ghost),Vector3(ghost.w,ghost.h,ghost.d),CYAN if connection_error=="" else BAD,2.0,true)
		else: _tag(cursor-Vector2(0,22),"Outside the active room",BAD)
	if down and host.tool == "Draw":
		var whd := (point-drag_start).abs()
		_wire(Transform3D(Basis.IDENTITY,(point+drag_start)*.5),whd,CYAN,2,true)
	if hover and not hint.is_empty() and not flying and not panning:
		var hit := camera.unproject_position(nearby[cycle_index].target.point if not nearby.is_empty() else point)
		var color := GOLD if connection_error=="" else BAD
		overlay.draw_arc(hit,7,0,TAU,22,color,1.8,true)
		_tag(Vector2(clampf(cursor.x,160,size.x-160),maxf(45,cursor.y-25)),hint,color,12)
	if data.rooms.is_empty() and not down:
		_tag(size*.5,"DRAW   /   D     or     + ROOM",CYAN,16)
		_tag(size*.5+Vector2(0,30),"Use Example to inspect a finished department",LIGHT)
	_tag(Vector2(45,19),view.to_upper(),CYAN,12)
	var base := Vector2(size.x-43,41)
	for v: Vector3 in [Vector3.RIGHT,UP,Vector3.BACK]:
		var projected := Vector2(v.dot(camera.basis.x),-v.dot(camera.basis.y))
		if projected.length_squared() < .1: continue
		var color := GOLD if v.x else (Color("93dbac") if v.y else CYAN)
		overlay.draw_line(base,base+projected*23,color,2,true)
		overlay.draw_string(ThemeDB.fallback_font,base+projected*32+Vector2(-4,4),"X" if v.x else ("Y" if v.y else "Z"),HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
