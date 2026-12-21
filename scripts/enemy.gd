extends CharacterBody3D
## Enemy — WWII Combat Etapa 07
## Articulated humanoid (Skeleton3D + BoneAttachment3D) via CharacterAdapter.
## Combat, LOS, damage and mission signals preserved from Etapa 6.

signal eliminated

var player: Node3D
var health := 100
var attack_timer := 1.5
var adapter: CharacterAdapter


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.9
	col.shape = cap
	col.position.y = 0.95
	add_child(col)

	adapter = CharacterAdapter.new()
	adapter.name = "CharacterAdapter"
	# Modelos Gobkit (CC0): autor original en cm y miran a +Z.
	adapter.glb_scale = 13.0
	adapter.glb_yaw_offset = PI
	add_child(adapter)
	adapter.setup(self, HumanoidRig.Faction.AXIS, 1.0, "res://assets/models/characters/Rifleman.glb")
	adapter.death_animation_finished.connect(_on_death_anim_finished)


func _sees_player() -> bool:
	if not is_instance_valid(player):
		return false
	var a := global_position + Vector3(0, 1.4, 0)
	var b := player.global_position + Vector3(0, 1.3, 0)
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") == player


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or health <= 0:
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	var diff := player.global_position - global_position
	diff.y = 0.0
	var distance := diff.length()
	var sees := distance < 25.0 and _sees_player()

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15

	if sees and distance > 8.0:
		var d := diff.normalized()
		velocity.x = d.x * 2.0
		velocity.z = d.z * 2.0
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
		if adapter:
			adapter.play_aim(false)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 5.0 * delta)
		if sees and distance < 18.0 and attack_timer <= 0.0:
			attack_timer = 2.2
			if player.has_method("take_damage"):
				player.take_damage(5)
			if adapter:
				adapter.play_aim(true)

	move_and_slide()

	if adapter:
		adapter.sync_locomotion(delta, velocity, is_on_floor())


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health -= amount
	if health <= 0:
		health = 0
		velocity = Vector3.ZERO
		set_physics_process(false)
		if adapter:
			adapter.play_death()
		else:
			_finish_elimination()


func _on_death_anim_finished() -> void:
	_finish_elimination()


func _finish_elimination() -> void:
	eliminated.emit()
	queue_free()
