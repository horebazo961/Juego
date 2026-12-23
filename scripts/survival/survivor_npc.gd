class_name SurvivorNPC
extends CharacterBody3D
## Superviviente NPC del modo postapocalíptico (Etapa 16).
##
## Comparte el mismo SurvivorData que el jugador. Se mueve con física real en
## la capa cercana/media y se simula de forma abstracta cuando está lejos
## (simulación jerárquica de SurvivorManager). Su IA solo usa información
## percibida: no conoce posiciones ni inventarios ocultos.
##
## Visual: CharacterAdapter con el GLB verificado (mismo sistema de personajes
## de la Etapa 15). El modelo es provisional y se documenta como tal.

var data: SurvivorData
var ctx
var adapter: CharacterAdapter
var decision: NPCDecisionSystem
## 0 = cerca (completa), 1 = media (reducida), 2 = lejos (abstracta), 3 = fuera de la zona activa.
var tier := 1
## Conocimiento percibido (nunca global).
var known_mutants: Array = []
var known_survivors: Dictionary = {}
var known_loot: Array = []
var current_action: Dictionary = {}

var _decision_cd := 0.0
var _perceive_cd := 0.0
var _waypoints: Array = []
var _destination := Vector3.ZERO
var _has_destination := false
var _stuck_time := 0.0
var _last_pos := Vector3.ZERO
var _attack_cd := 0.0
var _rest_time := 0.0
var _social_target := ""
var _social_intent := ""
var _fleeing := false
var _dead_handled := false
## Ruidos percibidos recientes (posición APROXIMADA, con incertidumbre).
var heard_events: Array = []
## Tiempo restante escondido en cobertura.
var _hide_time := 0.0
var _cover_pos := Vector3.ZERO


func setup(d: SurvivorData, context) -> void:
	data = d
	ctx = context
	data.agent = self
	global_position = data.spawn_position
	add_to_group("survivors")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	decision = NPCDecisionSystem.new()
	_perceive_cd = randf_range(0.0, 0.4)
	_decision_cd = randf_range(0.0, 0.5)
	_last_pos = global_position
	_build_visual()


func _build_visual() -> void:
	adapter = CharacterAdapter.new()
	adapter.name = "AdaptadorNPC"
	# Variante del catálogo (Etapa 18); si no hay, modelo base verificado.
	var variant := CharacterVariantDB.by_id(data.visual_variant_id) if data.visual_variant_id != "" else CharacterVariantDB.FALLBACK
	adapter.glb_scale = float(variant.get("scale", 13.0))
	adapter.glb_yaw_offset = PI
	add_child(adapter)
	var visual_class := "rifleman"
	var equipped := data.inventory.equipped_weapon
	if equipped != "":
		var tags: Array = SurvivalItemDB.get_item(equipped).get("tags", [])
		if tags.has("pistol"):
			visual_class = "assault"
		elif tags.has("shotgun") or tags.has("rifle"):
			visual_class = "rifleman"
	adapter.setup(self, HumanoidRig.Faction.AXIS, 1.0,
		String(variant.get("path", CharacterVariantDB.FALLBACK.path)), visual_class)


