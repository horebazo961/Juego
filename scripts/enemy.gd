extends CharacterBody3D
## Enemy — combate FPS de WWII (Etapas 08.1 y 12).
## Humanoide GLB (o fallback procedural) vía CharacterAdapter. Conserva el daño,
## la línea de visión y la señal `eliminated` de las misiones.
##
## Etapa 12: clases por perfil de datos (EnemyClass), armamento con munición y
## recarga, percepción limitada (FOV + LOS + memoria + oído), cobertura
## alcanzable, flanqueo alternado y coordinación vía SquadCoordinator.

signal eliminated

const SIGHT_RANGE := 25.0
const AIM_RANGE := 8.0
const ATTACK_RANGE := 18.0
## A esta distancia se nota al jugador aunque esté fuera del campo de visión
## (pasos, roces): el FOV solo limita la visión a media y larga distancia.
const PROXIMITY_RADIUS := 12.0
const MEMORY_TIME := 4.0

## Estados de la máquina de estados del enemigo.
enum State { PATROL, ALERT, INVESTIGATE, COMBAT, TAKE_COVER, REPOSITION, FLANK, RETREAT, RELOAD, DEAD }

## Catálogo de modelos GLB por facción y clase: se consulta a CharacterModelDB
## (una ruta vacía usa el fallback procedural: nunca se apunta a un archivo inexistente).

## Estadísticas de las armas enemigas (independientes de los modelos del jugador).
const ENEMY_WEAPONS: Dictionary = {
	"rifle": {"range": 42.0, "damage": 8, "interval": 2.0, "mag": 5, "reserve": 20, "sfx": "rifle", "reload": 2.4, "accuracy": 1.0},
	"smg": {"range": 18.0, "damage": 5, "interval": 0.35, "mag": 32, "reserve": 96, "sfx": "smg", "reload": 2.0, "accuracy": 0.85},
	"mg": {"range": 34.0, "damage": 6, "interval": 0.16, "mag": 50, "reserve": 150, "sfx": "rifle", "reload": 3.4, "accuracy": 0.70},
	"sniper": {"range": 60.0, "damage": 18, "interval": 2.8, "mag": 5, "reserve": 15, "sfx": "rifle", "reload": 3.0, "accuracy": 1.6},
	"pistol": {"range": 14.0, "damage": 6, "interval": 0.5, "mag": 7, "reserve": 21, "sfx": "pistol", "reload": 1.6, "accuracy": 0.9},
}

@export_group("Aspecto")
## Facción: decide el modelo GLB por defecto y los colores del fallback procedural.
@export var faction: HumanoidRig.Faction = HumanoidRig.Faction.AXIS
## Ruta GLB opcional para este enemigo. Vacía = modelo por defecto de la facción.
@export_file("*.glb") var model_glb_path: String = ""
## Ajustes de escala/giro para un modelo personalizado (se ignoran con el catálogo).
@export var model_scale: float = 1.0
@export var model_yaw_offset: float = 0.0

@export_group("IA")
## Clase de soldado: rifleman, assault, machine_gunner, marksman o grenadier.
@export var enemy_class_id := "rifleman"

var player: Node3D
var health := 100
var attack_timer := 1.5
var adapter: CharacterAdapter
var state := State.PATROL
var state_time := 1.0
## Perfil de clase activo (EnemyClass) y escuadrón (SquadCoordinator) opcional.
var profile: EnemyClass
var squad = null
## Armas que lleva: id -> {"mag": int, "reserve": int}.
var weapon_inventory: Dictionary = {}
var current_weapon := ""
## Dirección actual de patrulla y última posición conocida del jugador.
var patrol_dir := Vector3.ZERO
var last_known_position := Vector3.ZERO
var has_last_known := false
var _lost_sight_time := 0.0
var _spawn_position := Vector3.ZERO
var _combat_cycle := 0
var _shot_audio: AudioStreamPlayer3D
var _muzzle_light: OmniLight3D
var _aim_time := 0.0
var _reload_left := 0.0
var _contact_report_cd := 0.0
var _shots_since_decision := 0
var _grenade_cd := 6.0
var _cover_target := Vector3.ZERO
var _has_cover := false
var _flank_side := 1.0
var _rng := RandomNumberGenerator.new()
## Zona del último impacto recibido ("head", "torso", "legs" o "body").
var last_hit_zone := "body"


