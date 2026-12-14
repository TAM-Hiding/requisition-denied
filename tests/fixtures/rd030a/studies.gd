extends "res://tests/fixtures/rd026a/asset_review.gd"
## Same physical articles and projection in shift lighting and the RD-026A studio.
const GROUPS := {
	"frames":["oem_frame_1","oem_frame_2","oem_frame_3"],
	"optics":["oem_stub","oem_stalk","oem_head_1","oem_head_2","oem_head_3"],
	"sockets":["oem_socket_vc","oem_socket_bp_1","oem_socket_bp_2","oem_socket_bp_3"],
	"arms":["oem_arm_2_left","oem_arm_3_right"],
	"legs":["oem_leg_radial","oem_leg_2_right","oem_leg_3_left"]
}
const DIRECTORY := "res://docs/rd030a/studies/"

func photograph(key: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(960,540,Image.INTERPOLATE_LANCZOS)
	check(img.save_webp(DIRECTORY+key+".webp",true,.93)==OK,key)
	print("Captured ",key)

func render() -> void:
	var camera := Camera3D.new()
	facility.add_child(camera)
	camera.near = .008
	camera.make_current()
	var supply: ScrapSupply = facility.scrap_supply
	var recipes := {}
	for entry in OemCatalog.entries():
		recipes[entry.recipe] = entry
	var requested := OS.get_cmdline_user_args()
	if requested.has("terminal"):
		var actor: OtisController = facility.get_node("Otis")
		actor.global_position = facility.robotics_kiosk.global_position + Vector3(0,-1.20,-1.55)
		for tick in 5: await physics_frame
		actor.camera.look_at(facility.robotics_kiosk.global_position)
		check(facility.robotics_session.enter(),"Enter OEM catalog")
		var panel: ScrapPanel = facility.robotics_session.scrap_panel
		panel.select_stock(panel.stock.item_count-2)
		panel.stock.ensure_current_is_visible()
		for tick in 24: await process_frame
		await photograph("terminal")
		facility.robotics_session.leave()
		camera.make_current()
	for key: String in GROUPS:
		if requested.is_empty() or requested.has(key):
			await lineup(key,recipes,supply,camera)
	for size in [0,4,6,8,1,2]:
		var key := "jig-%d" % size
		if requested.is_empty() or requested.has(key):
			await physics_frame
			var rig := OemPlatform.assemble(supply,size)
			check(rig.ok,key+" "+rig.error)
			if not rig.ok: continue
			for i in 2: await physics_frame
			var center: Vector3 = rig.parts[0].global_position
			camera.environment = null
			camera.far = 100
			camera.fov = 51
			if size == 0:
				camera.look_at_from_position(center+Vector3(.37,1.46,-1.04),center+Vector3.BACK*.06)
			elif size == 1:
				camera.look_at_from_position(center+Vector3(1.04,.61,-.66),center+Vector3.UP*.15)
			elif size == 2:
				camera.look_at_from_position(center+Vector3(2.28,.08,-2.85),center+Vector3.DOWN*.39)
			else:
				camera.look_at_from_position(center+Vector3(.26,1.58,-.59),center+Vector3.DOWN*.095)
			await photograph(key)
			if size == 0:
				var arm: VehicleModule = rig.parts[2]
				var issue: String = facility.robotics.request_pose(arm,1.)
				check(issue.is_empty(),issue)
				if issue.is_empty():
					RenderingServer.render_loop_enabled = false
					for tick in 64: await physics_frame
					RenderingServer.render_loop_enabled = true
					check(arm.oem_pose > .7,"Arm should approach its target")
					await photograph("pose")
			if size == 1:
				OemOptics.cone(rig.parts[-2],true)
				camera.look_at_from_position(center+Vector3(1.64,.86,.32),center+Vector3(.0,.24,-.32))
				await photograph("projection")
				OemOptics.cone(rig.parts[-2],false)
			if size == 6:
				camera.look_at_from_position(center+Vector3(.20,-.19,-.97),center+Vector3(.23,-.14,-.45))
				await photograph("feet")
				var issue: String = facility.optics.start(rig.parts[-1])
				check(issue.is_empty(),issue)
				if issue.is_empty():
					await photograph("onboard")
					facility.optics.finish()
					camera.make_current()

func lineup(key: String, recipes: Dictionary, supply: ScrapSupply, camera: Camera3D) -> void:
	var center := hall.to_global(Vector3(1.4,.005,5.8))
	var width := 0.
	var rows := []
	var height := 0.
	var depth := 0.
	var gap := .075
	for id: String in GROUPS[key]:
		var entry: Dictionary = recipes[id]
		var basis := Basis.IDENTITY
		if key == "legs":
			basis = Basis(Vector3.UP,1.05)*Basis(Vector3.RIGHT,PI)
		if key == "arms":
			basis = Basis(Vector3.UP,PI/2)
		var box: AABB = Transform3D(basis,Vector3.ZERO)*supply.contact_profile(entry).bounds
		width += box.size.x*.5
		rows.append([entry,Transform3D(basis,Vector3(-width,box.size.y*.5,0)-box.get_center())])
		width += box.size.x*.5+gap
		height = maxf(height,box.size.y)
		depth = maxf(depth,box.size.z)
	width -= gap
	assets[key] = []
	for row in rows:
		var pose: Transform3D = row[1]
		pose.origin += center+Vector3.RIGHT*width*.5
		var article := supply.create_article(row[0],supply.next_id,pose)
		article.freeze = true
		assets[key].append(article)
	var target := center+Vector3.UP*height*.5
	var distance := maxf(width*.355,height*.61)/tan(deg_to_rad(17.5))+depth*.45
	var elevation := .37 if key!="arms" and key!="sockets" else .92
	camera.environment = null
	camera.far = 100
	camera.fov = 35
	camera.look_at_from_position(target+Vector3(.24,elevation,-1).normalized()*distance,target)
	await photograph(key+"-hall")
	var stage := Node3D.new()
	facility.add_child(stage)
	stage.global_position = Vector3.UP*100
	var model := isolate(key)
	stage.add_child(model)
	model.transform = Transform3D(Basis.IDENTITY,-target)*assets[key][0].global_transform
	camera.reparent(stage)
	camera.position = camera.global_position-target
	var msaa := root.msaa_3d
	studio(camera,stage)
	await photograph(key+"-studio")
	camera.reparent(facility)
	root.msaa_3d = msaa
	stage.free()
	for part in assets[key]:
		part.queue_free()
	await process_frame
