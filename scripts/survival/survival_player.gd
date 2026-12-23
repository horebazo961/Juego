class_name SurvivalPlayerLink
extends Node
## Puente entre el jugador FPS existente y el sistema de supervivencia (Etapa 16).
##
## El jugador es UNO de los diez supervivientes y usa el mismo SurvivorData que
## los NPC. Este nodo:
##  - Sincroniza la salud de las necesidades con player.gd (una sola autoridad:
##    SurvivalNeeds.health; player.health es su espejo para el HUD/daño).
##  - Aplica el estado físico a la velocidad de movimiento.
##  - Gestiona la recogida de recursos (E), el consumo rápido (Z/X/C/V) y la
##    interacción social (T).
##  - Pide al HUD los paneles de inventario (I) y fabricación (K).
##
## No controla la cámara ni el movimiento: eso sigue siendo de player.gd.

signal notice(text)
signal inventory_changed
signal panel_requested(panel: String)

var player
var data: SurvivorData
var ctx
var nearby_pickups: Array = []
## Panel de la interfaz abierto ("inventario", "fabricacion" o "").
var open_panel := ""
var _base_walk := 5.0
var _base_sprint := 7.5
var _base_crouch := 2.4
var _last_health := -1
var _death_sent := false
## Evita el bucle: el daño espejado desde necesidades no vuelve a entrar en ellas.
var _syncing := false
## Pasos por material de suelo (el jugador de supervivencia sustituye los suyos).
var _step_accum := 0.0
var _steps: AudioStreamPlayer
var _indoor_cd := 0.0


func setup(p, survivor_data: SurvivorData, context) -> void:
	player = p
	data = survivor_data
	ctx = context
	data.agent = p
	p.survival_link = self
	_base_walk = float(p.walk_speed)
	_base_sprint = float(p.sprint_speed)
	_base_crouch = float(p.crouch_speed)
	# Los pasos los genera este enlace con el material del suelo.
	p.mute_footsteps = true
	_steps = AudioStreamPlayer.new()
	_steps.name = "PasosDeSupervivencia"
	add_child(_steps)
	if p.has_signal("damaged"):
		p.damaged.connect(_on_player_damaged)
	# Los disparos del jugador alimentan el sistema acústico compartido con la IA.
	if p.weapon_system != null and p.weapon_system.has_signal("shot_fired"):
		p.weapon_system.shot_fired.connect(func():
			if ctx != null and ctx.acoustics != null:
				ctx.acoustics.emit_event("player_shot", p.global_position, 1.0, "jugador"))


func _on_player_damaged(amount) -> void:
	if _syncing or data == null or data.needs == null:
		return
	# El daño externo entra en las necesidades (protección del inventario).
	data.take_damage(float(amount), "agresor", _damage_protection())


func _damage_protection() -> float:
	var best := 0.0
	for id in data.inventory.slots.keys():
		var prot: Dictionary = SurvivalItemDB.get_item(String(id)).get("protection", {})
		best = maxf(best, float(prot.get("damage", 0.0)))
	return best


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or data == null:
		return
	_apply_physical_state()
	_sync_health()
	_update_footsteps(delta)
	_update_indoor(delta)
	_tick_melee(delta)


# ---------------------------------------------------------------------------
# Combate cuerpo a cuerpo del jugador (Etapa 20)
# ---------------------------------------------------------------------------

## Golpe rápido o fuerte contra el objetivo más cercano (superviviente o mutante).
func melee_attack(heavy: bool = false) -> bool:
	if data == null or data.melee == null or data.melee.is_stunned():
		return false
	var target := nearest_melee_target(3.0)
	var target_id := String(target.get("id", "")) if target != null else ""
	var kind := MeleeCombat.Attack.HEAVY if heavy else MeleeCombat.Attack.QUICK
	if not data.melee.start(kind, target_id):
		notice.emit("SIN ALIENTO PARA ATACAR" if data.melee.stamina < 10.0 else "AÚN RECUPERANDO")
		return false
	notice.emit("GOLPE %s" % ("FUERTE" if heavy else "RÁPIDO"))
	return true