func _ready() -> void:
	_rng.randomize()
	_spawn_position = global_position
	set_enemy_class(enemy_class_id)
	# Las granadas del jugador buscan a los enemigos en este grupo.
	add_to_group("enemies")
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
	adapter.setup(self, faction, 1.0, visual.path, enemy_class_id)
	adapter.death_animation_finished.connect(_on_death_anim_finished)
	if is_instance_valid(player):
		adapter.set_lod_target(player)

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


func _exit_tree() -> void:
	if squad != null and squad.has_method("unregister"):
		squad.unregister(self)


# ---------------------------------------------------------------------------
# Clase y escuadrón
# ---------------------------------------------------------------------------

## Aplica un perfil de clase: salud, estadísticas y armas con su munición.
func set_enemy_class(class_id: String) -> void:
	profile = EnemyClass.get_profile(class_id)
	enemy_class_id = profile.id
	health = profile.health
	weapon_inventory.clear()
	for w in profile.weapons:
		var wid := String(w)
		var spec: Dictionary = ENEMY_WEAPONS.get(wid, {})
		if spec.is_empty():
			continue
		weapon_inventory[wid] = {"mag": int(spec.mag), "reserve": int(spec.reserve)}
	current_weapon = String(profile.weapons[0]) if not profile.weapons.is_empty() else ""


func attach_squad(coordinator) -> void:
	squad = coordinator
	if squad != null and squad.has_method("register"):
		squad.register(self)


func get_class_name_text() -> String:
	return profile.display_name if profile else "Rifleman"


const STATE_NAMES: Array = ["PATROL", "ALERT", "INVESTIGATE", "COMBAT", "TAKE_COVER", "REPOSITION", "FLANK", "RETREAT", "RELOAD", "DEAD"]


func get_state_name() -> String:
	return String(STATE_NAMES[state]) if state >= 0 and state < STATE_NAMES.size() else "?"


func is_reloading() -> bool:
	return state == State.RELOAD


# ---------------------------------------------------------------------------
# Representación visual (sin cambios de la Etapa 08)
# ---------------------------------------------------------------------------

## Devuelve {path, scale, yaw_offset} para la representación visual del enemigo.
## Prioridad: ruta explícita del enemigo > registro por facción y clase > fallback procedural.
func _resolve_visual_config() -> Dictionary:
	if model_glb_path != "":
		return {"path": model_glb_path, "scale": model_scale, "yaw_offset": model_yaw_offset}
	var entry := CharacterModelDB.get_entry(faction, enemy_class_id)
	var path := String(entry.get("path", ""))
	if path != "" and not ResourceLoader.exists(path):
		push_warning("[Enemy] Modelo de facción no encontrado (%s); se usará fallback procedural." % path)
		path = ""
	return {
		"path": path,
		"scale": float(entry.get("scale", 1.0)),
		"yaw_offset": float(entry.get("yaw_offset", 0.0)),
	}


# ---------------------------------------------------------------------------
# Percepción
# ---------------------------------------------------------------------------

func _sees_player() -> bool:
	if not is_instance_valid(player):
		return false
	var a := global_position + Vector3(0, 1.4, 0)
	var b := player.global_position + Vector3(0, 1.3, 0)
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") == player


## Visión con límites: campo de visión + línea de visión, con un radio de
## proximidad en el que se nota al jugador aunque esté detrás.
func _perceives_player(distance: float) -> bool:
	if not _sees_player():
		return false
	if distance <= PROXIMITY_RADIUS:
		return true
	var to := player.global_position - global_position
	to.y = 0.0
	if to.length() < 0.01:
		return true
	var forward := -global_transform.basis.z
	forward.y = 0.0
	var half := deg_to_rad((profile.fov_deg if profile else 140.0) * 0.5)
	return forward.normalized().dot(to.normalized()) >= cos(half)


