extends "res://tests/validate_storage_cells.gd"
## Two actual authored units, one transfer-bay floor spawn. The headless
## adapter changes only cursor capture. Input and deployment use production code.
const Runtime=preload("res://scripts/builder/runtime.gd")
const Files=preload("res://scripts/builder/files.gd")
const Checkpoint=preload("res://scripts/builder/checkpoint.gd")
const Retire=preload("res://tests/fixtures/rd030x/retire.gd")
var doc:Dictionary
var remote:ProbeRemote
var a:ObservationProbe
var b:ObservationProbe
var ui
var a_id:String
var b_id:String

func send(key:Key,down:bool,shift:=false,ctrl:=false,echo:=false) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=key
	e.keycode=key
	e.shift_pressed=shift
	e.ctrl_pressed=ctrl
	e.pressed=down
	e.echo=echo
	root.push_input(e,true)

func tap(key:Key,shift:=true,ctrl:=false) -> void:
	send(key,true,shift,ctrl)
	await frames(2)
	send(key,false,shift,ctrl)
	await frames(2)

func begin(saved:Dictionary={}) -> bool:
	facility=Runtime.create(doc,"@point",saved,Vector3(-2.85,0,5.95))
	root.add_child(facility)
	current_scene=facility
	var issue:String=await facility.world_restored
	check(issue=="","Transfer bay start · "+issue)
	if issue!="":return false
	otis=facility.get_node("Otis")
	if DisplayServer.get_name()=="headless":
		otis.locomotion.free()
		otis.locomotion=HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
	ui=facility.get_node("InteractionUI")
	remote=ui.probe_remote
	a=facility.builder_items.probe
	b=facility.builder_items.probe_2
	await frames(36)
	return true

func run() -> void:
	doc=Files.read_plan("res://data/builder/RD-Stage01-First-Awakening-v03.rdplan")
	if not await begin():
		quit(1)
		return
	a_id=WorldEntities.id_for(a)
	b_id=WorldEntities.id_for(b)
	print("Authored ",a_id," / ",b_id," at ",a.position," / ",b.position)
	check(a_id!=b_id and remote.channel(a)==0 and remote.channel(b)==1,"Two authored identities")
	await tap(KEY_F2,false)
	check(remote.show_links and ui.link_strip.visible and ui.link_strip.entries.size()==10,"All ten slots visible")
	await tap(KEY_F2,false)
	check(not ui.link_strip.visible,"Hide radio")
	var editor:=LineEdit.new()
	ui.add_child(editor)
	editor.grab_focus()
	await tap(KEY_1)
	check(not remote.active(),"Text entry isolated")
	editor.queue_free()
	await frames(2)
	await tap(KEY_T,false)
	await tap(KEY_1)
	check(ui.inventory.active and not remote.active(),"Inventory isolated")
	await tap(KEY_T,false)
	await tap(KEY_1,false)
	check(not remote.active(),"Bare equipment key unaffected")
	otis.camera.look_at(a.global_position)
	await tap(KEY_0,true,true)
	check(remote.channel(a)==9 and remote.snapshot_links()[0]=="","Aim and bind digit zero · "+remote.link_message)
	await tap(KEY_0)
	check(remote.probe==a and remote.camera.is_current() and not otis.controls_enabled,"Pilot first OP/01 · "+remote.link_message)
	if remote.probe!=a:
		quit(1)
		return
	send(KEY_0,true,true,false,true)
	await frames(3)
	check(remote.probe==a,"Ignore repeat")
	send(KEY_SHIFT,true,true)
	send(KEY_W,true,true)
	await frames(3)
	check(a.boosted and not a.command.is_zero_approx(),"Pilot boost")
	await tap(KEY_5)
	check(remote.probe==a,"Unavailable leaves current link intact")
	await tap(KEY_2)
	check(remote.probe==b and a.command.is_zero_approx() and not b.boosted and b.command.is_zero_approx(),"Live handover clears movement")
	send(KEY_W,false,true)
	send(KEY_SHIFT,false)
	await tap(KEY_0,true,true)
	check(remote.channel(b)==9 and remote.channel(a)==1,"Swap occupied slots")
	await tap(KEY_0,true,true)
	check(remote.channel(b)==-1 and remote.active(),"Clear without losing current view")
	await tap(KEY_0,true,true)
	await tap(KEY_0)
	check(not remote.active() and otis.controls_enabled and otis.camera.is_current(),"Repeat returns to Otis")
	await tap(KEY_2)
	await tap(KEY_ESCAPE,false)
	check(not remote.active() and otis.controls_enabled and otis.camera.is_current(),"Escape restores Otis")
	var packing:=otis.equipment.store_world(b)
	await frames(3)
	check(packing.ok and remote.availability(b_id)=="SATCHEL","B carried in satchel")
	await tap(KEY_2)
	await tap(KEY_0)
	check(remote.probe==a and b.storage_owner==otis.equipment.container,"No remote unpacking")
	await tap(KEY_ESCAPE,false)
	await frames(30)
	var result:String=facility.save_world()
	var saved:=Files.test(doc)
	check(not saved.has("error") and saved.state.wake.has("links"),"Links saved · "+result)
	if failures==0:
		await restore_case(saved.state)
	await Retire.unload(self,facility)
	print("RD-031B.1 OP/01 · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)

func restore_case(saved:Dictionary) -> void:
	var before:=remote.snapshot_links()
	for bad in [a_id,"RD018-AURORA","RD-SCRAP-99999",123]:
		var malformed:=saved.duplicate(true)
		malformed.wake.links[0]=bad
		check(Checkpoint.validate_data(doc,malformed)!="","Reject duplicate, foreign or invalid link")
	var older:=saved.duplicate(true)
	older.wake.erase("links")
	check(Checkpoint.validate_data(doc,older)=="","Earlier wake state is readable")
	await Retire.unload(self,facility)
	if not await begin(saved): return
	check(remote.snapshot_links()==before and remote.channel(a)==1 and remote.channel(b)==9,"Restored assignments")
	check(remote.availability(b_id)=="SATCHEL" and not b.deployable(),"Stored across Continue")
	# A tight four-sided fixture obstructs every satchel-to-floor path.
	var guard:=StaticBody3D.new()
	guard.position=otis.global_position
	facility.add_child(guard)
	for i in 4:
		var shape:=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=Vector3(1.02,2.9,.04)
		shape.rotation.y=i*PI*.5
		shape.position=Vector3(0,1.,.50).rotated(Vector3.UP,shape.rotation.y)
		guard.add_child(shape)
	await frames(3)
	await tap(KEY_0)
	check(not remote.active() and otis.equipment.container.contains(b) and not b.deployable(),"No release through walls")
	guard.queue_free()
	await frames(3)
	await tap(KEY_0)
	check(remote.probe==b and b.deployable() and not otis.equipment.container.contains(b) and b.get_parent()==facility,"Physical deployment · "+remote.link_message)
	check(WorldEntities.resolve(facility,b_id)==b and get_nodes_in_group(&"observation_probes").size()==2,"Same physical identity, no clones")
	print("Restored links ",remote.snapshot_links()," / clearance deployment ",b.global_position)
	b.queue_free()
	await frames(3)
	check(not remote.active() and otis.camera.is_current() and remote.availability(b_id)=="OFFLINE","Lost unit releases controls and reserves serial")
	await tap(KEY_0)
	check(not remote.active(),"Offline slot cannot connect")
