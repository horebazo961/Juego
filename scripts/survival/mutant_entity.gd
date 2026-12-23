class_name MutantEntity
extends CharacterBody3D
## Mutante del modo supervivencia (Etapa 16).
##
## Entidad independiente con salud, agresividad, percepción, territorio,
## memoria de amenazas y comportamiento de grupo. Tres arquetipos (acechador,
## corredor, bruto) definidos por DATOS en SurvivalConfig.
##
## No aparece delante del jugador por arte de magia: MutantManager los instancia
## en sus territorios del mundo y los descarga a distancia.

enum State { PATROL, ALERT, CHASE, ATTACK, RETREAT, FEED }

var archetype := "stalker"
var stats: Dictionary = {}
var home := Vector3.ZERO
var territory_radius := 20.0
var hierarchy := 0
var health := 70.0
var state := State.PATROL
var ctx
var adapter: CharacterAdapter
var target_agent: Node3D
var target_id := ""
var _last_known := Vector3.ZERO
var _memory := 0.0
var _attack_cd := 0.0
var _perceive_cd := 0.0
var _wander := Vector3.ZERO
var _wander_cd := 0.0
var _dead := false
## Etapa 19: identidad de la cadena de infección de este mutante. Los mutantes
## nacidos de una transformación heredan la cadena de su origen.
var mutant_id := ""
var infection_chain := ""


func setup(kind: String, spawn: Vector3, radius: float, rank: int, context) -> void:
	archetype = kind
	stats = (SurvivalConfig.MUTANT_ARCHETYPES.get(kind, SurvivalConfig.MUTANT_ARCHETYPES["stalker"]) as Dictionary).duplicate()
	home = spawn
	territory_radius = radius
	hierarchy = rank
	ctx = context
	health = float(stats.health)
	global_position = spawn
	add_to_group("mutants")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.7
	col.shape = cap
	col.position.y = 0.85
	add_child(col)
	_build_visual()


func _build_visual() -> void:
	adapter = CharacterAdapter.new()
	adapter.name = "AdaptadorMutante"
	var variant := CharacterVariantDB.mutant_for(archetype)
	adapter.glb_scale = float(variant.get("scale", 13.0))
	adapter.glb_yaw_offset = PI
	add_child(adapter)
	adapter.setup(self, HumanoidRig.Faction.AXIS, float(stats.get("scale", 1.0)),
		String(variant.get("path", CharacterVariantDB.FALLBACK.path)), "assault")
	# Un mutante no lleva arma: se retira el accesorio del adaptador.
	if adapter.weapon_attachment != null and is_instance_valid(adapter.weapon_attachment):
		adapter.weapon_attachment.queue_free()
		adapter.weapon_attachment = null
	# Brillo rojo tenue en la cabeza como señal de identidad.
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.9, 0.15, 0.1)
	glow.omni_range = 1.4
	glow.light_energy = 0.8
	glow.position = Vector3(0, 1.45, 0)
	add_child(glow)


func _data_of(agent: Node3D) -> SurvivorData:
	if agent == null:
		return null
	var d = agent.get("data")
	if d is SurvivorData:
		return d
	var link = agent.get("survival_link")
	if link != null:
		var ld = link.get("data")
		if ld is SurvivorData:
			return ld
	return null


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_perceive_cd -= delta
	if _perceive_cd <= 0.0:
		_perceive_cd = 0.4
		_perceive()
	_update_state(delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.2
	move_and_slide()
	if adapter != null:
		adapter.sync_locomotion(delta, velocity, is_on_floor())
		adapter.play_aim(state == State.CHASE or state == State.ATTACK)


## Percepción limitada: distancia, campo de visión, línea de visión y memoria.
func _perceive() -> void:
	var vis := 1.0
	if ctx != null and ctx.environment != null:
		vis = ctx.environment.visibility_multiplier()
	var detect := float(stats.detect_range) * vis
	var best: Node3D = null
	var best_d := detect
	if ctx != null and ctx.survivors != null:
		for agent in ctx.survivors.agent_nodes():
			if agent == null or not is_instance_valid(agent):
				continue
			var data := _data_of(agent)
			if data == null or not data.is_alive():
				continue
			var d := global_position.distance_to(agent.global_position)
			if d > best_d:
				continue
			if not _in_fov(agent.global_position) and d > 4.0:
				continue
			if not _can_see(agent):
				continue
			best = agent
			best_d = d
	if best != null:
		target_agent = best
		target_id = _data_of(best).id if _data_of(best) != null else "jugador"
		_last_known = best.global_position
		_memory = 6.0
	elif context_has_target() and _memory > 0.0:
		_memory -= 0.4
		if _memory <= 0.0:
			target_agent = null
			target_id = ""


func context_has_target() -> bool:
	return target_agent != null and is_instance_valid(target_agent)


func _in_fov(pos: Vector3) -> bool:
	var to := pos - global_position
	to.y = 0.0
	if to.length() < 0.01:
		return true
	var forward := -global_transform.basis.z
	forward.y = 0.0
	return forward.normalized().dot(to.normalized()) >= cos(deg_to_rad(float(stats.fov_deg) * 0.5))


func _has_los(pos: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.3, 0), pos + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Línea de visión hacia una entidad: el rayo puede terminar en ella misma.
func _can_see(agent: Node3D) -> bool:
	if agent == null or not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.3, 0), agent.global_position + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") == agent


