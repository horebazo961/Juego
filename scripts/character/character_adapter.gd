## CharacterAdapter — Bridges combat entities with HumanoidRig.
class_name CharacterAdapter
extends Node3D

signal death_animation_finished

var rig: HumanoidRig
var _owner_body: CharacterBody3D
var _death_played: bool = false


func setup(body: CharacterBody3D, faction: int = HumanoidRig.Faction.AXIS, scale: float = 1.0) -> void:
	_owner_body = body
	rig = HumanoidRig.new()
	rig.faction = faction as HumanoidRig.Faction
	rig.body_scale = scale
	rig.position = Vector3(0, 0, 0)
	add_child(rig)


func sync_locomotion(delta: float, vel: Vector3, on_floor: bool) -> void:
	if rig == null or _death_played:
		return
	var horizontal := Vector3(vel.x, 0.0, vel.z)
	var speed := horizontal.length()
	var moving := on_floor and speed > 0.2
	rig.update_locomotion(delta, speed, moving)


func play_aim(aiming: bool) -> void:
	if rig and not _death_played:
		rig.play_aim_pose(aiming)


func play_death() -> void:
	if _death_played or rig == null:
		return
	_death_played = true
	rig.set_animation_state("death")
	await get_tree().create_timer(0.85).timeout
	death_animation_finished.emit()


func get_rig() -> HumanoidRig:
	return rig
