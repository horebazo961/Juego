## HumanoidRig - Procedural Skeleton3D for WWII Combat Etapa 07 (Godot 4.3/4.8)
## Provisional articulated body. Replace later with licensed GLB models.
class_name HumanoidRig
extends Node3D

enum Faction { ALLIED, AXIS }

@export var faction: Faction = Faction.AXIS
@export var body_scale: float = 1.0

var skeleton: Skeleton3D
var anim_state: String = "idle"
var walk_phase: float = 0.0
var is_dead: bool = false
var _bone_idx: Dictionary = {}
var _uniform_mat: StandardMaterial3D
var _helmet_mat: StandardMaterial3D
var _skin_mat: StandardMaterial3D
var _boot_mat: StandardMaterial3D


func _ready() -> void:
	_build_materials()
	_build_skeleton()
	_attach_meshes()
	_pose_idle()


func _build_materials() -> void:
	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_color = Color(0.63, 0.46, 0.34)
	_boot_mat = StandardMaterial3D.new()
	_boot_mat.albedo_color = Color(0.12, 0.10, 0.08)
	_uniform_mat = StandardMaterial3D.new()
	_helmet_mat = StandardMaterial3D.new()
	if faction == Faction.ALLIED:
		_uniform_mat.albedo_color = Color(0.32, 0.36, 0.22)
		_helmet_mat.albedo_color = Color(0.28, 0.32, 0.20)
	else:
		_uniform_mat.albedo_color = Color(0.22, 0.27, 0.22)
		_helmet_mat.albedo_color = Color(0.12, 0.15, 0.13)


func _build_skeleton() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	var bones := [
		{"name": "Hips", "parent": -1, "origin": Vector3(0, 0.95, 0)},
		{"name": "Spine", "parent": "Hips", "origin": Vector3(0, 0.12, 0)},
		{"name": "Chest", "parent": "Spine", "origin": Vector3(0, 0.18, 0)},
		{"name": "Neck", "parent": "Chest", "origin": Vector3(0, 0.22, 0)},
		{"name": "Head", "parent": "Neck", "origin": Vector3(0, 0.12, 0)},
		{"name": "LeftShoulder", "parent": "Chest", "origin": Vector3(-0.12, 0.18, 0)},
		{"name": "LeftUpperArm", "parent": "LeftShoulder", "origin": Vector3(-0.14, 0, 0)},
		{"name": "LeftLowerArm", "parent": "LeftUpperArm", "origin": Vector3(-0.28, 0, 0)},
		{"name": "LeftHand", "parent": "LeftLowerArm", "origin": Vector3(-0.26, 0, 0)},
		{"name": "RightShoulder", "parent": "Chest", "origin": Vector3(0.12, 0.18, 0)},
		{"name": "RightUpperArm", "parent": "RightShoulder", "origin": Vector3(0.14, 0, 0)},
		{"name": "RightLowerArm", "parent": "RightUpperArm", "origin": Vector3(0.28, 0, 0)},
		{"name": "RightHand", "parent": "RightLowerArm", "origin": Vector3(0.26, 0, 0)},
		{"name": "LeftUpperLeg", "parent": "Hips", "origin": Vector3(-0.10, -0.05, 0)},
		{"name": "LeftLowerLeg", "parent": "LeftUpperLeg", "origin": Vector3(0, -0.42, 0)},
		{"name": "LeftFoot", "parent": "LeftLowerLeg", "origin": Vector3(0, -0.40, 0.04)},
		{"name": "RightUpperLeg", "parent": "Hips", "origin": Vector3(0.10, -0.05, 0)},
		{"name": "RightLowerLeg", "parent": "RightUpperLeg", "origin": Vector3(0, -0.42, 0)},
		{"name": "RightFoot", "parent": "RightLowerLeg", "origin": Vector3(0, -0.40, 0.04)},
	]
	for b in bones:
		var idx := skeleton.get_bone_count()
		skeleton.add_bone(b.name)
		_bone_idx[b.name] = idx
		var parent_idx := -1
		if typeof(b.parent) == TYPE_STRING:
			parent_idx = _bone_idx[b.parent]
		skeleton.set_bone_parent(idx, parent_idx)
		var rest := Transform3D(Basis.IDENTITY, b.origin * body_scale)
		skeleton.set_bone_rest(idx, rest)
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(i, skeleton.get_bone_rest(i).origin)
		skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())


