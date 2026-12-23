class_name SurvivalMatch
extends Node
## Orquestador de una partida del modo supervivencia (Etapa 16).
##
## Máquina de estados: MAIN_MENU → WORLD_GENERATION → MATCH_START →
## ACTIVE_MATCH → FINAL_SURVIVAL → MATCH_RESULTS → RETURN_TO_MENU.
##
## Cada partida crea instancias NUEVAS de todos los sistemas dentro de un
## `world_root` que se libera al terminar: reiniciar nunca reutiliza inventarios,
## posiciones ni estados de la partida anterior.
##
## No acopla la lógica a un jugador local: SurvivorData es común al jugador y a
## los NPC, y los estados son serializables (base para un futuro multijugador).

signal state_changed(state: int)
signal timer_changed(seconds_left: float)
signal survivors_changed(alive: int)
signal notice(text: String)
signal match_finished(results: Array)
signal player_ready(link)

enum State { MAIN_MENU, WORLD_GENERATION, MATCH_START, ACTIVE_MATCH, FINAL_SURVIVAL, MATCH_RESULTS, RETURN_TO_MENU }

const PLAYER_SCRIPT := "res://scripts/player.gd"

## Arma del inventario de supervivencia → arma del sistema FPS (modelo y animación).
## Las armas sin equivalente FPS quedan desarmadas (p. ej. el cuchillo).
const SURVIVAL_TO_FPS_WEAPON: Dictionary = {
	"rifle_survival": "kar98k",
	"pistol_survival": "pistol",
	"shotgun_survival": "garand",
}
## Arma FPS mostrada actualmente ("" = desarmado).
var _fps_weapon := ""
var _reserve_before_reload := 0

var state := State.MAIN_MENU
var duration_minutes := SurvivalConfig.DEFAULT_DURATION_MIN
var time_left := 0.0
var final_time_left := 0.0
var elapsed := 0.0
var seed_value := 0

var world_root: Node3D
var sector_manager: SectorManager
var player
var player_link: SurvivalPlayerLink
var player_data: SurvivorData

var generator: SurvivalWorldGenerator
var layout: Dictionary = {}
var survivors: SurvivorManager
var mutants: MutantManager
var environment: EnvironmentManager
var relationships: RelationshipSystem
var scoring: ScoringSystem
## Infección transmisible y estadísticas de mutantes (Etapa 19).
var infection: InfectionSystem
var mutant_stats: MutantStats
var crafting: CraftingSystem
var weapon_mods: WeaponModSystem
var nav: SurvivalNav
var loot: LootRegistry
## Sistema acústico compartido por audio e IA (Etapa 17).
var acoustics: AcousticEventSystem
## Gestor de audio ambiental y espacial del modo (Etapa 17).
var audio: AudioManager

var results: Array = []
var _minute_accum := 0.0
var _timer_accum := 0.0
var _started := false


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if state == State.ACTIVE_MATCH or state == State.FINAL_SURVIVAL:
		advance(delta)


## Estado jugable (lo consulta el enlace del jugador y el HUD).
func is_active() -> bool:
	return _started and (state == State.ACTIVE_MATCH or state == State.FINAL_SURVIVAL)


func state_name() -> String:
	match state:
		State.MAIN_MENU: return "MENÚ"
		State.WORLD_GENERATION: return "GENERANDO MUNDO"
		State.MATCH_START: return "PREPARANDO"
		State.ACTIVE_MATCH: return "PARTIDA EN CURSO"
		State.FINAL_SURVIVAL: return "SUPERVIVENCIA FINAL"
		State.MATCH_RESULTS: return "RESULTADOS"
		_: return "VOLVIENDO AL MENÚ"


func _reset_systems() -> void:
	generator = null
	layout = {}
	survivors = null
	mutants = null
	environment = null
	relationships = null
	scoring = null
	infection = null
	mutant_stats = null
	crafting = null
	weapon_mods = null
	nav = null
	loot = null
	acoustics = null
	audio = null
	player = null
	player_link = null
	player_data = null
	_fps_weapon = ""
	_reserve_before_reload = 0
	sector_manager = null
	results = []
	_minute_accum = 0.0
	_timer_accum = 0.0
	_started = false
	elapsed = 0.0


