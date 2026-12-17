extends "res://tests/fixtures/rd030b71/arms.gd"
## Use the same service order, onboard gimbal and real mouse/hold/release
## sequence. Select the tube 12 cm above the original planar workspace.
func run() -> void:
	for precision in [false,true]: await trial(precision)
	print("Spatial grip · %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func look(radians: Vector2) -> void:
	if radians.y>0.: radians.y = .15
	super.look(radians)

func exercise(stock: InteractableObject,precision: bool) -> void:
	var arm := view.pilot.arm
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	await super.exercise(stock,precision)
	var height := arm.to_local(rig.datum.global_position).y-OemLimbs.anchor(arm.stage,true,0).origin.y
	print("Spatial carry at release · %.1f mm"%(height*1000.))
	check(rig.has("swing") and height>.075,"Real jaw leaves the original hinge plane")