func _attach_meshes() -> void:
	_attach_box("Hips", Vector3(0, 0.02, 0), Vector3(0.34, 0.16, 0.20), _uniform_mat)
	_attach_box("Spine", Vector3(0, 0.06, 0), Vector3(0.30, 0.14, 0.18), _uniform_mat)
	_attach_box("Chest", Vector3(0, 0.10, 0), Vector3(0.42, 0.28, 0.22), _uniform_mat)
	_attach_box("Neck", Vector3(0, 0.04, 0), Vector3(0.12, 0.10, 0.12), _skin_mat)
	_attach_sphere("Head", Vector3(0, 0.08, 0), 0.12, _skin_mat)
	_attach_box("Head", Vector3(0, 0.16, 0.02), Vector3(0.28, 0.12, 0.28), _helmet_mat)
	_attach_box("LeftUpperArm", Vector3(-0.12, 0, 0), Vector3(0.28, 0.10, 0.10), _uniform_mat)
	_attach_box("LeftLowerArm", Vector3(-0.12, 0, 0), Vector3(0.26, 0.08, 0.08), _uniform_mat)
	_attach_box("LeftHand", Vector3(-0.05, 0, 0), Vector3(0.10, 0.06, 0.08), _skin_mat)
	_attach_box("RightUpperArm", Vector3(0.12, 0, 0), Vector3(0.28, 0.10, 0.10), _uniform_mat)
	_attach_box("RightLowerArm", Vector3(0.12, 0, 0), Vector3(0.26, 0.08, 0.08), _uniform_mat)
	_attach_box("RightHand", Vector3(0.05, 0, 0), Vector3(0.10, 0.06, 0.08), _skin_mat)
	_attach_box("LeftUpperLeg", Vector3(0, -0.18, 0), Vector3(0.14, 0.40, 0.14), _uniform_mat)
	_attach_box("LeftLowerLeg", Vector3(0, -0.18, 0), Vector3(0.12, 0.38, 0.12), _helmet_mat)
	_attach_box("LeftFoot", Vector3(0, -0.04, 0.06), Vector3(0.12, 0.08, 0.22), _boot_mat)
	_attach_box("RightUpperLeg", Vector3(0, -0.18, 0), Vector3(0.14, 0.40, 0.14), _uniform_mat)
	_attach_box("RightLowerLeg", Vector3(0, -0.18, 0), Vector3(0.12, 0.38, 0.12), _helmet_mat)
	_attach_box("RightFoot", Vector3(0, -0.04, 0.06), Vector3(0.12, 0.08, 0.22), _boot_mat)


func _attach_box(bone_name: String, local_pos: Vector3, size: Vector3, mat: Material) -> void:
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone_name
	attach.name = "Attach_" + bone_name + "_box"
	skeleton.add_child(attach)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size * body_scale
	mesh.mesh = box
	mesh.position = local_pos * body_scale
	mesh.material_override = mat
	attach.add_child(mesh)


func _attach_sphere(bone_name: String, local_pos: Vector3, radius: float, mat: Material) -> void:
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone_name
	attach.name = "Attach_" + bone_name + "_sphere"
	skeleton.add_child(attach)
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius * body_scale
	sphere.height = radius * 2.0 * body_scale
	mesh.mesh = sphere
	mesh.position = local_pos * body_scale
	mesh.material_override = mat
	attach.add_child(mesh)