func _physics_process(delta: float) -> void:
	if not data.is_alive():
		if not _dead_handled:
			on_death()
		return
	if tier >= 2:
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _hide_time > 0.0:
		_hide_time = maxf(0.0, _hide_time - delta)
		if global_position.distance_to(_cover_pos) > 1.4:
			_follow_path(delta)
		else:
			velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
	elif _rest_time > 0.0:
		_rest_time -= delta
		velocity.x = move_toward(velocity.x, 0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 6.0 * delta)
	else:
		_follow_path(delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.2
	move_and_slide()
	_detect_stuck(delta)

	if adapter != null:
		adapter.sync_locomotion(delta, velocity, is_on_floor())
		var aiming := String(current_action.get("kind", "")) in ["defend", "approach_survivor"]
		adapter.play_aim(aiming)
		adapter.set_crouch(_hide_time > 0.0)

	_perceive_cd -= delta
	if _perceive_cd <= 0.0:
		_perceive_cd = SurvivalConfig.DECISION_INTERVAL_NEAR * 2.0 if tier == 0 else SurvivalConfig.DECISION_INTERVAL_MID * 2.0
		_perceive()
	_decision_cd -= delta
	if _decision_cd <= 0.0:
		_decision_cd = SurvivalConfig.DECISION_INTERVAL_NEAR if tier == 0 else SurvivalConfig.DECISION_INTERVAL_MID
		_decide()
	_try_social(delta)


## Simulación abstracta para NPC lejanos: movimiento lógico sin física.
## SurvivorManager la llama a ~1 Hz cuando el NPC está fuera de la zona activa.
func simulate_far(delta: float) -> void:
	if not data.is_alive() or tier < 2:
		return
	if _has_destination:
		var to := _destination - global_position
		to.y = 0.0
		if to.length() > 2.0:
			global_position += to.normalized() * minf(to.length(), 2.6 * delta)
		else:
			_has_destination = false
	# Decisiones poco frecuentes con la misma IA (sin percepción fina).
	if _decision_cd <= 0.0:
		_decision_cd = SurvivalConfig.DECISION_INTERVAL_FAR
		_perceive_abstract()
		_decide()


func _perceive_abstract() -> void:
	# Solo lo que está a su alcance inmediato; nada de información global.
	known_mutants.clear()
	if ctx != null and ctx.mutants != null:
		var m = ctx.mutants.nearest(global_position, 12.0)
		if m != null:
			known_mutants.append(m)
	known_survivors.clear()
	if ctx != null and ctx.survivors != null:
		for other in ctx.survivors.all():
			if other == data or not other.is_alive() or other.agent == null:
				continue
			if global_position.distance_to(other.agent.global_position) < 12.0:
				known_survivors[other.id] = {"pos": other.agent.global_position}


func _perceive() -> void:
	var vis := 1.0
	if ctx != null and ctx.environment != null:
		vis = ctx.environment.visibility_multiplier()
	known_mutants.clear()
	if ctx != null and ctx.mutants != null:
		for m in ctx.mutants.active_mutants():
			var mp: Vector3 = (m as Node3D).global_position
			if global_position.distance_to(mp) <= 26.0 * vis and _can_see(m as Node3D):
				known_mutants.append(m)
	known_survivors.clear()
	if ctx != null and ctx.survivors != null:
		for other in ctx.survivors.all():
			if other == data or not other.is_alive() or other.agent == null or not is_instance_valid(other.agent):
				continue
			var op: Vector3 = other.agent.global_position
			if global_position.distance_to(op) <= 22.0 * vis and _can_see(other.agent):
				known_survivors[other.id] = {"pos": op}
	known_loot.clear()
	if ctx != null and ctx.loot != null:
		for p in ctx.loot.loot_near(global_position, 14.0, true):
			known_loot.append(p)
	# Exploración: registro de la primera visita a cada sector.
	if ctx != null and ctx.nav != null:
		var sector: String = ctx.nav.sector_at(global_position)
		if sector != "" and not data.explored.has(sector):
			data.explored[sector] = true
			if ctx.scoring != null:
				ctx.scoring.record(data.id, "explore", {"sector": sector})


## Recibe un evento acústico del sistema compartido. La posición es aproximada:
## la incertidumbre crece cuanto más débil llega el sonido.
func perceive_sound(event: Dictionary) -> void:
	if ctx == null or ctx.acoustics == null:
		return
	var aud: float = ctx.acoustics.audible_to(global_position, event, 1.0, get_rid())
	if aud < 0.05:
		return
	var uncertainty := (1.0 - aud) * 14.0
	var approx: Vector3 = (event.pos as Vector3) + Vector3(randf_range(-uncertainty, uncertainty), 0.0, randf_range(-uncertainty, uncertainty))
	heard_events.append({
		"type": String(event.type), "pos": approx, "intensity": aud,
		"exact": uncertainty < 2.5, "source": String(event.source), "time": float(event.time),
	})
	if heard_events.size() > 6:
		heard_events.pop_front()
	data.remember("sonido", "%s (intensidad %.2f)" % [event.type, aud], String(event.source))


func _has_los(pos: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), pos + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Línea de visión hacia una entidad: el rayo puede terminar en ella misma.
func _can_see(agent: Node3D) -> bool:
	if agent == null or not is_instance_valid(agent) or not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), agent.global_position + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") == agent