func _update_state(delta: float) -> void:
	var hp_ratio := health / maxf(float(stats.health), 1.0)
	if hp_ratio < 0.22 and context_has_target():
		state = State.RETREAT
	elif context_has_target():
		var d := global_position.distance_to(target_agent.global_position)
		state = State.ATTACK if d <= float(stats.attack_range) else State.CHASE
	elif _memory > 0.0:
		state = State.ALERT
	else:
		state = State.PATROL
	match state:
		State.PATROL:
			_patrol(delta)
		State.ALERT:
			_move_to(_last_known, float(stats.speed) * 0.8, delta)
			if global_position.distance_to(_last_known) < 1.5:
				_memory = 0.0
		State.CHASE:
			_move_to(target_agent.global_position, float(stats.speed), delta)
		State.ATTACK:
			_face(target_agent.global_position, delta)
			velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
			_try_attack()
		State.RETREAT:
			var away := global_position + (global_position - target_agent.global_position).normalized() * 8.0
			_move_to(away, float(stats.speed) * 1.1, delta)
			if hp_ratio > 0.35 or not context_has_target():
				state = State.PATROL


func _patrol(delta: float) -> void:
	_wander_cd -= delta
	if _wander_cd <= 0.0:
		_wander_cd = randf_range(3.0, 7.0)
		var a := randf() * TAU
		_wander = home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, territory_radius * 0.8)
	# Fuera de territorio: vuelve a casa.
	if global_position.distance_to(home) > territory_radius:
		_wander = home
	_move_to(_wander, float(stats.speed) * 0.45, delta)


func _move_to(pos: Vector3, speed: float, delta: float) -> void:
	var d := pos - global_position
	d.y = 0.0
	if d.length() > 0.3:
		d = d.normalized()
		velocity.x = d.x * speed
		velocity.z = d.z * speed
		_face(pos, delta)
	else:
		velocity.x = move_toward(velocity.x, 0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 6.0 * delta)


func _face(pos: Vector3, delta: float) -> void:
	var d := pos - global_position
	d.y = 0.0
	if d.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(delta * 7.0, 0, 1))


func _try_attack() -> void:
	if _attack_cd > 0.0 or not context_has_target():
		return
	_attack_cd = 0.9
	var data := _data_of(target_agent)
	if data != null and data.is_alive():
		data.take_damage(float(stats.damage), "mutante")
		_bite(data.id)
	elif target_agent.has_method("take_damage"):
		target_agent.take_damage(int(stats.damage))
	if adapter != null:
		adapter.play_fire()
	if ctx != null and ctx.acoustics != null:
		ctx.acoustics.emit_event("mutant_roar", global_position, 0.7, "mutante")
	if ctx != null and ctx.audio != null:
		ctx.audio.play_at("roar", global_position, -6.0)


## Recibe daño de un superviviente. `hit_position` opcional para el adaptador.
## Mordida: la infección la decide InfectionSystem (probabilidad y cadena), y
## las estadísticas del mutante solo suman lo que realmente ocurrió.
func _bite(victim_id: String) -> void:
	if ctx == null:
		return
	if mutant_id == "":
		mutant_id = name
	if infection_chain == "":
		infection_chain = "cadena:%s" % mutant_id
	var infection = ctx.get("infection")
	if infection == null:
		return
	if not (infection as InfectionSystem).has(mutant_id):
		(infection as InfectionSystem).register_mutant(mutant_id, infection_chain)
	var res: Dictionary = (infection as InfectionSystem).bite(mutant_id, victim_id)
	var stats_owner = ctx.get("mutant_stats")
	if stats_owner != null:
		(stats_owner as MutantStats).record_bite(mutant_id)
		if bool(res.get("infected", false)):
			(stats_owner as MutantStats).record_infection(mutant_id, victim_id)


func take_damage(amount: int, _hit_position: Vector3 = Vector3.INF) -> void:
	if _dead or amount <= 0:
		return
	health -= float(amount)
	if adapter != null:
		adapter.play_hit()
	if health <= 0.0:
		_die()


func _die() -> void:
	_dead = true
	state = State.FEED
	velocity = Vector3.ZERO
	set_physics_process(false)
	if adapter != null:
		adapter.play_death()
	if ctx != null and ctx.mutants != null:
		ctx.mutants.on_mutant_died(self)
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(self):
		queue_free()


func is_dead() -> bool:
	return _dead


func get_archetype_name() -> String:
	return String(stats.get("name", archetype))


func health_ratio() -> float:
	return clampf(health / maxf(float(stats.health), 1.0), 0.0, 1.0)