func _sight_range() -> float:
	return profile.sight_range if profile else SIGHT_RANGE


# ---------------------------------------------------------------------------
# Bucle principal
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or health <= 0:
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	state_time = maxf(0.0, state_time - delta)
	_contact_report_cd = maxf(0.0, _contact_report_cd - delta)
	_aim_time = _aim_time + delta if state == State.COMBAT else move_toward(_aim_time, 0.0, delta * 2.0)
	if _muzzle_light:
		_muzzle_light.light_energy = move_toward(_muzzle_light.light_energy, 0.0, delta * 40.0)

	var diff := player.global_position - global_position
	diff.y = 0.0
	var distance := diff.length()
	var sees := distance < _sight_range() and _perceives_player(distance)
	var aiming := sees and state == State.COMBAT and distance <= (profile.preferred_range if profile else AIM_RANGE) + 1.5

	# Memoria: recuerda dónde vio al jugador por última vez.
	if sees:
		last_known_position = player.global_position
		has_last_known = true
		_lost_sight_time = 0.0
		if squad != null and _contact_report_cd <= 0.0:
			squad.report_contact(player.global_position, self)
			_contact_report_cd = 1.5
	else:
		_lost_sight_time += delta

	# Percepción → estado.
	if sees and (state == State.PATROL or state == State.INVESTIGATE or state == State.ALERT):
		state = State.COMBAT
		state_time = 0.0

	# --- Máquina de estados ---
	match state:
		State.PATROL:
			_patrol(delta)
		State.INVESTIGATE:
			_investigate(delta)
		State.ALERT:
			_face_towards(player.global_position, delta)
			velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
			if state_time <= 0.0:
				state = State.COMBAT if sees else State.INVESTIGATE
				state_time = 3.0
		State.COMBAT:
			_combat(delta, diff, distance, sees)
		State.TAKE_COVER:
			_move_towards(_cover_target if _has_cover else global_position, _speed() * 1.15)
			if state_time <= 0.0 or global_position.distance_to(_cover_target) < 1.0:
				state = State.COMBAT
				state_time = 0.6
		State.REPOSITION:
			_move_towards(player.global_position + diff.normalized() * -4.0, _speed())
			if state_time <= 0.0:
				state = State.COMBAT
		State.FLANK:
			var around := diff.normalized().rotated(Vector3.UP, PI * 0.5 * _flank_side)
			_move_towards(player.global_position + around * 5.0, _speed() * 1.2)
			if state_time <= 0.0:
				_flank_side = -_flank_side  # alterna el lado para no repetir
				state = State.COMBAT
		State.RETREAT:
			_move_away_from(player.global_position, _speed() * 1.15)
			if state_time <= 0.0:
				state = State.RELOAD if _lowest_ammo_weapon() != "" else State.COMBAT
				_reload_left = 1.2
		State.RELOAD:
			_reload_state(delta, sees)
		State.DEAD:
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
		# Agacharse solo mientras se cubre: la animación acompaña a la IA.
		adapter.set_crouch(state == State.TAKE_COVER)
		adapter.sync_locomotion(delta, velocity, is_on_floor())


func _speed() -> float:
	return profile.speed if profile else CHASE_SPEED


const CHASE_SPEED := 2.4
const ALERT_SPEED := 3.2
const PATROL_SPEED := 1.6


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
			patrol_dir = -patrol_dir
			state_time = minf(state_time, 0.4)
		_face_towards(global_position + patrol_dir, delta)
	velocity.x = patrol_dir.x * PATROL_SPEED
	velocity.z = patrol_dir.z * PATROL_SPEED


func _investigate(delta: float) -> void:
	if not has_last_known:
		state = State.PATROL
		state_time = 2.5
		return
	_move_towards(last_known_position, CHASE_SPEED)
	if state_time <= 0.0 or global_position.distance_to(last_known_position) < 1.2:
		state = State.PATROL
		state_time = 2.5
		has_last_known = false