func _decide() -> void:
	var action := decision.evaluate(self, ctx)
	_execute(action)


func _execute(action: Dictionary) -> void:
	current_action = action
	_fleeing = false
	match String(action.kind):
		"drink":
			_consume_category(SurvivalItemDB.Category.WATER, "agua")
		"eat":
			_consume_category(SurvivalItemDB.Category.FOOD, "comida")
		"heal":
			_consume_medical()
		"rest":
			_rest_time = 8.0
			data.goal = "descansar"
		"investigate_sound":
			var ev: Dictionary = heard_events.pop_back() if not heard_events.is_empty() else {}
			if not ev.is_empty():
				_set_destination(ev.pos as Vector3)
			data.goal = "investigar ruido"
		"hide":
			var threat := Vector3.ZERO
			if not known_mutants.is_empty() and is_instance_valid(known_mutants[0]):
				threat = (known_mutants[0] as Node3D).global_position
			elif not heard_events.is_empty():
				threat = (heard_events[-1].pos as Vector3)
			_cover_pos = find_cover_position(threat)
			_hide_time = 7.0
			_set_destination(_cover_pos if _cover_pos != Vector3.ZERO else global_position)
			data.goal = "esconderse"
		"flee_noise":
			var ev2: Dictionary = heard_events.pop_back() if not heard_events.is_empty() else {}
			var away := global_position + Vector3(20.0, 0.0, 0.0)
			if not ev2.is_empty():
				away = global_position + (global_position - (ev2.pos as Vector3)).normalized() * 26.0
			_fleeing = true
			_set_destination(away)
			data.goal = "huir del ruido"
		"exploit_noise":
			heard_events.pop_back()
			_explore()
			data.goal = "saquear con el ruido"
		"seek_loot":
			var pos: Vector3 = action.target_pos
			if pos != Vector3.ZERO:
				_set_destination(pos)
				data.goal = "saquear"
			else:
				_explore()
		"flee":
			_fleeing = true
			var away: Vector3 = global_position
			if known_mutants.size() > 0 and is_instance_valid(known_mutants[0]):
				away = global_position + (global_position - (known_mutants[0] as Node3D).global_position).normalized() * 22.0
			_set_destination(away)
			data.goal = "huir"
		"defend":
			var target = known_mutants[0] if not known_mutants.is_empty() else null
			if target != null and is_instance_valid(target):
				var d := global_position.distance_to((target as Node3D).global_position)
				if d <= 16.0 and _has_los((target as Node3D).global_position):
					_shoot_mutant(target as MutantEntity)
				else:
					_set_destination((target as Node3D).global_position)
			data.goal = "combatir"
		"approach_survivor":
			_social_target = String(action.target_id)
			_social_intent = String(action.intent)
			var other: SurvivorData = ctx.survivors.get_data(_social_target) if ctx != null and ctx.survivors != null else null
			if other != null and other.agent != null:
				_set_destination(other.agent.global_position)
			data.goal = "%s a %s" % [_social_intent, _social_target]
		_:
			_explore()


func _explore() -> void:
	if current_action.has("target_pos") and current_action.target_pos != Vector3.ZERO:
		_set_destination(current_action.target_pos)
	else:
		var sector: String = ctx.nav.sector_at(global_position) if ctx.nav != null else ""
		_set_destination(SectorConfig.center_of(sector) if sector != "" else Vector3.ZERO)
	data.goal = "explorar"


