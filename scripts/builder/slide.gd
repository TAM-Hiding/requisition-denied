extends Node3D
## Two leaves retract into wall pockets. Check the whole swept aperture
## before closing and during every closing tick, including loose hardware.

var opened := false
var moving := false
var blocked := false
var leaves:Array[AnimatableBody3D] = []
var indicators:Array[MeshInstance3D] = []
var width := 0.0
var height := 0.0
var travel := 0.0
var _target := false
var _phase := 0.0
var _query := PhysicsShapeQueryParameters3D.new()
var _preview := false

func prepare(link:Dictionary, preview:bool) -> void:
	_preview = preview
	width = link.w
	height = link.h
	travel = link.travel
	var sweep := BoxShape3D.new()
	sweep.size = Vector3(width-.004,height-.004,.082)
	_query.shape = sweep
	_query.margin = 0
	_query.exclude = [leaves[0].get_rid(),leaves[1].get_rid()]
	set_open(link.open)

func _indicator() -> void:
	var status := "yellow" if moving else ("cool_lamp" if opened else "warm_lamp")
	if blocked: status = "red"
	for lens in indicators: lens.material_override = FacilityPalette.get_surface(status)

func _position_leaves() -> void:
	var horizontal := width*.25+smoothstep(0,1,_phase)*travel
	leaves[0].position = Vector3(-horizontal,height*.5,0)
	leaves[1].position = Vector3(horizontal,height*.5,0)

func set_open(value:bool) -> void:
	opened = value
	moving = false
	blocked = false
	_target = value
	_phase = 1.0 if value else 0.0
	_position_leaves()
	_indicator()
	set_physics_process(false)

func obstructed() -> bool:
	if not is_inside_tree(): return true
	_query.transform = global_transform * Transform3D(Basis.IDENTITY,Vector3.UP*height*.5)
	return not get_world_3d().direct_space_state.intersect_shape(_query,1).is_empty()

func toggle() -> bool:
	if _preview or moving: return false
	blocked = opened and obstructed()
	if blocked:
		_indicator()
		return false
	_target = not opened
	moving = true
	_indicator()
	set_physics_process(true)
	return true

func _physics_process(delta:float) -> void:
	if not moving: return
	if not _target and obstructed():
		blocked = true
		_target = true
		_indicator()
	var goal := 1.0 if _target else 0.0
	_phase = move_toward(_phase,goal,delta/maxf(.6,travel/1.2))
	_position_leaves()
	if _phase==goal: set_open(_target)
