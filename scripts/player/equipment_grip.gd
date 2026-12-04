class_name EquipmentGrip
extends Resource
## Transform takes a held model's local grip into the hand socket.
enum Pose { RELAXED, POWER, TRIGGER, CARRY }
@export var pose := Pose.RELAXED
@export var camera_aligned := false
@export var camera_wrist_pitch_degrees := 0.0
@export var center := Vector3.ZERO
@export var rotation_degrees := Vector3.ZERO

func model_basis() -> Basis:
	return Basis.from_euler(rotation_degrees * PI / 180.0)

static func pose_hand(hand: Node3D, profile: EquipmentGrip) -> void:
	var pose_id := profile.pose if profile != null else Pose.RELAXED
	var flex := {Pose.RELAXED: 0.0, Pose.POWER: 0.94, Pose.TRIGGER: 0.78, Pose.CARRY: 0.56}
	for index in 4:
		var title: String = ["Index", "Middle", "Ring", "Little"][index]
		var finger := hand.get_node_or_null(title + "Finger") as Node3D
		var tip := hand.get_node_or_null(title + "Tip") as Node3D
		if finger == null or tip == null:
			continue
		var curl: float = 0.23 if pose_id == Pose.TRIGGER and index == 0 else flex[pose_id]
		var joint := Vector3(finger.position.x, -0.078, -0.008)
		for mesh in [finger, tip]:
			if not mesh.has_meta(&"relaxed_finger"):
				mesh.set_meta(&"relaxed_finger", mesh.transform)
			var rest: Transform3D = mesh.get_meta(&"relaxed_finger")
			var flexion := Basis(Vector3.RIGHT, curl)
			mesh.transform = Transform3D(flexion * rest.basis, joint + flexion * (rest.origin - joint))