## Libera la partida actual. No deja nodos ni estados vivos para la siguiente.
func cleanup() -> void:
	if world_root != null and is_instance_valid(world_root):
		world_root.process_mode = Node.PROCESS_MODE_DISABLED
		world_root.queue_free()
	world_root = null
	_reset_systems()


## Inicia una partida nueva. `seed_in` < 0 elige semilla aleatoria.
func start_match(duration: int = SurvivalConfig.DEFAULT_DURATION_MIN, seed_in: int = -1) -> bool:
	if not SurvivalConfig.is_valid_duration(duration):
		duration = SurvivalConfig.DEFAULT_DURATION_MIN
	if state != State.MAIN_MENU and state != State.MATCH_RESULTS:
		cleanup()
	_reset_systems()
	duration_minutes = duration
	time_left = float(duration * 60)
	final_time_left = SurvivalConfig.FINAL_PHASE_SECONDS
	NPCDecisionSystem.evaluations = 0
	_set_state(State.WORLD_GENERATION)

	# --- Generación del mundo (semilla guardada) ---
	generator = SurvivalWorldGenerator.new()
	layout = generator.generate(seed_in)
	seed_value = int(layout.seed)

	# --- Mundo reutilizado: sectores con carga perezosa ---
	world_root = Node3D.new()
	world_root.name = "MundoDeSupervivencia"
	add_child(world_root)

	# Jugador FPS existente como uno de los diez supervivientes.
	var player_script: GDScript = load(PLAYER_SCRIPT)
	player = player_script.new()
	player.name = "Jugador"
	var start_spawn: Vector3 = layout.survivor_spawns[0] if not layout.survivor_spawns.is_empty() else SectorConfig.center_of("pueblo") + Vector3(0, 0.05, 19)
	player.position = start_spawn + Vector3(0, 1.0, 0)
	world_root.add_child(player)

	sector_manager = SectorManager.new()
	sector_manager.name = "GestorDeSectores"
	world_root.add_child(sector_manager)
	sector_manager.setup(player)
	sector_manager.ensure_built(SectorConfig.first_id())
	sector_manager.update_sectors(player.global_position)

	# --- Entorno, relaciones y servicios de simulación ---
	environment = EnvironmentManager.new()
	environment.name = "EntornoDinamico"
	world_root.add_child(environment)
	environment.setup(seed_value + 3)
	environment.bind_environment(sector_manager.environment_root)
	for zone in layout.contamination:
		environment.add_contaminated_zone(String(zone.sector), zone.center, float(zone.radius), float(zone.level))

	relationships = RelationshipSystem.new()
	scoring = ScoringSystem.new()
	# Infección determinista por semilla (reproducible en pruebas y en red).
	infection = InfectionSystem.new(seed_value + 17)
	mutant_stats = MutantStats.new()
	crafting = CraftingSystem.new()
	weapon_mods = WeaponModSystem.new()
	nav = SurvivalNav.new()

	loot = LootRegistry.new()
	loot.name = "RecursosDelMundo"
	world_root.add_child(loot)
	loot.setup(self, generator, layout)

	acoustics = AcousticEventSystem.new()
	acoustics.name = "SistemaAcustico"
	world_root.add_child(acoustics)
	acoustics.setup(self)

	audio = AudioManager.new()
	audio.name = "GestorDeAudio"
	world_root.add_child(audio)
	audio.setup(self)

	mutants = MutantManager.new()
	mutants.name = "PoblacionMutante"
	world_root.add_child(mutants)
	mutants.setup(self, layout)

	# --- Supervivientes ---
	player_data = SurvivorManager.make_player_data()
	player_data.spawn_position = start_spawn
	survivors = SurvivorManager.new()
	survivors.setup(layout, self, player_data)
	player_link = SurvivalPlayerLink.new()
	player_link.name = "EnlaceDeSupervivencia"
	player.add_child(player_link)
	player_link.setup(player, player_data, self)
	player_link.notice.connect(func(t: String): notice.emit(t))
	_connect_weapon_bridge()

	# Colocar al jugador en un punto válido cuando el sector esté construido.
	_place_player_at_spawn.call_deferred(start_spawn)

	_set_state(State.MATCH_START)
	player_ready.emit(player_link)
	return true