func _combat(delta: float, diff: Vector3, distance: float, sees: bool) -> void:
	if not sees:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		if _lost_sight_time > 2.5:
			state = State.INVESTIGATE
			state_time = MEMORY_TIME
		return
	if distance > 0.01:
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)

	# Cambio de arma según distancia y munición.
	_choose_weapon(distance)

	# Movimiento táctico según la distancia preferida por la clase.
	var preferred := profile.preferred_range if profile else AIM_RANGE
	var min_r := profile.min_range if profile else 3.0
	if distance > preferred + 1.0:
		_move_towards(player.global_position, _speed())
	elif distance < min_r:
		_move_away_from(player.global_position, _speed() * 0.8)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)

	# Disparo.
	if attack_timer <= 0.0 and distance < _weapon_range():
		if current_weapon == "":
			state = State.RETREAT
			state_time = 2.0
		elif int(weapon_inventory[current_weapon].mag) > 0:
			_fire_weapon(distance)
		else:
			state = State.RELOAD
			_reload_left = float(ENEMY_WEAPONS[current_weapon].reload)
			if adapter:
				adapter.play_reload(_reload_left)

	# Granadero: granada a media distancia (nunca a bocajarro).
	if profile and profile.id == "grenadier" and distance > 8.0 and distance < 24.0:
		_grenade_cd -= delta
		if _grenade_cd <= 0.0:
			_grenade_cd = 9.0
			if adapter:
				adapter.play_grenade()
			_throw_grenade(player.global_position)


# ---------------------------------------------------------------------------
# Armamento enemigo
# ---------------------------------------------------------------------------

func _weapon_range() -> float:
	if current_weapon == "":
		return 0.0
	return float(ENEMY_WEAPONS[current_weapon].range)


func has_ammo(weapon_id: String) -> bool:
	if not weapon_inventory.has(weapon_id):
		return false
	var inv: Dictionary = weapon_inventory[weapon_id]
	return int(inv.mag) > 0 or int(inv.reserve) > 0


## Elige el arma más adecuada a la distancia entre las que tienen munición.
func choose_weapon_for_distance(distance: float) -> String:
	var best := ""
	var best_score := -INF
	for id_v in weapon_inventory.keys():
		var id := String(id_v)
		if not has_ammo(id):
			continue
		var spec: Dictionary = ENEMY_WEAPONS[id]
		var ideal := float(spec.range) * 0.6
		var score := -absf(distance - ideal)
		# Correcciones por rol del arma.
		if id == "pistol" and distance > 9.0:
			score -= 100.0
		if id == "smg" and distance > 20.0:
			score -= 60.0
		if id == "sniper" and distance < 12.0:
			score -= 45.0
		if id == "mg" and distance < 6.0:
			score -= 30.0
		if score > best_score:
			best_score = score
			best = id
	return best


func _choose_weapon(distance: float) -> void:
	var best := choose_weapon_for_distance(distance)
	if best != "" and best != current_weapon:
		current_weapon = best
		attack_timer = maxf(attack_timer, 0.35)  # pequeño tiempo de cambio


func _fire_weapon(distance: float) -> void:
	var spec: Dictionary = ENEMY_WEAPONS[current_weapon]
	weapon_inventory[current_weapon].mag = int(weapon_inventory[current_weapon].mag) - 1
	attack_timer = float(spec.interval)
	_fire_effects(String(spec.sfx))
	if adapter:
		adapter.play_fire()
	var chance := get_accuracy_chance(distance)
	if _rng.randf() <= chance and player.has_method("take_damage"):
		player.take_damage(int(spec.damage))
	if squad != null and squad.has_method("report_gunshot"):
		squad.report_gunshot(global_position)
	_shots_since_decision += 1
	if _shots_since_decision >= 2:
		_shots_since_decision = 0
		_decide_tactic()
	if int(weapon_inventory[current_weapon].mag) <= 0:
		state = State.RELOAD
		_reload_left = float(spec.reload)
		if adapter:
			adapter.play_reload(float(spec.reload))


