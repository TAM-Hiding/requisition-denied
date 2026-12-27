extends RefCounted
## Receiver, grip, and tool software consult the same installed cartridge.
## Older MA-2/3 manipulators predate the Wayfarer family field.
const Keys := preload("res://scripts/robotics/oem_actions.gd")
static var _steel := {}

static func family(arm: VehicleModule) -> String:
	if not is_instance_valid(arm) or arm.module_kind!=&"arm": return ""
	return arm.get_meta(&"oem_rig",{}).get("family","Manipulator")

static func general(arm: VehicleModule) -> bool:
	return family(arm) in ["WA-1","Manipulator"]

static func tool(arm: VehicleModule) -> bool:
	return general(arm) or family(arm)=="TA-1"

static func jaw(arm: VehicleModule) -> bool:
	return general(arm) or family(arm) in ["PA-1","RA-1"]

static func ferrous(item: PhysicsBody3D) -> bool:
	if _steel.is_empty():
		for row in ScrapCatalog.entries(): _steel[row.recipe] = true
	return _steel.has(String(item.get_meta(&"stock_recipe","")))

static func refusal(arm: VehicleModule,item: PhysicsBody3D,root: PhysicsBody3D) -> String:
	if general(arm): return ""
	if not jaw(arm):
		if family(arm)!="MA-1": return "No cargo grip"
		if not ferrous(item): return "Magnet · steel stock only"
	if item is InteractableObject and item.definition and item.definition.properties.get("workshop_kind")==&"wrench": return "Use a general hand for the wrench"
	if not root is RigidBody3D or root.freeze or root is FasteningTool or root.mass>arm.rated_capacity_kg:
		return "Loose cargo only · %.1f kg limit" % arm.rated_capacity_kg
	return ""

static func moving(part: VehicleModule) -> bool:
	if family(part)!="RA-1": return false
	var rig: Dictionary = part.get_meta(&"oem_rig")
	return absf(rig.extension-rig.extension_goal)>.002

static func route(pilot: OemPilot,event: InputEvent) -> bool:
	if event is InputEventKey and (event.ctrl_pressed or event.meta_pressed): return false
	match family(pilot.arm):
		"RA-1":
			for action in [&"reach_extend",&"reach_retract"]:
				if not Keys.matches(event,action): continue
				var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
				var goal := 1. if action==&"reach_extend" else 0.
				OemLimbs.set_extension(pilot.arm,goal if event.is_pressed() else rig.extension)
				return true
		"MA-1":
			if Keys.matches(event,&"magnet_switch"):
				if event.is_pressed(): pilot.grips[pilot.arm].request(KEY_G)
				return true
			if event is InputEventKey and KEY_G in [event.physical_keycode,event.keycode]: return true
	return false

static func hint(pilot: OemPilot,grip) -> String:
	var part := pilot.arm
	match family(part):
		"GA-1": return pilot.optics.world.robotics.grapples.readout(part)
		"TA-1": return "TA-1 · E Couple Uni-Bolt · select dock to draw"
		"MA-1": return "MA-1 · %s Magnet · steel ≤20 kg · %s" % [Keys.label(&"magnet_switch"),grip.status]
		"PA-1": return "PA-1 · Fine · 3 kg · "+grip.readout()
		"RA-1": return "RA-1 · %s/%s Extend/retract · %.0f mm · %.1f kg · %s" % [
			Keys.label(&"reach_extend"),Keys.label(&"reach_retract"),
			600.*part.get_meta(&"oem_rig").extension,part.rated_capacity_kg,grip.readout()]
	return grip.readout()
