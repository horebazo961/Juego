extends CharacterBody3D
## Enemy — WWII Combat Etapa 08.1
## Humanoide GLB (o fallback procedural) vía CharacterAdapter.
## Combate, línea de visión, daño y señales de misión se conservan.

signal eliminated

const SIGHT_RANGE := 25.0
const AIM_RANGE := 8.0
const ATTACK_RANGE := 18.0

## Estados de la maquina de estados del enemigo.
enum State { PATROL, INVESTIGATE, ALERT, COMBAT, TAKE_COVER, REPOSITION, FLANK, RETREAT, DEAD }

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
var state := State.PATROL
var state_time := 1.0
## Dirección actual de patrulla y última posición conocida del jugador.
var patrol_dir := Vector3.ZERO
var last_known_position := Vector3.ZERO
var has_last_known := false
var _lost_sight_time := 0.0
var _spawn_position := Vector3.ZERO
var _combat_cycle := 0
var _shot_audio: AudioStreamPlayer3D
var _muzzle_light: OmniLight3D

const PATROL_SPEED := 1.6
const CHASE_SPEED := 2.4
const ALERT_SPEED := 3.2
const SHOT_DAMAGE := 5


func _ready() -> void:
	_spawn_position = global_position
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

	# Audio de guerra y fogonazo del disparo.
	_shot_audio = AudioStreamPlayer3D.new()
	_shot_audio.max_distance = 70.0
	_shot_audio.unit_size = 12.0
	add_child(_shot_audio)
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.72, 0.28)
	_muzzle_light.omni_range = 6.0
	_muzzle_light.light_energy = 0.0
	_muzzle_light.position = Vector3(0.0, 1.4, -0.7)
	add_child(_muzzle_light)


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
	state_time = maxf(0.0, state_time - delta)
	if _muzzle_light:
		_muzzle_light.light_energy = move_toward(_muzzle_light.light_energy, 0.0, delta * 40.0)

	var diff := player.global_position - global_position
	diff.y = 0.0
	var distance := diff.length()
	var sees := distance < SIGHT_RANGE and _sees_player()
	var aiming := sees and distance <= AIM_RANGE

	# Memoria: recuerda dónde vio al jugador por última vez.
	if sees:
		last_known_position = player.global_position
		has_last_known = true
		_lost_sight_time = 0.0
	else:
		_lost_sight_time += delta

	# Percepción → estado (sin delays que frenen el combate).
	if sees and (state == State.PATROL or state == State.INVESTIGATE):
		state = State.COMBAT
		state_time = 0.0

	# --- Máquina de estados ---
	if state == State.PATROL:
		_patrol(delta)
	elif state == State.INVESTIGATE:
		_move_towards(last_known_position, CHASE_SPEED)
		if not has_last_known or state_time <= 0.0 \
				or global_position.distance_to(last_known_position) < 1.2:
			state = State.PATROL
			state_time = 2.5
	elif state == State.ALERT:
		_face_towards(player.global_position, delta)
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		if state_time <= 0.0:
			state = State.COMBAT if sees else State.INVESTIGATE
			state_time = 3.0
	elif state == State.COMBAT:
		_combat(delta, diff, distance, sees)
	elif state == State.TAKE_COVER:
		# Desplazamiento lateral breve para salir de la línea de tiro.
		var side := Vector3(-diff.normalized().z, 0.0, diff.normalized().x)
		velocity.x = side.x * CHASE_SPEED
		velocity.z = side.z * CHASE_SPEED
		if state_time <= 0.0:
			state = State.COMBAT
	elif state == State.REPOSITION:
		_move_towards(player.global_position + diff.normalized() * -4.0, CHASE_SPEED)
		if state_time <= 0.0:
			state = State.COMBAT
	elif state == State.FLANK:
		# Rodea al jugador en perpendicular para buscar ángulo.
		var around := diff.normalized().rotated(Vector3.UP, PI * 0.5)
		_move_towards(player.global_position + around * 5.0, ALERT_SPEED)
		if state_time <= 0.0:
			state = State.COMBAT
	elif state == State.RETREAT:
		_move_away_from(player.global_position, ALERT_SPEED)
		if state_time <= 0.0:
			state = State.COMBAT
	elif state == State.DEAD:
		velocity = Vector3.ZERO

	# Gravedad.
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15

	move_and_slide()

	if adapter:
		# El apuntado tiene prioridad sobre la locomoción dentro de la máquina de estados.
		adapter.play_aim(aiming)
		adapter.sync_locomotion(delta, velocity, is_on_floor())