## Precisión justa: depende de distancia, movimiento, clase, arma y tiempo de apuntado.
func get_accuracy_chance(distance: float) -> float:
	var base := profile.accuracy if profile else 0.6
	var weapon_acc := 1.0
	var range_ref := 40.0
	if current_weapon != "":
		weapon_acc = float(ENEMY_WEAPONS[current_weapon].accuracy)
		range_ref = float(ENEMY_WEAPONS[current_weapon].range)
	var dist_factor := clampf(1.0 - distance / (range_ref * 1.3), 0.12, 1.0)
	var move := Vector2(velocity.x, velocity.z).length()
	var move_factor := clampf(1.0 - move / maxf(_speed(), 0.1) * 0.35, 0.6, 1.0)
	var aim_factor := clampf(0.35 + _aim_time / 1.2, 0.35, 1.0)
	return clampf(base * weapon_acc * dist_factor * move_factor * aim_factor, 0.05, 0.92)


func _reload_state(delta: float, sees: bool) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	_reload_left -= delta
	if _reload_left > 0.0:
		return
	if current_weapon != "":
		var inv: Dictionary = weapon_inventory[current_weapon]
		var need := int(ENEMY_WEAPONS[current_weapon].mag) - int(inv.mag)
		var take := mini(need, int(inv.reserve))
		inv.mag = int(inv.mag) + take
		inv.reserve = int(inv.reserve) - take
	# Si el arma sigue vacía, cambia a otra o retrocede.
	if not has_ammo(current_weapon):
		var other := choose_weapon_for_distance(global_position.distance_to(player.global_position))
		if other != "":
			current_weapon = other
			if adapter:
				adapter.play_switch()
		else:
			state = State.RETREAT
			state_time = 2.0
			return
	state = State.COMBAT if sees else State.INVESTIGATE
	state_time = 2.0


func _lowest_ammo_weapon() -> String:
	for id in weapon_inventory.keys():
		if int(weapon_inventory[id].mag) > 0 or int(weapon_inventory[id].reserve) > 0:
			return String(id)
	return ""


## Tras varios disparos elige una táctica; el escuadrón reparte funciones para
## que los enemigos no hagan todos lo mismo a la vez.
func _decide_tactic() -> void:
	if health < 35:
		state = State.RETREAT
		state_time = 1.8
		return
	var role := ""
	if squad != null and squad.has_method("request_role"):
		role = squad.request_role()
	else:
		role = ["suppress", "flank", "advance"][_combat_cycle % 3]
	_combat_cycle += 1
	match role:
		"flank":
			state = State.FLANK
			state_time = 1.6
		"advance":
			state = State.REPOSITION
			state_time = 1.2
		_:
			_cover_target = find_cover_position()
			_has_cover = _cover_target != Vector3.ZERO
			if _has_cover:
				state = State.TAKE_COVER
				state_time = 1.4


# ---------------------------------------------------------------------------
# Cobertura, oído y contacto compartido
# ---------------------------------------------------------------------------

## Busca una cobertura real: alcanzable (test_move) y que tape la línea del jugador.
func find_cover_position() -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var threat := last_known_position
	if not has_last_known and is_instance_valid(player):
		threat = player.global_position
	var best := Vector3.ZERO
	var best_score := -INF
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var candidate := global_position + Vector3(cos(a), 0.0, sin(a)) * 5.0
		if test_move(global_transform, candidate - global_position):
			continue  # no se puede llegar sin atravesar un obstáculo
		var q := PhysicsRayQueryParameters3D.create(threat + Vector3(0, 1.4, 0), candidate + Vector3(0, 1.0, 0))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var score := 0.0
		if not hit.is_empty():
			score += 3.0  # hay un obstáculo real entre el jugador y la cobertura
		score += clampf(1.0 - absf(candidate.distance_to(threat) - 14.0) / 20.0, 0.0, 1.0)
		if score > best_score:
			best_score = score
			best = candidate
	return best if best_score > 0.0 else Vector3.ZERO


## Disparos oídos: investiga el origen si no está ya combatiendo a la vista.
func hear_gunshot(pos: Vector3) -> void:
	if health <= 0:
		return
	last_known_position = pos
	has_last_known = true
	if state != State.COMBAT:
		state = State.INVESTIGATE
		state_time = 5.0


