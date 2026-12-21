## CharacterAdapter — Bridges combat entities with visual representation.
## Etapa 08: supports optional GLB scene; falls back to HumanoidRig (procedural).
## Architecture rule: combat logic stays independent of visual mesh/skeleton.
class_name CharacterAdapter
extends Node3D

signal death_animation_finished

## Optional path to a PackedScene (.glb / .tscn) that contains Skeleton3D + AnimationPlayer.
## Leave empty to force procedural HumanoidRig fallback.
@export var glb_scene_path: String = ""

var rig: HumanoidRig                  ## Procedural fallback (always available)
var glb_instance: Node3D = null       ## Instantiated GLB root (if loaded)
var anim_player: AnimationPlayer = null
var _owner_body: CharacterBody3D
var _death_played: bool = false
var _using_glb: bool = false
var _current_anim: String = "idle"


func setup(body: CharacterBody3D, faction: int = HumanoidRig.Faction.AXIS, scale: float = 1.0, preferred_glb_path: String = "") -> void:
	_owner_body = body
	if preferred_glb_path != "":
		glb_scene_path = preferred_glb_path

	# Try GLB first (Etapa 08 path)
	if glb_scene_path != "" and ResourceLoader.exists(glb_scene_path):
		var scene: PackedScene = load(glb_scene_path) as PackedScene
		if scene:
			glb_instance = scene.instantiate()
			glb_instance.scale = Vector3.ONE * scale
			add_child(glb_instance)
			_find_animation_player(glb_instance)
			_using_glb = true
			_play_glb_anim("idle")
			return

	# Fallback: procedural HumanoidRig (Etapa 07 behaviour — always safe)
	rig = HumanoidRig.new()
	rig.faction = faction as HumanoidRig.Faction
	rig.body_scale = scale
	rig.position = Vector3(0, 0, 0)
	add_child(rig)
	_using_glb = false


func _find_animation_player(node: Node) -> void:
	if node is AnimationPlayer:
		anim_player = node as AnimationPlayer
		return
	for child in node.get_children():
		_find_animation_player(child)
		if anim_player:
			return


func _play_glb_anim(anim_name: String) -> void:
	if not _using_glb or anim_player == null:
		return
	# Accept common naming conventions (idle, Idle, IDLE, mixamo.com|Idle, etc.)
	var candidates: Array[String] = [anim_name, anim_name.to_lower(), anim_name.capitalize()]
	for c in candidates:
		if anim_player.has_animation(c):
			anim_player.play(c)
			_current_anim = c
			return
	# Soft fallback: first animation that contains the name
	for lib_name in anim_player.get_animation_list():
		if anim_name.to_lower() in lib_name.to_lower():
			anim_player.play(lib_name)
			_current_anim = lib_name
			return


func sync_locomotion(delta: float, vel: Vector3, on_floor: bool) -> void:
	if _death_played:
		return
	var horizontal := Vector3(vel.x, 0.0, vel.z)
	var speed := horizontal.length()
	var moving := on_floor and speed > 0.2

	if _using_glb:
		if moving:
			_play_glb_anim("walk")
		else:
			_play_glb_anim("idle")
	else:
		if rig:
			rig.update_locomotion(delta, speed, moving)


func play_aim(aiming: bool) -> void:
	if _death_played:
		return
	if _using_glb:
		# Minimal: many free models lack dedicated aim; keep walk/idle for now
		# Future: map "aim" / "Aim" when available
		pass
	elif rig:
		rig.play_aim_pose(aiming)


func play_death() -> void:
	if _death_played:
		return
	_death_played = true
	if _using_glb:
		_play_glb_anim("death")
		# Approximate duration; real models may expose animation length
		await get_tree().create_timer(1.2).timeout
	elif rig:
		rig.set_animation_state("death")
		await get_tree().create_timer(0.85).timeout
	death_animation_finished.emit()


func get_rig() -> HumanoidRig:
	return rig


func is_using_glb() -> bool:
	return _using_glb