## Patrulla por la zona: elige dirección, evita paredes y regresa si se aleja del origen.
func _patrol(delta: float) -> void:
	if state_time <= 0.0:
		state_time = randf_range(1.8, 3.6)
		patrol_dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		if global_position.distance_to(_spawn_position) > 9.0:
			patrol_dir = (_spawn_position - global_position)
			patrol_dir.y = 0.0
			patrol_dir = patrol_dir.normalized()
	if patrol_dir != Vector3.ZERO:
		var step := patrol_dir * PATROL_SPEED * delta
		if test_move(global_transform, step):
			# Obstáculo: gira al lado contrario y acorta la espera.
			patrol_dir = -patrol_dir
			state_time = minf(state_time, 0.4)
		_face_towards(global_position + patrol_dir, delta)
	velocity.x = patrol_dir.x * PATROL_SPEED
	velocity.z = patrol_dir.z * PATROL_SPEED


func _combat(delta: float, diff: Vector3, distance: float, sees: bool) -> void:
	if not sees:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		if _lost_sight_time > 2.5:
			state = State.INVESTIGATE
			state_time = 3.5
		return
	if distance > 0.01:
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
	if distance > AIM_RANGE:
		# Acercarse hasta la distancia de tiro.
		var d := diff.normalized()
		velocity.x = d.x * CHASE_SPEED
		velocity.z = d.z * CHASE_SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		if attack_timer <= 0.0 and distance < ATTACK_RANGE:
			attack_timer = 2.2
			_fire_effects()
			if player.has_method("take_damage"):
				player.take_damage(SHOT_DAMAGE)
			# Alterna cobertura, flanqueo o retirada tras cada disparo.
			_combat_cycle = (_combat_cycle + 1) % 3
			if health < 35:
				state = State.RETREAT
				state_time = 1.6
			elif _combat_cycle == 0:
				state = State.TAKE_COVER
				state_time = 0.8
			elif _combat_cycle == 1:
				state = State.FLANK
				state_time = 1.4


## Sonido de disparo de rifle y fogonazo breve.
func _fire_effects() -> void:
	if _shot_audio:
		_shot_audio.stream = SFX.gunshot("rifle")
		_shot_audio.pitch_scale = randf_range(0.92, 1.08)
		_shot_audio.volume_db = -4.0
		_shot_audio.play()
	if _muzzle_light:
		_muzzle_light.light_energy = 3.0


func _move_towards(target: Vector3, speed: float) -> void:
	var d := target - global_position
	d.y = 0.0
	if d.length() > 0.05:
		d = d.normalized()
		velocity.x = d.x * speed
		velocity.z = d.z * speed
		_face_towards(target, get_physics_process_delta_time())
	else:
		velocity.x = move_toward(velocity.x, 0.0, 6.0)
		velocity.z = move_toward(velocity.z, 0.0, 6.0)


func _move_away_from(target: Vector3, speed: float) -> void:
	var d := global_position - target
	d.y = 0.0
	if d.length() > 0.05:
		d = d.normalized()
		velocity.x = d.x * speed
		velocity.z = d.z * speed


func _face_towards(target: Vector3, delta: float) -> void:
	var d := target - global_position
	d.y = 0.0
	if d.length() < 0.01:
		return
	var target_yaw := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health -= amount
	if health <= 0:
		health = 0
		state = State.DEAD
		velocity = Vector3.ZERO
		set_physics_process(false)
		if _shot_audio:
			_shot_audio.stream=SFX.mech("kill")
			_shot_audio.pitch_scale=0.8
			_shot_audio.volume_db=-2.0
			_shot_audio.play()
		if adapter:
			adapter.play_death()
		else:
			_finish_elimination()
	elif is_instance_valid(player):
		# Reacciona al disparo: vuelve al combate o investiga el origen.
		last_known_position = player.global_position
		has_last_known = true
		state = State.COMBAT if _sees_player() else State.INVESTIGATE
		state_time = 3.0


func _on_death_anim_finished() -> void:
	_finish_elimination()


func _finish_elimination() -> void:
	eliminated.emit()
	queue_free()