## Pasa de preparación a partida activa.
func begin() -> void:
	if state != State.MATCH_START:
		return
	_started = true
	_set_state(State.ACTIVE_MATCH)
	notice.emit("¡PARTIDA INICIADA! DURACIÓN: %d MIN" % duration_minutes)


func _place_player_at_spawn(spawn: Vector3) -> void:
	var target = player
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var sector := nav.sector_at(spawn) if nav != null else SectorConfig.first_id()
	if sector_manager != null:
		sector_manager.ensure_built(sector)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# La partida pudo reiniciarse o cerrarse durante la espera.
	if target == null or not is_instance_valid(target) or player != target:
		return
	var fixed := spawn
	if generator != null:
		var space: PhysicsDirectSpaceState3D = target.get_world_3d().direct_space_state
		var validated := generator.validate_point(space, spawn)
		if validated != Vector3.INF:
			fixed = validated
		else:
			fixed = SectorConfig.center_of(sector) + Vector3(0, 0.2, 0)
	target.global_position = fixed
	if player_data != null:
		player_data.spawn_position = fixed


## Avance de la simulación. Se llama cada frame en juego y puede llamarse
## manualmente en pruebas para acelerar el temporizador.
func advance(delta: float) -> void:
	if not is_active():
		return
	elapsed += delta
	environment.tick(delta)
	acoustics.tick(delta)
	survivors.update(delta)
	mutants.update(delta, player.global_position if is_instance_valid(player) else Vector3.ZERO)
	loot.update_for(sector_manager.built_ids(), sector_manager.active_ids())
	_tick_infection(delta)

	# Puntos por supervivencia: un minuto completo de cada superviviente vivo.
	_minute_accum += delta
	if _minute_accum >= 60.0:
		_minute_accum = 0.0
		for s in survivors.alive():
			scoring.record((s as SurvivorData).id, "survive_minute", {"minutes": 1, "time": elapsed})

	if state == State.ACTIVE_MATCH:
		time_left = maxf(0.0, time_left - delta)
	else:
		final_time_left = maxf(0.0, final_time_left - delta)

	_timer_accum += delta
	if _timer_accum >= 0.25:
		_timer_accum = 0.0
		_emit_timer()
		_check_resolution()


func _emit_timer() -> void:
	timer_changed.emit(final_time_left if state == State.FINAL_SURVIVAL else time_left)


func _check_resolution() -> void:
	var alive := survivors.alive_count()
	survivors_changed.emit(alive)
	if alive <= 1:
		finish()
		return
	if state == State.ACTIVE_MATCH and time_left <= 0.0:
		if alive > 2:
			finish()
		else:
			_set_state(State.FINAL_SURVIVAL)
			notice.emit("FASE FINAL: %d SUPERVIVIENTES" % alive)
	elif state == State.FINAL_SURVIVAL and final_time_left <= 0.0:
		finish()


## Un superviviente (jugador o NPC) ha muerto.
func on_survivor_eliminated(data: SurvivorData) -> void:
	notice.emit("%s HA SIDO ELIMINADO" % data.name.to_upper())
	survivors_changed.emit(survivors.alive_count())
	if survivors.alive_count() <= 1 and is_active():
		finish()


# ---------------------------------------------------------------------------
# Puente arma FPS ↔ inventario de supervivencia (Etapa 19)
# ---------------------------------------------------------------------------

func _connect_weapon_bridge() -> void:
	if player == null or not is_instance_valid(player):
		return
	var ws: WeaponSystem = player.weapon_system
	if ws == null:
		return
	ws.shot_fired.connect(_on_fps_shot)
	ws.reload_started.connect(_on_fps_reload_started)
	ws.reload_finished.connect(_on_fps_reload_finished)
	player_link.inventory_changed.connect(sync_player_weapon)
	sync_player_weapon(true)