func _consume_category(cat: int, label: String) -> void:
	var best := ""
	var best_effect := -INF
	for id in data.inventory.slots.keys():
		var it := SurvivalItemDB.get_item(String(id))
		if int(it.get("cat", -1)) != cat:
			continue
		var effects: Dictionary = it.get("effects", {})
		var value := float(effects.get("hydration", 0.0)) + float(effects.get("nutrition", 0.0)) - float(effects.get("infection", 0.0))
		if value > best_effect:
			best_effect = value
			best = String(id)
	if best == "":
		return
	var effects := data.inventory.consume(best)
	data.needs.apply_effects(effects)
	if ctx != null and ctx.has_method("treat_infection"):
		ctx.treat_infection(data.id, effects)
	data.remember("consumo", "%s: %s" % [label, SurvivalItemDB.display_name(best)])


func _consume_medical() -> void:
	var order: Array = ["bandage", "antibiotics", "painkillers", "radiation_pills"]
	for id in order:
		if data.inventory.has(id):
			var effects := data.inventory.consume(id)
			data.needs.apply_effects(effects)
			if ctx != null and ctx.has_method("treat_infection"):
				ctx.treat_infection(data.id, effects)
			data.remember("consumo", "medicina: %s" % SurvivalItemDB.display_name(id))
			return
	_consume_category(SurvivalItemDB.Category.MEDS, "medicina")


func _shoot_mutant(mutant: MutantEntity) -> void:
	if _attack_cd > 0.0 or mutant == null or mutant.is_dead():
		return
	_attack_cd = 1.0
	var damage := 8
	var weapon := data.inventory.equipped_weapon
	if weapon != "" and data.inventory.use_round():
		damage = int(WeaponModSystem.new().stats_for(weapon).get("damage", 15))
		if adapter != null:
			adapter.play_fire()
	_play_shot_audio(weapon != "")
	if ctx != null and ctx.acoustics != null:
		ctx.acoustics.emit_event("gunshot" if weapon != "" else "melee", global_position, 0.9, data.id)
	if ctx != null and ctx.mutants != null:
		ctx.mutants.hear_noise(global_position, 25.0)
	mutant.take_damage(damage, global_position)
	if mutant.is_dead():
		data.kills += 1
		if ctx != null and ctx.scoring != null:
			ctx.scoring.record(data.id, "combat_win", {"target": "mutante"})


## Sonido real del disparo del NPC. El sistema acústico avisa a la IA; esto suena
## en el mundo 3D según distancia y oclusión.
func _play_shot_audio(has_weapon: bool) -> void:
	if ctx == null or ctx.audio == null:
		return
	if has_weapon:
		ctx.audio.play_weapon_shot(_weapon_sfx_kind(), global_position, ctx.audio.is_indoor(global_position))
	else:
		ctx.audio.play_at("melee", global_position, -8.0)


## Identidad sonora del arma equipada (mapea al catálogo de SFX).
func _weapon_sfx_kind() -> String:
	var w := String(data.inventory.equipped_weapon)
	if w == "":
		return "pistol"
	if w.contains("shotgun"):
		return "kar98k"
	if w.contains("pistol") or w.contains("9mm"):
		return "pistol"
	if w.contains("smg"):
		return "smg"
	return "rifle"


func _try_social(_delta: float) -> void:
	if _social_target == "":
		return
	var other: SurvivorData = ctx.survivors.get_data(_social_target) if ctx != null and ctx.survivors != null else null
	if other == null or not other.is_alive() or other.agent == null:
		_social_target = ""
		return
	if global_position.distance_to(other.agent.global_position) > 2.8:
		return
	_do_social(other, _social_intent)
	_social_target = ""
	_social_intent = ""


