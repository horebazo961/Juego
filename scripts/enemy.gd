extends CharacterBody3D
## Enemy — WWII Combat Etapa 08.1
## Humanoide GLB (o fallback procedural) vía CharacterAdapter.
## Combate, línea de visión, daño y señales de misión se conservan.

signal eliminated

const SIGHT_RANGE := 25.0
const AIM_RANGE := 8.0
const ATTACK_RANGE := 18.0

## Catálogo de modelos GLB por facción. Una ruta vacía usa el fallback procedural:
## nunca se apunta a un archivo inexistente.
const FACTION_MODELS: Dictionary = {
	HumanoidRig.Faction.AXIS: {
		"path": "res://assets/models/characters/Rifleman.glb",
		"scale": 13.0,
		"yaw_offset": PI,  # Gobkit: original en cm y mirando a +Z; el juego mira a -Z
	},
	HumanoidRig.Faction.ALLIED: {
		"path": "",  # pendiente de modelo aliado CC0; fallback procedural
		"scale": 1.0,
		"yaw_offset": 0.0,
	},
}

@export_group("Aspecto")
## Facción: decide el modelo GLB por defecto y los colores del fallback procedural.
@export var faction: HumanoidRig.Faction = HumanoidRig.Faction.AXIS
## Ruta GLB opcional para este enemigo. Vacía = modelo por defecto de la facción.
@export_file("*.glb") var model_glb_path: String = ""
## Ajustes de escala/giro para un modelo personalizado (se ignoran con el catálogo).
@export var model_scale: float = 1.0
@export var model_yaw_offset: float = 0.0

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
	var visual := _resolve_visual_config()
	adapter.glb_scale = visual.scale
	adapter.glb_yaw_offset = visual.yaw_offset
	add_child(adapter)
	adapter.setup(self, faction, 1.0, visual.path)
	adapter.death_animation_finished.connect(_on_death_anim_finished)


## Devuelve {path, scale, yaw_offset} para la representación visual del enemigo.
## Prioridad: ruta explícita del enemigo > catálogo de su facción > fallback procedural.
func _resolve_visual_config() -> Dictionary:
	if model_glb_path != "":
		return {"path": model_glb_path, "scale": model_scale, "yaw_offset": model_yaw_offset}
	var entry: Dictionary = FACTION_MODELS.get(faction, {})
	var path: String = String(entry.get("path", ""))
	if path != "" and not ResourceLoader.exists(path):
		push_warning("[Enemy] Modelo de facción no encontrado (%s); se usará fallback procedural." % path)
		path = ""
	return {
		"path": path,
		"scale": float(entry.get("scale", 1.0)),
		"yaw_offset": float(entry.get("yaw_offset", 0.0)),
	}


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
	var sees := distance < SIGHT_RANGE and _sees_player()
	var aiming := sees and distance <= AIM_RANGE

	if sees and distance > 0.01:
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15

	if sees and distance > AIM_RANGE:
		var d := diff.normalized()
		velocity.x = d.x * 2.0
		velocity.z = d.z * 2.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 5.0 * delta)
		if sees and distance < ATTACK_RANGE and attack_timer <= 0.0:
			attack_timer = 2.2
			if player.has_method("take_damage"):
				player.take_damage(5)

	move_and_slide()

	if adapter:
		# El apuntado tiene prioridad sobre la locomoción dentro de la máquina de estados.
		adapter.play_aim(aiming)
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