## El arma utilizable (y su munición) sale del inventario: sin arma equipada no
## hay arma, y las teclas 1-5 no regalan armas. `force` reaplica el estado.
func sync_player_weapon(force: bool = false) -> void:
	if player == null or not is_instance_valid(player) or player_data == null:
		return
	var ws: WeaponSystem = player.weapon_system
	if ws == null:
		return
	var equipped := String(player_data.inventory.equipped_weapon)
	var fps_id := String(SURVIVAL_TO_FPS_WEAPON.get(equipped, ""))
	if equipped == "" or fps_id == "":
		if _fps_weapon != "" or force:
			ws.set_armed(false)
			_fps_weapon = ""
		return
	if fps_id != _fps_weapon or force:
		ws.set_armed(true, fps_id)
		_fps_weapon = fps_id
	if not ws.is_reloading():
		var loaded := int(player_data.inventory.loaded_ammo.get(equipped, 0))
		var total := int(player_data.inventory.ammo_for(equipped))
		ws.sync_ammo(loaded, maxi(0, total - loaded))


## Cada disparo se refleja en el cargador del inventario.
func _on_fps_shot() -> void:
	var equipped := String(player_data.inventory.equipped_weapon) if player_data != null else ""
	if equipped == "" or player == null:
		return
	player_data.inventory.loaded_ammo[equipped] = int(player.weapon_system.get_ammo())


func _on_fps_reload_started(_duration: float) -> void:
	_reserve_before_reload = int(player.weapon_system.get_reserve()) if player != null else 0


## Al terminar la recarga, la munición transferida sale del inventario.
func _on_fps_reload_finished() -> void:
	var equipped := String(player_data.inventory.equipped_weapon) if player_data != null else ""
	if equipped == "" or player == null:
		return
	var ws: WeaponSystem = player.weapon_system
	var spent := _reserve_before_reload - int(ws.get_reserve())
	if spent > 0:
		var left := _consume_ammo_items(equipped, spent)
		if left < 0:
			# La caja de munición trae más balas de las gastadas: las sobrantes
			# vuelven a la reserva, nunca se pierden.
			ws.add_reserve(ws.get_weapon_id(), -left)
	player_data.inventory.loaded_ammo[equipped] = int(ws.get_ammo())


## Retira del inventario los objetos de munición gastados en una recarga.
## Devuelve las balas que faltan por cubrir (negativo = sobrantes).
func _consume_ammo_items(weapon_id: String, rounds: int) -> int:
	var inv := player_data.inventory
	var left := rounds
	for id in inv.slots.keys():
		if left <= 0:
			break
		var it := SurvivalItemDB.get_item(String(id))
		if String(it.get("ammo_for", "")) != weapon_id:
			continue
		var per := maxi(1, int(it.get("amount", 1)))
		while left > 0 and inv.has(String(id)):
			inv.remove(String(id), 1)
			left -= per
	return left


# ---------------------------------------------------------------------------
# Infección (Etapa 19)
# ---------------------------------------------------------------------------

func _tick_infection(delta: float) -> void:
	if infection == null or survivors == null:
		return
	_sync_infection_needs()
	for ev in infection.tick(delta):
		_on_transformation(ev)
	_sync_infection_needs()


## Refleja la etapa de infección en las necesidades (barras y avisos del HUD)
## solo al alza: el tratamiento es lo único que la baja (y puede curar la etapa).
func _sync_infection_needs() -> void:
	for s in survivors.all():
		var sd := s as SurvivorData
		if not infection.has(sd.id):
			continue
		var stage := infection.stage_of(sd.id)
		if stage <= InfectionSystem.Stage.HEALTHY or stage >= InfectionSystem.Stage.MUTANT:
			continue
		var floor_value: float = [0.0, 10.0, 30.0, 55.0, 80.0][stage]
		sd.needs.infection = maxf(sd.needs.infection, floor_value)