func _pose_idle() -> void:
	if is_dead:
		return
	_set_bone_rot("LeftUpperArm", Vector3(0.15, 0, 0.08))
	_set_bone_rot("RightUpperArm", Vector3(0.15, 0, -0.08))
	_set_bone_rot("LeftLowerArm", Vector3(0.25, 0, 0))
	_set_bone_rot("RightLowerArm", Vector3(0.25, 0, 0))


func set_animation_state(state: String) -> void:
	if is_dead and state != "death":
		return
	anim_state = state
	if state == "idle":
		_pose_idle()
	elif state == "death":
		_pose_death()


func update_locomotion(delta: float, speed: float, is_moving: bool) -> void:
	if is_dead:
		return
	if is_moving and speed > 0.15:
		anim_state = "walk"
		walk_phase += delta * clampf(speed * 2.8, 4.0, 9.0)
		var swing := sin(walk_phase)
		var swing2 := sin(walk_phase + PI)
		_set_bone_rot("LeftUpperLeg", Vector3(swing * 0.55, 0, 0))
		_set_bone_rot("RightUpperLeg", Vector3(swing2 * 0.55, 0, 0))
		_set_bone_rot("LeftLowerLeg", Vector3(maxf(0.0, -swing) * 0.7, 0, 0))
		_set_bone_rot("RightLowerLeg", Vector3(maxf(0.0, -swing2) * 0.7, 0, 0))
		_set_bone_rot("LeftUpperArm", Vector3(swing2 * 0.35 + 0.1, 0, 0.08))
		_set_bone_rot("RightUpperArm", Vector3(swing * 0.35 + 0.1, 0, -0.08))
		_set_bone_rot("LeftLowerArm", Vector3(0.3 + absf(swing2) * 0.2, 0, 0))
		_set_bone_rot("RightLowerArm", Vector3(0.3 + absf(swing) * 0.2, 0, 0))
	else:
		if anim_state != "idle":
			set_animation_state("idle")
		walk_phase = move_toward(walk_phase, 0.0, delta * 3.0)


func _pose_death() -> void:
	is_dead = true
	anim_state = "death"
	_set_bone_rot("Hips", Vector3(1.1, 0.3, 0.15))
	_set_bone_rot("Spine", Vector3(0.4, 0, 0))
	_set_bone_rot("Chest", Vector3(0.3, 0, 0))
	_set_bone_rot("Neck", Vector3(0.5, 0, 0))
	_set_bone_rot("LeftUpperLeg", Vector3(-0.6, 0.2, 0.3))
	_set_bone_rot("RightUpperLeg", Vector3(-0.5, -0.15, -0.25))
	_set_bone_rot("LeftLowerLeg", Vector3(1.2, 0, 0))
	_set_bone_rot("RightLowerLeg", Vector3(1.0, 0, 0))
	_set_bone_rot("LeftUpperArm", Vector3(0.8, 0.4, 0.5))
	_set_bone_rot("RightUpperArm", Vector3(0.9, -0.3, -0.4))


func play_aim_pose(aiming: bool) -> void:
	if is_dead:
		return
	if aiming:
		anim_state = "aim"
		_set_bone_rot("RightUpperArm", Vector3(-1.1, -0.15, -0.2))
		_set_bone_rot("RightLowerArm", Vector3(-0.3, 0, 0))
		_set_bone_rot("LeftUpperArm", Vector3(-0.9, 0.2, 0.15))
		_set_bone_rot("LeftLowerArm", Vector3(-0.2, 0, 0))
	else:
		_pose_idle()


func _set_bone_rot(bone_name: String, euler: Vector3) -> void:
	if not _bone_idx.has(bone_name):
		return
	var idx: int = _bone_idx[bone_name]
	skeleton.set_bone_pose_rotation(idx, Quaternion.from_euler(euler))


func get_skeleton() -> Skeleton3D:
	return skeleton


func get_bone_global_pose(bone_name: String) -> Transform3D:
	if not _bone_idx.has(bone_name):
		return global_transform
	return skeleton.get_bone_global_pose(_bone_idx[bone_name])