## Bloqueo mientras se mantiene pulsado el botón (sin arma).
func set_block(on: bool) -> void:
	if data != null and data.melee != null:
		data.melee.try_block(on)


## Objetivo más cercano a distancia de golpe: {node, id, distance}.
func nearest_melee_target(radius: float) -> Dictionary:
	if player == null or not is_instance_valid(player) or ctx == null:
		return {}
	var origin := (player as Node3D).global_position
	var best: Dictionary = {}
	var best_d := radius
	if ctx.survivors != null:
		for s in ctx.survivors.all():
			var other := s as SurvivorData
			if other == data or not other.is_alive() or other.agent == null or not is_instance_valid(other.agent):
				continue
			var d := origin.distance_to((other.agent as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = {"node": other, "id": String(other.id), "distance": d, "kind": "survivor"}
	if ctx.mutants != null:
		for m in ctx.mutants.active_mutants():
			if m == null or not is_instance_valid(m) or (m as MutantEntity).is_dead():
				continue
			var d2 := origin.distance_to((m as Node3D).global_position)
			if d2 < best_d:
				best_d = d2
				best = {"node": m, "id": String((m as MutantEntity).name), "distance": d2, "kind": "mutant"}
	return best


## Avanza el ataque en curso y resuelve el impacto con distancia real.
func _tick_melee(delta: float) -> void:
	if data == null or data.melee == null:
		return
	var event := data.melee.tick(delta)
	if not bool(event.impact):
		return
	var target := _find_melee_target(String(event.target_id))
	if target.is_empty():
		return
	var target_melee: MeleeCombat = target.node.get("melee") if target.node is SurvivorData else null
	var result := data.melee.resolve_hit(
		float(target.distance),
		target_melee != null and target_melee.blocking,
		false)
	if not bool(result.hit):
		notice.emit("FALLO: %s" % String(result.reason))
		return
	if target.kind == "survivor":
		var other := target.node as SurvivorData
		other.take_damage(float(result.damage), String(data.id))
		other.aggressor_id = String(data.id)
		if target_melee != null:
			target_melee.take_hit(float(result.damage), float(result.stun))
		if ctx.relationships != null:
			ctx.relationships.record_attack(String(data.id), String(other.id))
	elif target.node is MutantEntity:
		(target.node as MutantEntity).take_damage(int(result.damage), (target.node as Node3D).global_position)
	notice.emit("IMPACTO %d%s" % [int(result.damage), " (BLOQUEADO)" if bool(result.blocked) else ""])


func _find_melee_target(target_id: String) -> Dictionary:
	if target_id == "" or ctx == null:
		return {}
	if ctx.survivors != null:
		for s in ctx.survivors.all():
			var other := s as SurvivorData
			if String(other.id) == target_id and other.agent != null and is_instance_valid(other.agent):
				return {"node": other, "distance": (player as Node3D).global_position.distance_to((other.agent as Node3D).global_position), "kind": "survivor"}
	if ctx.mutants != null:
		for m in ctx.mutants.active_mutants():
			if m != null and is_instance_valid(m) and String((m as MutantEntity).name) == target_id and not (m as MutantEntity).is_dead():
				return {"node": m, "distance": (player as Node3D).global_position.distance_to((m as Node3D).global_position), "kind": "mutant"}
	return {}


## Pasos con el material real del suelo (hormigón, tierra, hierba, metal, madera, agua).
func _update_footsteps(delta: float) -> void:
	if not player.is_on_floor() or data.needs.is_dead():
		return
	var hspeed := Vector2(player.velocity.x, player.velocity.z).length()
	if hspeed <= 0.5:
		return
	_step_accum += hspeed * delta
	if _step_accum < 2.0:
		return
	_step_accum = 0.0
	var material := "dirt"
	if ctx != null and ctx.audio != null:
		material = ctx.audio.surface_material(player.global_position)
	_steps.stream = SFX.footstep_material(material)
	_steps.pitch_scale = randf_range(0.9, 1.1)
	_steps.volume_db = -15.0
	_steps.play()


## Ajusta el perfil de disparo (interior/exterior) según el techo.
func _update_indoor(delta: float) -> void:
	_indoor_cd -= delta
	if _indoor_cd > 0.0:
		return
	_indoor_cd = 0.5
	if player.weapon_system != null and ctx != null and ctx.audio != null:
		player.weapon_system.indoor = ctx.audio.is_indoor(player.global_position)


## Aplica salud, energía y hemorragia a la velocidad del jugador.
func _apply_physical_state() -> void:
	var needs := data.needs
	var factor := 1.0
	if needs.health < 50.0:
		factor *= lerpf(0.7, 1.0, needs.health / 50.0)
	if needs.energy < 25.0:
		factor *= 0.85
	if needs.bleeding > 0.0:
		factor *= 0.9
	player.walk_speed = _base_walk * factor
	player.sprint_speed = _base_sprint * factor
	player.crouch_speed = _base_crouch * factor


## Espeja la salud de las necesidades en player.gd sin bucles de daño.
func _sync_health() -> void:
	if data.needs.is_dead():
		if not _death_sent and int(player.health) > 0:
			_death_sent = true
			player.take_damage(int(player.health))
		return
	var target := int(round(data.needs.health))
	if target != _last_health:
		_last_health = target
		if target < int(player.health):
			_syncing = true
			player.take_damage(int(player.health) - target)
			_syncing = false
		elif target > int(player.health):
			player.health = mini(target, int(player.max_health))
			player.health_changed.emit(player.health)


func set_open_panel(panel: String) -> void:
	open_panel = panel


## Etapa 20: E (o I) abre o cierra el inventario interactivo.
func toggle_inventory() -> void:
	panel_requested.emit("inventario")


func is_panel_open() -> bool:
	return open_panel != ""


func _unhandled_input(event) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if ctx == null or not ctx.is_active():
		return
	# Con el panel de fabricación abierto, los números fabrican recetas.
	if open_panel == "fabricacion" and event.keycode >= KEY_1 and event.keycode <= KEY_8:
		var ids := CraftingSystem.recipe_ids()
		var index := int(event.keycode - KEY_1)
		if index < ids.size():
			ctx.craft_for_player(String(ids[index]))
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_Z:
			quick_consume(SurvivalItemDB.Category.WATER)
		KEY_X:
			quick_consume(SurvivalItemDB.Category.FOOD)
		KEY_C:
			quick_medical()
		KEY_V:
			quick_consume(SurvivalItemDB.Category.MEDS)
		KEY_I:
			panel_requested.emit("inventario")
		KEY_K:
			panel_requested.emit("fabricacion")
		KEY_T:
			try_social()


## Consume el mejor objeto de una categoría y aplica sus efectos.
func quick_consume(cat: int) -> bool:
	var best := ""
	var best_value := -INF
	for id in data.inventory.slots.keys():
		var it := SurvivalItemDB.get_item(String(id))
		if int(it.get("cat", -1)) != cat:
			continue
		var effects: Dictionary = it.get("effects", {})
		var value := float(effects.get("hydration", 0.0)) + float(effects.get("nutrition", 0.0)) \
			- float(effects.get("infection", 0.0)) + float(effects.get("health", 0.0))
		if value > best_value:
			best_value = value
			best = String(id)
	if best == "":
		notice.emit("NO TIENES %s" % SurvivalItemDB.category_name(cat).to_upper())
		return false
	var effects := data.inventory.consume(best)
	data.needs.apply_effects(effects)
	if ctx != null and ctx.has_method("treat_infection"):
		ctx.treat_infection(data.id, effects)
	notice.emit("USADO: %s" % SurvivalItemDB.display_name(best).to_upper())
	inventory_changed.emit()
	return true


func quick_medical() -> bool:
	for id in ["bandage", "antibiotics", "painkillers", "radiation_pills"]:
		if data.inventory.has(String(id)):
			var effects := data.inventory.consume(String(id))
			data.needs.apply_effects(effects)
			if ctx != null and ctx.has_method("treat_infection"):
				ctx.treat_infection(data.id, effects)
			notice.emit("USADO: %s" % SurvivalItemDB.display_name(String(id)).to_upper())
			inventory_changed.emit()
			return true
	notice.emit("SIN MEDICINAS")
	return false


## Tecla E: recoge el recurso cercano (el más próximo).
func try_interact() -> bool:
	if nearest_pickup() == null:
		return false
	var pickup = nearest_pickup()
	var ok: bool = ctx.loot.collect(pickup, data.inventory, data.id)
	if ok:
		notice.emit("RECOGIDO: %s" % pickup.get_display_name())
		inventory_changed.emit()
	return ok


func register_pickup(pickup) -> void:
	if pickup != null and not nearby_pickups.has(pickup):
		nearby_pickups.append(pickup)


func unregister_pickup(pickup) -> void:
	nearby_pickups.erase(pickup)


func nearest_pickup():
	var best = null
	var best_d := INF
	for p in nearby_pickups:
		if not is_instance_valid(p) or not p.available:
			continue
		var d: float = player.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func get_interaction_text() -> String:
	var pickup = nearest_pickup()
	if pickup != null:
		return pickup.get_prompt()
	var npc := nearest_survivor(4.0)
	if npc != null:
		return "[T] INTERACTUAR CON %s" % npc.name.to_upper()
	return ""


func nearest_survivor(radius: float) -> SurvivorData:
	var best: SurvivorData = null
	var best_d := radius
	for s in ctx.survivors.all():
		var other := s as SurvivorData
		if other == data or not other.is_alive() or other.agent == null or not is_instance_valid(other.agent):
			continue
		var d: float = player.global_position.distance_to(other.agent.global_position)
		if d < best_d:
			best_d = d
			best = other
	return best


## Tecla T: intercambio o amenaza con el superviviente más cercano.
func try_social() -> bool:
	var other := nearest_survivor(4.0)
	if other == null:
		notice.emit("NADIE CERCA")
		return false
	var relations: RelationshipSystem = ctx.relationships
	var side := relations.directed(data.id, other.id)
	if float(side.hostility) > 0.5:
		notice.emit("%s NO PARECE AMISTOSO" % other.name.to_upper())
		other.remember("amenaza", "%s se me acercó con hostilidad" % data.id, data.id)
		return false
	# Intercambio simple: entrego agua o comida y recibo algo que el otro tenga.
	var give := "water_bottle" if data.inventory.has("water_bottle") else ("canned_food" if data.inventory.has("canned_food") else "")
	var take := ""
	for id in other.inventory.slots.keys():
		if String(id) != give:
			take = String(id)
			break
	if give == "" or take == "":
		notice.emit("NO HAY NADA QUE INTERCAMBIAR")
		return false
	data.inventory.transfer_to(other.inventory, give, 1)
	other.inventory.transfer_to(data.inventory, take, 1)
	relations.record_trade(data.id, other.id)
	other.remember("intercambio", "intercambié contigo", data.id)
	if not ctx.scoring.pair_event_exists(data.id, other.id, "trade"):
		ctx.scoring.record(data.id, "trade", {"with": other.id, "item": take})
	notice.emit("INTERCAMBIO: %s ← %s" % [SurvivalItemDB.display_name(take).to_upper(), SurvivalItemDB.display_name(give).to_upper()])
	inventory_changed.emit()
	return true


func status_text() -> String:
	var flags := data.needs.status_flags()
	return ", ".join(flags) if not flags.is_empty() else "ESTABLE"
