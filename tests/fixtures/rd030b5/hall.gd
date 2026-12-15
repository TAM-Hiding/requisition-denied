extends SceneTree
var failed := false
var parts: Array[InteractableObject] = []
var bolts: Array[InstalledFastener] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func run() -> void:
	for id in 4:
		var f := preload("res://scenes/facility.tscn").instantiate()
		root.add_child(f)
		current_scene = f
		while not f.world_ready: await physics_frame
		for i in 12: await physics_frame
		var panel: ScrapPanel = f.robotics_session.scrap_panel
		var crane: BridgeCrane = f.overhead_crane
		parts.clear()
		bolts.clear()
		f.scrap_supply.delivered.connect(func(part): parts.append(part))
		f.fastening.bolt_installed.connect(func(bolt): bolts.append(bolt))
		panel._tabs[3].pressed.emit()
		panel.select_stock(id)
		panel.dispense_button.pressed.emit()
		print("Jig ",id," ",panel.feedback.text," ",parts.size()," parts ",bolts.size()," bolts. Hook ",crane.to_local(crane.hook_attachment().origin))
		check(parts.size()==[17,5,6,8][id],"Article count")
		if parts.size() > 0:
			var start := parts[0].global_position
			for i in (260 if id==0 else 80): await physics_frame
			if id == 0:
				check(crane.rigged_body()==parts[0].assembly_root() and crane.rigging.second_length_m>0,"Both straps")
				check(parts[0].global_position.y>start.y+.25,"Hoisted frame")
				check(bolts.size()==21,"Completed chassis")
				panel.dispense_button.pressed.emit()
				check(parts.size()==17,"Second rig refused")
				var pack := parts[12]
				for bolt in bolts:
					if bolt.a==pack or bolt.b==pack:
						check(f.fastening.remove(bolt),"Underdeck removal")
				check(not pack.fastened and crane.rigging.second_length_m>0,"Pack free, straps retained")
			if id == 1:
				check(parts[0].assembly_root().mass>130 and bolts.size()==2,"Heavy stack")
				check(parts[3].has_meta(&"oem_rig") and parts[4].has_meta(&"oem_rig"),"Both LD-3 rigs")
				print("Rest ",parts[3].global_position-start,parts[4].global_position-start)
			if id == 2: check(bolts.is_empty(),"Loose materials")
			if id == 3: check(f.machines.describe(parts[0]).oem_powered,"Powered maintenance frame")
		f.queue_free()
		for i in 4: await physics_frame
	quit(int(failed))