func _do_social(other: SurvivorData, intent: String) -> void:
	var relations: RelationshipSystem = ctx.relationships
	var me := data.id
	match intent:
		"comerciar":
			var give := _pick_spare_item()
			var take := _pick_need_item(other)
			if give != "" and take != "":
				data.inventory.transfer_to(other.inventory, give, 1)
				other.inventory.transfer_to(data.inventory, take, 1)
				if relations != null:
					relations.record_trade(me, other.id)
				if ctx.scoring != null and not ctx.scoring.pair_event_exists(me, other.id, "trade"):
					ctx.scoring.record(me, "trade", {"with": other.id, "item": take})
		"robar":
			if not _pair_ready("rob", other.id):
				return
			var item := _pick_need_item(other)
			if item != "":
				var stolen := other.inventory.steal_from(data.inventory, item, 1, me)
				if stolen > 0:
					data.robbed += 1
					other.remember("robo", "%s me robó %s" % [me, SurvivalItemDB.display_name(item)], me)
					if relations != null:
						relations.record_attack(me, other.id)
					if ctx.scoring != null:
						ctx.scoring.record(me, "rob", {"item": item, "units": stolen, "victim": other.id})
		"atacar":
			var weapon := data.inventory.equipped_weapon
			var distance := global_position.distance_to((other.agent as Node3D).global_position) if other.agent != null and is_instance_valid(other.agent) else 0.0
			if weapon != "" and data.inventory.use_round():
				other.take_damage(float(int(WeaponModSystem.new().stats_for(weapon).get("damage", 15))), me)
			else:
				# Cuerpo a cuerpo real (Etapa 20): alcance comprobado, stamina y
				# posibilidad de bloqueo del objetivo. Sin arma no hay daño gratis.
				var heavy := float(data.personality.get("aggression", 0.5)) > 0.6 and data.melee.stamina > 25.0
				var kind := MeleeCombat.Attack.HEAVY if heavy else MeleeCombat.Attack.QUICK
				var target_blocking := other.melee != null and other.melee.blocking
				var strike := data.melee.instant_strike(kind, other.id, distance, target_blocking)
				if not bool(strike.hit):
					return
				other.take_damage(float(strike.damage), me)
				if other.melee != null:
					other.melee.take_hit(float(strike.damage), float(strike.stun))
			other.aggressor_id = me
			if relations != null:
				relations.record_attack(me, other.id)
			if adapter != null:
				adapter.play_fire()
			_play_shot_audio(weapon != "")
			if ctx != null and ctx.acoustics != null:
				ctx.acoustics.emit_event("gunshot" if weapon != "" else "melee", global_position, 0.9, me)
			if not other.is_alive():
				data.kills += 1
				if ctx.scoring != null:
					ctx.scoring.record(me, "kill", {"victim": other.id})
		"ayudar":
			if data.inventory.has("bandage"):
				data.inventory.remove("bandage", 1)
				other.needs.apply_effects({"bleeding": -40.0, "health": 8.0})
				other.remember("ayuda", "%s me ayudó" % me, me)
				if relations != null:
					relations.record_help(me, other.id)
		"aliarse":
			if other.ally_id == "" or other.ally_id == me:
				data.ally_id = other.id
				other.ally_id = me
				if relations != null:
					relations.adjust(me, other.id, {"trust": 0.12}, true)
				data.remember("alianza", "aliado con %s" % other.name, other.id)
				other.remember("alianza", "aliado con %s" % data.name, me)
		"romper":
			if data.ally_id == other.id:
				data.ally_id = ""
			if other.ally_id == me:
				other.ally_id = ""
			if relations != null:
				relations.adjust(me, other.id, {"trust": -0.2, "hostility": 0.1}, true)
			data.remember("traicion", "rompió la alianza con %s" % other.name, other.id)


func _pair_ready(kind: String, other_id: String) -> bool:
	var key := "%s:%s" % [kind, other_id]
	var now := Time.get_ticks_msec() / 1000.0
	var last := float(data.social_cooldowns.get(key, -999.0))
	if now - last < 90.0:
		return false
	data.social_cooldowns[key] = now
	return true


func _pick_spare_item() -> String:
	var best := ""
	var best_qty := 0
	for id in data.inventory.slots.keys():
		var qty := data.inventory.count(String(id))
		if qty > 1 and qty > best_qty:
			best_qty = qty
			best = String(id)
	return best


func _pick_need_item(other: SurvivorData) -> String:
	var want: Array = []
	if other.needs.nutrition < 60.0:
		want.append(SurvivalItemDB.Category.FOOD)
	if other.needs.hydration < 60.0:
		want.append(SurvivalItemDB.Category.WATER)
	if other.needs.health < 60.0:
		want.append(SurvivalItemDB.Category.MEDS)
	for id in other.inventory.slots.keys():
		var cat := int(SurvivalItemDB.get_item(String(id)).get("cat", -1))
		if want.is_empty() or want.has(cat):
			return String(id)
	return ""


