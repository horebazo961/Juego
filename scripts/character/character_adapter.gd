## CharacterAdapter — Bridges combat entities with visual representation.
## Etapa 08 (hardened): optional GLB with full validation + automatic HumanoidRig fallback.
## Architecture rule: combat logic stays independent of visual mesh/skeleton.
class_name CharacterAdapter
extends Node3D

signal death_animation_finished

## Optional path to a PackedScene (.glb / .tscn) that contains a usable Skeleton3D + AnimationPlayer.
## Leave empty (or provide an invalid path) to force procedural HumanoidRig fallback.
@export var glb_scene_path: String = ""
## Ajustes específicos del asset: escala extra y giro del modelo respecto a -Z.
var glb_scale: float = 1.0
var glb_yaw_offset: float = 0.0

var rig: HumanoidRig = null
var glb_instance: Node3D = null
var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null

var _owner_body: CharacterBody3D
var _death_played: bool = false
var _using_glb: bool = false
var _current_anim: String = ""
var _anim_map: Dictionary = {}  # logical_name -> actual clip name
var _faction: int = 0
var _scale: float = 1.0


func setup(body: CharacterBody3D, faction: int = HumanoidRig.Faction.AXIS, scale: float = 1.0, preferred_glb_path: String = "") -> void:
	_owner_body = body
	_faction = faction
	_scale = scale
	if preferred_glb_path != "":
		glb_scene_path = preferred_glb_path

	_clear_visual()

	if glb_scene_path != "" and ResourceLoader.exists(glb_scene_path):
		if _try_load_glb(glb_scene_path, scale):
			return
		# If we reach here the model was incomplete → already cleaned by _try_load_glb

	_activate_procedural_fallback(faction, scale)


func _clear_visual() -> void:
	if glb_instance and is_instance_valid(glb_instance):
		glb_instance.queue_free()
	glb_instance = null
	if rig and is_instance_valid(rig):
		rig.queue_free()
	rig = null
	anim_player = null
	skeleton = null
	_using_glb = false
	_current_anim = ""
	_anim_map.clear()


func _try_load_glb(path: String, scale: float) -> bool:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_warning("[CharacterAdapter] GLB load failed (not a PackedScene): %s" % path)
		return false

	var instance: Node = scene.instantiate()
	if instance == null or not (instance is Node3D):
		push_warning("[CharacterAdapter] GLB root is not Node3D: %s" % path)
		if instance:
			instance.queue_free()
		return false

	var root: Node3D = instance as Node3D
	root.scale = Vector3.ONE * (scale * glb_scale)
	root.rotation.y = glb_yaw_offset

	# Discover required nodes
	var found_skeleton: Skeleton3D = _find_node_of_type(root, "Skeleton3D") as Skeleton3D
	var found_player: AnimationPlayer = _find_node_of_type(root, "AnimationPlayer") as AnimationPlayer
	var has_skinned_mesh: bool = _has_skinned_mesh(root, found_skeleton)

	if found_skeleton == null:
		push_warning("[CharacterAdapter] GLB missing Skeleton3D → fallback: %s" % path)
		root.queue_free()
		return false
	if found_player == null:
		push_warning("[CharacterAdapter] GLB missing AnimationPlayer → fallback: %s" % path)
		root.queue_free()
		return false
	if not has_skinned_mesh:
		push_warning("[CharacterAdapter] GLB has no MeshInstance3D linked to Skeleton3D → fallback: %s" % path)
		root.queue_free()
		return false

	# Build animation name map (flexible matching)
	var map: Dictionary = _build_anim_map(found_player)
	if not map.has("idle") and not map.has("walk") and not map.has("death"):
		push_warning("[CharacterAdapter] GLB has no usable idle/walk/death clips → fallback: %s" % path)
		root.queue_free()
		return false

	# Success — attach
	add_child(root)
	glb_instance = root
	skeleton = found_skeleton
	anim_player = found_player
	_anim_map = map
	_using_glb = true
	_play_logical("idle", true)
	print("[CharacterAdapter] GLB accepted: %s | clips: %s" % [path, str(map.keys())])
	return true


func _find_node_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found := _find_node_of_type(child, type_name)
		if found:
			return found
	return null


func _has_skinned_mesh(node: Node, skel: Skeleton3D) -> bool:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.skeleton != NodePath("") or (skel and mi.get_parent() == skel) or mi.skin != null:
			return true
		# Common Godot import layout: MeshInstance3D is sibling or child of Skeleton3D
		if skel and (mi.get_parent() == skel.get_parent() or mi.get_parent() == skel):
			return true
	for child in node.get_children():
		if _has_skinned_mesh(child, skel):
			return true
	return false


func _build_anim_map(player: AnimationPlayer) -> Dictionary:
	var map: Dictionary = {}
	var logicals := ["idle", "walk", "run", "aim", "death"]
	var list: PackedStringArray = player.get_animation_list()
	for logical in logicals:
		for clip in list:
			var lower := String(clip).to_lower()
			if logical == lower or lower.ends_with("/" + logical) or logical in lower:
				map[logical] = clip
				break
	return map


func _activate_procedural_fallback(faction: int, scale: float) -> void:
	rig = HumanoidRig.new()
	rig.faction = faction as HumanoidRig.Faction
	rig.body_scale = scale
	rig.position = Vector3.ZERO
	add_child(rig)
	_using_glb = false
	print("[CharacterAdapter] Using procedural HumanoidRig fallback (faction=%d)" % faction)


func _play_logical(logical: String, force: bool = false) -> void:
	if not _using_glb or anim_player == null:
		return
	if not force and _current_anim == logical:
		return  # avoid restarting the same animation every frame
	if not _anim_map.has(logical):
		return
	var clip: String = _anim_map[logical]
	if anim_player.has_animation(clip):
		anim_player.play(clip)
		_current_anim = logical


func sync_locomotion(_delta: float, vel: Vector3, on_floor: bool) -> void:
	if _death_played:
		return
	var horizontal := Vector3(vel.x, 0.0, vel.z)
	var speed := horizontal.length()
	var moving := on_floor and speed > 0.2

	if _using_glb:
		if moving:
			if speed > 4.5 and _anim_map.has("run"):
				_play_logical("run")
			else:
				_play_logical("walk")
		else:
			_play_logical("idle")
	else:
		if rig:
			rig.update_locomotion(_delta, speed, moving)


func play_aim(aiming: bool) -> void:
	if _death_played:
		return
	if _using_glb:
		if aiming and _anim_map.has("aim"):
			_play_logical("aim")
		elif not aiming:
			_play_logical("idle")
	elif rig:
		rig.play_aim_pose(aiming)


func play_death() -> void:
	if _death_played:
		return
	_death_played = true

	var duration: float = 1.0
	if _using_glb:
		_play_logical("death", true)
		if anim_player and _anim_map.has("death"):
			var clip_name: String = _anim_map["death"]
			if anim_player.has_animation(clip_name):
				var anim: Animation = anim_player.get_animation(clip_name)
				if anim:
					duration = maxf(anim.length, 0.4)
	elif rig:
		rig.set_animation_state("death")
		duration = 0.85

	await get_tree().create_timer(duration).timeout
	if is_instance_valid(self):
		death_animation_finished.emit()


func get_rig() -> HumanoidRig:
	return rig


func is_using_glb() -> bool:
	return _using_glb


func get_available_clips() -> Array:
	return _anim_map.keys()