## Medicina consumida por un agente: si el efecto reduce la infección, también
## hace retroceder su etapa en el InfectionSystem (tratar antes de transformar).
func treat_infection(agent_id: String, effects: Dictionary) -> bool:
	var amount := float(effects.get("infection", 0.0))
	if amount >= 0.0 or infection == null:
		return false
	var strength := clampf(-amount / 40.0, 0.05, 1.0)
	var cured := infection.treat(agent_id, strength)
	var data := _data_by_id(agent_id)
	if data != null and cured:
		data.needs.infection = minf(data.needs.infection, 10.0)
	return cured


func _data_by_id(agent_id: String) -> SurvivorData:
	if survivors == null:
		return null
	for s in survivors.all():
		if String((s as SurvivorData).id) == agent_id:
			return s
	return null


## Un agente infectado ha completado la transformación: se convierte en mutante
## de la MISMA cadena (y ese mutante podrá infectar a otros). El jugador no se
## convierte en NPC jugable: queda eliminado.
func _on_transformation(ev: Dictionary) -> void:
	var agent_id := String(ev.agent)
	var chain := String(ev.chain)
	var source := String(ev.source)
	var generation := int(ev.generation)
	if mutant_stats != null and source != "":
		mutant_stats.record_transformation(source, agent_id, chain)
	var data := _data_by_id(agent_id)
	if data == null:
		return
	var pos := data.spawn_position
	if data.agent != null and is_instance_valid(data.agent):
		pos = (data.agent as Node3D).global_position
	var new_mutant: MutantEntity = null
	if not data.is_player and mutants != null:
		new_mutant = mutants.spawn_at(pos, "stalker", pos, 25.0, generation)
		if new_mutant != null:
			new_mutant.mutant_id = "mut_%s" % agent_id
			new_mutant.infection_chain = chain
			infection.register_mutant(new_mutant.mutant_id, chain, generation + 1)
	survivors.eliminate(data, "infección")
	notice.emit("%s SE HA TRANSFORMADO EN MUTANTE" % data.name.to_upper())


# ---------------------------------------------------------------------------
# Inventario interactivo (Etapa 19)
# ---------------------------------------------------------------------------

## Acciones disponibles para un objeto del inventario del jugador.
func inventory_actions(item_id: String) -> Array:
	if player_data == null:
		return []
	return InventoryActions.actions_for(item_id, player_data.inventory)


## Ejecuta una acción del inventario (usar, equipar, recargar, módulo, soltar).
func inventory_action(action: String, item_id: String) -> Dictionary:
	if player_data == null:
		return {"ok": false, "message": "sin jugador"}
	var ctx := {
		"needs": player_data.needs,
		"weapon_mods": weapon_mods,
		"infection": infection,
		"agent_id": player_data.id,
		"on_drop": func(id: String): _drop_to_world(id),
		"on_notice": func(text: String): notice.emit(text),
	}
	var result := InventoryActions.perform(action, item_id, player_data.inventory, ctx)
	if bool(result.ok) and player_link != null:
		player_link.inventory_changed.emit()
	return result


## Suelta un objeto al mundo como recogible real (no desaparece del inventario).
func _drop_to_world(item_id: String) -> void:
	if loot == null or player == null or not is_instance_valid(player):
		return
	loot.drop_item(item_id, player.global_position + Vector3(0, 0.4, -1.0), 1)


## Objetos cercanos que el jugador puede recoger desde el panel.
func near_items(radius: float = 6.0) -> Array:
	if loot == null or player == null or not is_instance_valid(player):
		return []
	return loot.loot_near(player.global_position, radius, false)


## Recoge un objeto cercano desde el panel de inventario.
func collect_item(pickup: SurvivalPickup) -> bool:
	if player_data == null or loot == null:
		return false
	var ok := loot.collect(pickup, player_data.inventory, player_data.id)
	if ok and player_link != null:
		player_link.inventory_changed.emit()
	return ok


## Clasificación de mutantes para la interfaz.
func mutant_leaderboard() -> Array:
	return mutant_stats.leaderboard() if mutant_stats != null else []