# ---------------------------------------------------------------------------
# Movimiento y simulación
# ---------------------------------------------------------------------------

## Busca una cobertura real cerca: alcanzable y que tape la línea del amenaza.
func find_cover_position(threat: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var from := threat
	if from == Vector3.ZERO:
		from = global_position + Vector3(0.0, 0.0, -10.0)
	var best := Vector3.ZERO
	var best_score := -INF
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var candidate := global_position + Vector3(cos(a), 0.0, sin(a)) * 5.0
		if test_move(global_transform, candidate - global_position):
			continue
		var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.4, 0), candidate + Vector3(0, 1.0, 0))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var score := 0.0
		if not hit.is_empty():
			score += 3.0
		score += clampf(1.0 - absf(candidate.distance_to(from) - 12.0) / 20.0, 0.0, 1.0)
		if score > best_score:
			best_score = score
			best = candidate
	return best if best_score > 0.0 else Vector3.ZERO


func _move_speed() -> float:
	var base := 3.2
	if _fleeing:
		base = 5.0
	elif String(current_action.get("kind", "")) == "defend":
		base = 3.6
	var health_factor := clampf(0.55 + data.needs.health / 100.0 * 0.45, 0.4, 1.0)
	var energy_factor := clampf(0.7 + data.needs.energy / 100.0 * 0.3, 0.5, 1.0)
	return base * health_factor * energy_factor


func _set_destination(pos: Vector3) -> void:
	_destination = pos
	_has_destination = true
	if ctx != null and ctx.nav != null:
		_waypoints = ctx.nav.waypoints(global_position, pos)
	else:
		_waypoints = [pos]


func _follow_path(delta: float) -> void:
	if _waypoints.is_empty():
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
		return
	var wp: Vector3 = _waypoints[0]
	var flat := Vector3(wp.x - global_position.x, 0, wp.z - global_position.z)
	if flat.length() < 1.6:
		_waypoints.pop_front()
		return
	var dir := flat.normalized()
	var speed := _move_speed()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 8.0, 0, 1))


func _detect_stuck(delta: float) -> void:
	if velocity.length() > 0.5 and global_position.distance_to(_last_pos) < 0.03:
		_stuck_time += delta
		if _stuck_time > 1.2:
			_stuck_time = 0.0
			# Desvío lateral: nuevo waypoint perpendicular a la dirección deseada.
			var dir: Vector3 = (_waypoints[0] - global_position) if not _waypoints.is_empty() else Vector3.FORWARD
			dir.y = 0.0
			var side: Vector3 = dir.normalized().rotated(Vector3.UP, PI * 0.5) * randf_range(2.5, 4.5)
			_waypoints.insert(0, global_position + side)
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta)
	_last_pos = global_position


## Cambia el nivel de simulación. Lejos se desactiva la física; cerca se reactiva
## y se recoloca sobre el suelo si hacía falta.
func set_tier(new_tier: int) -> void:
	if tier == new_tier:
		return
	var was_far := tier >= 2
	tier = new_tier
	set_physics_process(tier < 2 and data.is_alive())
	if adapter != null:
		adapter.visible = tier <= 2
	if tier < 2 and was_far and is_inside_tree():
		_snap_to_ground()


func _snap_to_ground() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 5, 0), global_position + Vector3(0, -5, 0))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit.position + Vector3(0, 0.1, 0)
		velocity = Vector3.ZERO


func is_resting() -> bool:
	return _rest_time > 0.0


func in_combat() -> bool:
	return String(current_action.get("kind", "")) in ["defend", "approach_survivor"]


func on_death() -> void:
	_dead_handled = true
	set_physics_process(false)
	velocity = Vector3.ZERO
	if adapter != null:
		adapter.play_death()
	if ctx != null and ctx.mutants != null:
		ctx.mutants.hear_noise(global_position, 5.0)
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(self):
		queue_free()
