class_name SurvivorManager
extends RefCounted
## Los diez supervivientes de la partida (Etapa 16): uno es el jugador y nueve
## son NPC autónomos. Gestiona la creación, las necesidades de todos, la
## simulación jerárquica por distancia, la evolución de personalidad y las
## eliminaciones. Las instancias de cada partida son siempre nuevas.

var survivors: Array = []
var npcs: Array = []
var player_data: SurvivorData
var ctx
var _rng := RandomNumberGenerator.new()
var _personality_cd := 10.0
## id -> acumulador de tiempo para necesidades en simulación lejana.
var _need_accum: Dictionary = {}
var _far_accum: Dictionary = {}


func setup(layout: Dictionary, context, player: SurvivorData) -> void:
	ctx = context
	player_data = player
	survivors = [player]
	npcs = []
	_need_accum = {}
	_far_accum = {}
	_rng.seed = int(layout.get("seed", 1)) + 991
	var used_names: Dictionary = {player.name: true}
	var spawns: Array = layout.get("survivor_spawns", [])
	for i in range(SurvivalConfig.NPC_COUNT):
		var name := _unique_name(used_names)
		var sd := SurvivorData.new("npc_%d" % i, name, false)
		sd.age = _rng.randi_range(19, 58)
		_seed_personality(sd)
		_seed_inventory(sd)
		sd.spawn_position = spawns[mini(i + 1, spawns.size() - 1)] if not spawns.is_empty() else Vector3.ZERO
		# Apariencia distinta para cada NPC (catálogo de la Etapa 18).
		sd.visual_variant_id = String(CharacterVariantDB.npc_variant(i).id)
		survivors.append(sd)
		var npc := SurvivorNPC.new()
		npc.name = "Superviviente_%d" % i
		ctx.world_root.add_child(npc)
		npc.setup(sd, ctx)
		npc.global_position = sd.spawn_position
		npc.set_tier(2)  # empieza lejos hasta que el jugador se acerque
		npcs.append(npc)
		# Los NPC son oyentes del sistema acústico compartido.
		var acoustics = ctx.get("acoustics")
		if acoustics != null:
			acoustics.register_listener(npc)


func _unique_name(used: Dictionary) -> String:
	for attempt in range(60):
		var name := "%s %s" % [
			SurvivalConfig.FIRST_NAMES[_rng.randi() % SurvivalConfig.FIRST_NAMES.size()],
			SurvivalConfig.LAST_NAMES[_rng.randi() % SurvivalConfig.LAST_NAMES.size()]]
		if not used.has(name):
			used[name] = true
			return name
	return "Superviviente %d" % used.size()


func _seed_personality(sd: SurvivorData) -> void:
	for key in sd.personality.keys():
		sd.personality[key] = _rng.randf_range(0.22, 0.78)
	sd.base_personality = sd.personality.duplicate()


func _seed_inventory(sd: SurvivorData) -> void:
	sd.inventory.apply_capacity_bonus(_rng.randf_range(0.0, 6.0))
	sd.inventory.add("water_bottle", 1, "inicial")
	sd.inventory.add("canned_food", 1, "inicial")
	sd.inventory.add("bandage", 1, "inicial")
	sd.inventory.add("cloth_scrap", 2, "inicial")
	var weapon: String = ["pistol_survival", "rifle_survival", "shotgun_survival"][_rng.randi() % 3]
	sd.inventory.add(weapon, 1, "inicial")
	var ammo := {"pistol_survival": "ammo_9mm", "rifle_survival": "ammo_rifle", "shotgun_survival": "shells"}
	sd.inventory.add(String(ammo[weapon]), 2, "inicial")
	sd.inventory.equip(weapon)
	sd.inventory.load_weapon()
	if _rng.randf() < 0.5:
		sd.inventory.add("multitool", 1, "inicial")


## Crea los datos del jugador (común al resto de supervivientes).
## Etapa 19: el jugador empieza SIN recursos (inventario vacío). Todo lo que
## obtiene viene del mundo (loot) o de otros supervivientes, nunca de regalo.
static func make_player_data(player_name: String = "Jugador") -> SurvivorData:
	var pd := SurvivorData.new("jugador", player_name, true)
	pd.age = 32
	pd.visual_variant_id = "player"
	pd.personality = {"aggression": 0.5, "cooperation": 0.5, "caution": 0.5, "greed": 0.5, "loyalty": 0.5, "curiosity": 0.5, "risk_tolerance": 0.5}
	pd.base_personality = pd.personality.duplicate()
	return pd


func all() -> Array:
	return survivors


func alive() -> Array:
	var out: Array = []
	for s in survivors:
		if (s as SurvivorData).is_alive():
			out.append(s)
	return out


func alive_count() -> int:
	return alive().size()


func get_data(id: String) -> SurvivorData:
	for s in survivors:
		if (s as SurvivorData).id == id:
			return s
	return null


## Nodos-agente vivos: NPCs y el jugador (para percepción y mutantes).
func agent_nodes() -> Array:
	var out: Array = []
	for s in survivors:
		if (s as SurvivorData).is_alive() and (s as SurvivorData).agent != null and is_instance_valid((s as SurvivorData).agent):
			out.append((s as SurvivorData).agent)
	return out


func npc_nodes() -> Array:
	var out: Array = []
	for n in npcs:
		if is_instance_valid(n):
			out.append(n)
	return out