## Un compañero ha compartido un contacto.
func share_contact(pos: Vector3) -> void:
	if health <= 0:
		return
	last_known_position = pos
	has_last_known = true
	if state == State.PATROL or state == State.INVESTIGATE or state == State.ALERT:
		state = State.INVESTIGATE
		state_time = 6.0


## Va a mirar una posición concreta (caída de un compañero, ruido, contacto).
func investigate_position(pos: Vector3) -> void:
	if health <= 0:
		return
	last_known_position = pos
	has_last_known = true
	if state != State.COMBAT:
		state = State.INVESTIGATE
		state_time = 6.0


# ---------------------------------------------------------------------------
# Efectos, movimiento y muerte
# ---------------------------------------------------------------------------

## Sonido de disparo y fogonazo breve.
func _fire_effects(sfx_kind: String = "rifle") -> void:
	if _shot_audio:
		_shot_audio.stream = SFX.gunshot(sfx_kind)
		_shot_audio.pitch_scale = randf_range(0.92, 1.08)
		_shot_audio.volume_db = -4.0
		_shot_audio.play()
	if _muzzle_light:
		_muzzle_light.light_energy = 3.0


## Granada enemiga: proyectil físico real, sin dañar a otros enemigos; el daño
## al jugador se calcula por cercanía al explotar.
func _throw_grenade(target: Vector3) -> void:
	var parent := get_parent()
	if parent == null or not is_inside_tree():
		return
	var proj := GrenadeProjectile.new()
	proj.max_damage = 0  # el daño del jugador se aplica abajo
	proj.blast_radius = 5.5
	parent.add_child(proj)
	proj.global_position = global_position + Vector3(0, 1.5, 0)
	var d := target - proj.global_position
	var flat := Vector3(d.x, 0.0, d.z).normalized()
	proj.linear_velocity = flat * clampf(d.length() * 0.9, 8.0, 16.0) + Vector3.UP * 5.5
	proj.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-2.0, 2.0), randf_range(-4.0, 4.0))
	proj.exploded.connect(func(at: Vector3):
		if not is_instance_valid(player) or not player.has_method("take_damage"):
			return
		var dist := at.distance_to(player.global_position)
		if dist < 5.5:
			player.take_damage(int(lerpf(12.0, 45.0, clampf(1.0 - dist / 5.5, 0.0, 1.0))))
	)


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


## Zona corporal del impacto según su altura respecto a los pies. El sistema de
## colisión es una cápsula única (sin hitboxes por hueso), así que la zona se
## deriva de la altura real del impacto: cabeza ≥ 1,55 m, torso ≥ 0,95 m.
func get_hit_zone(hit_position: Vector3) -> String:
	if hit_position == Vector3.INF:
		return "body"  # explosiones y daño sin posición
	var local_y := hit_position.y - global_position.y
	if local_y >= 1.55:
		return "head"
	if local_y >= 0.95:
		return "torso"
	return "legs"


## Multiplicador de daño por zona (legs < body/torso < head).
func get_zone_multiplier(zone: String) -> float:
	match zone:
		"head":
			return 2.5
		"legs":
			return 0.7
		_:
			return 1.0


func get_zone_damage(amount: int, zone: String) -> int:
	return maxi(1, int(round(float(amount) * get_zone_multiplier(zone))))


func take_damage(amount: int, hit_position: Vector3 = Vector3.INF) -> void:
	if health <= 0 or amount <= 0:
		return
	var zone := get_hit_zone(hit_position)
	last_hit_zone = zone
	health -= get_zone_damage(amount, zone)
	if health <= 0:
		health = 0
		state = State.DEAD
		velocity = Vector3.ZERO
		set_physics_process(false)
		if _shot_audio:
			_shot_audio.stream = SFX.mech("kill")
			_shot_audio.pitch_scale = 0.8
			_shot_audio.volume_db = -2.0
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
		if adapter:
			adapter.play_hit()


func _on_death_anim_finished() -> void:
	_finish_elimination()


func _finish_elimination() -> void:
	if squad != null and squad.has_method("on_member_lost"):
		squad.on_member_lost(self)
	eliminated.emit()
	queue_free()
