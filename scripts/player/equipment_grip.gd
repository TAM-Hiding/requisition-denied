class_name EquipmentGrip
extends Resource
## Transform takes a held model's local grip into the hand socket.
enum Pose { RELAXED, POWER, TRIGGER, CARRY }
@export var pose := Pose.RELAXED
@export var camera_aligned := false
# Hand +X runs from little finger to thumb, -Z faces into the grip.
# In the tool frame the thumb points up and the back of the hand faces right.
const HAND_SIZE := 1.12
const HAND_IN_TOOL_FRAME := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
@export var center := Vector3.ZERO
@export var rotation_degrees := Vector3.ZERO
## Handle half-width across the palm and half-depth toward the wrist (meters).
@export var handle_radii := Vector2(0.017, 0.018)

func model_basis() -> Basis:
	return Basis.from_euler(rotation_degrees * PI / 180.0)

static func pose_hand(hand: Node3D, profile: EquipmentGrip) -> void:
	var pose_id := profile.pose if profile != null else Pose.RELAXED
	var socket := (hand.get_node("ToolAlignment") as Node3D).position
	for index in 4:
		var title: String = ["Index", "Middle", "Ring", "Little"][index]
		var finger := hand.get_node(title + "Finger") as MeshInstance3D
		var middle := hand.get_node(title + "Middle") as MeshInstance3D
		var pad := hand.get_node(title + "Tip") as MeshInstance3D
		var finger_rest := rest_transform(finger)
		var pad_rest := rest_transform(pad)
		middle.visible = pose_id != Pose.RELAXED
		if pose_id == Pose.RELAXED:
			finger.transform = finger_rest
			pad.transform = pad_rest
			continue
		var radii := profile.handle_radii
		var x := finger_rest.origin.x
		var root := Vector3(x, -0.078 * HAND_SIZE, -0.008 * HAND_SIZE)
		var knuckle := Vector3(x, socket.y - radii.y - 0.006, socket.z + radii.x * 0.60)
		var hinge := Vector3(x, socket.y - radii.y * 0.85, socket.z - radii.x - 0.005)
		var end := Vector3(x, socket.y + radii.y * 0.20, hinge.z)
		if pose_id == Pose.TRIGGER and index == 0:
			# Index leaves the handle, then curls onto the paddle just forward of it.
			knuckle = Vector3(x, socket.y - radii.y - 0.012, socket.z + radii.x)
			hinge = Vector3(x, knuckle.y - 0.004, socket.z + radii.x * 0.22)
			end = Vector3(x, socket.y - radii.y - 0.007, socket.z - radii.x * 0.50)
		between(finger, root, knuckle)
		between(middle, knuckle, hinge)
		between(pad, hinge, end)
	var thumb := hand.get_node("ThumbBase") as MeshInstance3D
	var tip := hand.get_node("ThumbTip") as MeshInstance3D
	var thumb_rest := rest_transform(thumb)
	var tip_rest := rest_transform(tip)
	if pose_id == Pose.RELAXED:
		thumb.transform = thumb_rest
		tip.transform = tip_rest
	else:
		var side := signf(thumb_rest.origin.x)
		var width := profile.handle_radii.x
		var near_y := socket.y + profile.handle_radii.y + 0.005
		var joint := Vector3(side * 0.032 * HAND_SIZE, near_y, socket.z - width * 0.35)
		between(thumb, Vector3(side * 0.039, -0.058, -0.017) * HAND_SIZE, joint)
		between(tip, joint, Vector3(side * 0.015, near_y, socket.z - width))

static func between(link: MeshInstance3D, start: Vector3, end: Vector3) -> void:
	var delta := end - start
	var rotation := Basis(Quaternion(Vector3.DOWN, delta.normalized()))
	link.transform = Transform3D(rotation.scaled_local(Vector3(1, delta.length() / (link.mesh as BoxMesh).size.y, 1)),
		(start + end) * 0.5)

static func rest_transform(part: Node3D) -> Transform3D:
	if not part.has_meta(&"relaxed_finger"):
		part.set_meta(&"relaxed_finger", part.transform)
	return part.get_meta(&"relaxed_finger")