## Tick por frame: niveles de simulación, necesidades y evolución de personalidad.
func update(delta: float) -> void:
	var focus := Vector3.ZERO
	if player_data != null and player_data.agent != null and is_instance_valid(player_data.agent):
		focus = player_data.agent.global_position
	# NPCs: asignar nivel por distancia.
	for n in npcs:
		if not is_instance_valid(n):
			continue
		var npc := n as SurvivorNPC
		if not npc.data.is_alive():
			continue
		var d := npc.global_position.distance_to(focus)
		var tier := 3
		if d <= SurvivalConfig.NEAR_RADIUS:
			tier = 0
		elif d <= SurvivalConfig.MID_RADIUS:
			tier = 1
		elif d <= SurvivalConfig.FAR_RADIUS:
			tier = 2
		npc.set_tier(tier)
		# Solo los NPC cercanos/medios mantienen sus sectores cargados: los
		# lejanos se simulan de forma abstracta y no necesitan geometría.
		if ctx.sector_manager != null:
			if tier <= 1:
				ctx.sector_manager.add_observer(npc)
			else:
				ctx.sector_manager.remove_observer(npc)
		if tier >= 2:
			_far_accum[npc.data.id] = float(_far_accum.get(npc.data.id, 0.0)) + delta
			if float(_far_accum[npc.data.id]) >= SurvivalConfig.FAR_TICK_INTERVAL:
				var step := float(_far_accum[npc.data.id])
				_far_accum[npc.data.id] = 0.0
				npc.simulate_far(step)
	# Necesidades de todos (incluido el jugador).
	for s in survivors:
		var sd := s as SurvivorData
		if not sd.is_alive():
			continue
		sd.survived_seconds += delta
		var tier_index := 0
		if not sd.is_player and sd.agent is SurvivorNPC:
			tier_index = (sd.agent as SurvivorNPC).tier
		var interval := 0.0 if tier_index <= 1 else SurvivalConfig.FAR_TICK_INTERVAL
		_need_accum[sd.id] = float(_need_accum.get(sd.id, 0.0)) + delta
		if interval > 0.0 and float(_need_accum[sd.id]) < interval:
			continue
		var step := float(_need_accum[sd.id])
		_need_accum[sd.id] = 0.0
		sd.needs.tick(step, _context_for(sd))
		if sd.needs.is_dead():
			eliminate(sd, sd.killed_by)
	# Evolución de la personalidad (cada 10 s de partida).
	_personality_cd -= delta
	if _personality_cd <= 0.0:
		_personality_cd = 10.0
		var ids: Array = []
		for s in survivors:
			ids.append((s as SurvivorData).id)
		for s in survivors:
			var sd := s as SurvivorData
			if sd.is_alive():
				sd.evolve_personality(ctx.relationships, ids)


## Contexto ambiental y de actividad que recibe SurvivalNeeds.
func _context_for(sd: SurvivorData) -> Dictionary:
	var pos := sd.spawn_position
	var moving := false
	var sprinting := false
	var resting := false
	var in_combat := false
	if sd.agent != null and is_instance_valid(sd.agent):
		pos = sd.agent.global_position
		var vel: Vector3 = sd.agent.get("velocity") if sd.agent.get("velocity") != null else Vector3.ZERO
		var speed := Vector2(vel.x, vel.z).length()
		moving = speed > 0.4
		sprinting = speed > 4.6
		if sd.agent is SurvivorNPC:
			resting = (sd.agent as SurvivorNPC).is_resting()
			in_combat = (sd.agent as SurvivorNPC).in_combat()
	var protection: Dictionary = {}
	for id in sd.inventory.slots.keys():
		var prot: Dictionary = SurvivalItemDB.get_item(String(id)).get("protection", {})
		for key in prot.keys():
			protection[key] = maxf(float(protection.get(key, 0.0)), float(prot[key]))
	return {
		"temperature": ctx.environment.temperature_at(pos) if ctx.environment != null else 18.0,
		"radiation_rate": ctx.environment.radiation_at(pos) if ctx.environment != null else 0.0,
		"moving": moving, "sprinting": sprinting, "resting": resting,
		"sheltered": false, "night": ctx.environment.is_night() if ctx.environment != null else false,
		"in_combat": in_combat, "protection": protection,
	}


## Marca a un superviviente como eliminado (una sola vez).
func eliminate(sd: SurvivorData, killer_id: String = "") -> void:
	if not sd.is_alive() and sd.eliminated:
		return
	sd.die(killer_id)
	if ctx != null and ctx.has_method("on_survivor_eliminated"):
		ctx.on_survivor_eliminated(sd)


func to_state() -> Dictionary:
	var rows: Array = []
	for s in survivors:
		rows.append((s as SurvivorData).to_state())
	return {"survivors": rows}


func from_state(state: Dictionary) -> void:
	var rows: Array = state.get("survivors", [])
	for i in range(mini(rows.size(), survivors.size())):
		var sd := survivors[i] as SurvivorData
		sd.needs.from_state(rows[i].get("needs", {}))
		sd.inventory.from_state(rows[i].get("inventory", {}))
		sd.personality = (rows[i].get("personality", sd.personality) as Dictionary).duplicate()
		sd.alive = bool(rows[i].get("alive", sd.alive))
		sd.eliminated = bool(rows[i].get("eliminated", sd.eliminated))
		sd.score = float(rows[i].get("score", sd.score))