## Retira un módulo instalado del arma equipada y lo devuelve al inventario.
func remove_mod_for_player(slot: String) -> String:
	if player_data == null or weapon_mods == null:
		return ""
	var weapon := String(player_data.inventory.equipped_weapon)
	if weapon == "":
		return ""
	var removed := weapon_mods.remove_mod(weapon, slot, player_data.inventory)
	if removed != "" and player_link != null:
		player_link.inventory_changed.emit()
	return removed


func finish() -> void:
	if state == State.MATCH_RESULTS:
		return
	_started = false
	results = scoring.rank(survivors.all()) if scoring != null and survivors != null else []
	_set_state(State.MATCH_RESULTS)
	# Congela el mundo pero deja ver la escena de resultados.
	if world_root != null:
		world_root.process_mode = Node.PROCESS_MODE_DISABLED
	match_finished.emit(results)


## Vuelve al menú liberando la partida.
func return_to_menu() -> void:
	cleanup()
	_set_state(State.RETURN_TO_MENU)
	_set_state(State.MAIN_MENU)


## Reinicia con una partida totalmente nueva (duración y semilla opcionales).
func restart(duration: int = -1, seed_in: int = -1) -> bool:
	var d := duration if duration > 0 else duration_minutes
	cleanup()
	_set_state(State.MAIN_MENU)
	return start_match(d, seed_in)


func _set_state(new_state: int) -> void:
	state = new_state
	state_changed.emit(state)


func timer_text() -> String:
	var t := final_time_left if state == State.FINAL_SURVIVAL else time_left
	var m := int(t) / 60
	var s := int(t) % 60
	return "%02d:%02d" % [m, s]


## Fabricación para el jugador (la pide el HUD).
func craft_for_player(recipe_id: String) -> Dictionary:
	if player_link == null or not player_data.is_alive():
		return {"ok": false, "reason": "sin jugador"}
	var result := crafting.craft(recipe_id, player_data.inventory)
	if bool(result.ok):
		scoring.record(player_data.id, "craft", {"recipe": recipe_id, "item": result.output})
		notice.emit("FABRICADO: %s" % SurvivalItemDB.display_name(String(result.output)).to_upper())
		player_link.inventory_changed.emit()
	return result


## Aplica un componente al arma equipada del jugador.
func apply_mod_for_player(component_id: String) -> Dictionary:
	if player_link == null or player_data == null:
		return {"ok": false, "reason": "sin jugador"}
	var weapon := player_data.inventory.equipped_weapon
	if weapon == "":
		return {"ok": false, "reason": "sin arma equipada"}
	var result := weapon_mods.apply(weapon, component_id, player_data.inventory)
	if bool(result.ok):
		notice.emit("ARMA MODIFICADA: %s" % weapon_mods.describe(weapon).to_upper())
		player_link.inventory_changed.emit()
	return result


## Posición del jugador (o del primer agente vivo si el jugador murió).
func focus_position() -> Vector3:
	if player != null and is_instance_valid(player) and player_data != null and player_data.is_alive():
		return player.global_position
	var alive := survivors.alive() if survivors != null else []
	if not alive.is_empty():
		var sd := alive[0] as SurvivorData
		if sd.agent != null and is_instance_valid(sd.agent):
			return sd.agent.global_position
		return sd.spawn_position
	return Vector3.ZERO


## Punto de interés más cercano a `pos` dentro de `max_distance`.
## Devuelve {} si no hay ninguno cerca. Sirve para orientar la exploración
## (el HUD muestra nombre y distancia del edificio más próximo).
func nearest_poi(pos: Vector3, max_distance: float = 45.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_distance
	for id in layout.zones.keys():
		var pois: Array = (layout.zones[id] as Dictionary).get("pois", [])
		for poi in pois:
			var d := pos.distance_to(poi.center as Vector3)
			if d < best_d:
				best_d = d
				best = {"label": String(poi.label), "type": String(poi.type), "distance": d}
	return best


func alive_count() -> int:
	return survivors.alive_count() if survivors != null else 0


func total_survivors() -> int:
	return survivors.all().size() if survivors != null else 0
