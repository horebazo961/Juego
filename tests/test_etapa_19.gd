## tests/test_etapa_19.gd — Supervivencia avanzada, traición, infección e inventario.
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_19.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
##
## Clasificación:
##  A. Unitarias    → inicio vacío, estados de relación, infección, estadísticas de mutantes,
##                    contrato de red, roundtrip de estado.
##  B. Integración  → partida real: loot en el mundo, traición con respuesta de la IA,
##                    cadena de infección NPC → mutante → NPC, inventario interactivo,
##                    arma con modelo GLB real y estabilidad lógica, rendimiento.
##  C. Manuales     → sensación de juego y lectura del HUD; no se declaran aquí.
extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		print("[FAIL] ", label)


func _run() -> void:
	await process_frame
	print("=== ETAPA 19 — Supervivencia avanzada ===")
	_test_start_empty()
	_test_relationships()
	_test_infection_unit()
	_test_mutant_stats()
	_test_network_contract()
	_test_architecture_separation()
	await _test_match_integration()
	print("RESULTADO ETAPA 19: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# A. Inicio sin recursos
# ---------------------------------------------------------------------------

func _test_start_empty() -> void:
	var pd := SurvivorManager.make_player_data("Prueba")
	_check(pd.inventory.slots.is_empty(), "Inicio: el jugador empieza con el inventario vacío")
	_check(pd.inventory.equipped_weapon == "", "Inicio: sin arma equipada")
	_check(pd.inventory.loaded_ammo.is_empty(), "Inicio: sin munición cargada")


# ---------------------------------------------------------------------------
# A. Relaciones y traición
# ---------------------------------------------------------------------------

func _test_relationships() -> void:
	var rel := RelationshipSystem.new()
	rel.adjust_with_reason("a", "b", {"trust": 0.6}, "ayuda mutua")
	_check(rel.state_of("a", "b") == RelationshipSystem.RelationState.ALLIED,
		"Relaciones: confianza alta → ALIADO")
	_check(rel.reason_log("a", "b").size() == 1, "Relaciones: la causa del cambio queda registrada")
	rel.record_betrayal("b", "a")
	_check(rel.state_of("a", "b") == RelationshipSystem.RelationState.BETRAYED,
		"Relaciones: una traición pasa el estado a TRAICIONADO")
	_check(rel.reason_log("a", "b").any(func(r): return String(r.reason) == "traición"),
		"Relaciones: la traición registra su motivo")
	rel.adjust_with_reason("a", "b", {"hostility": 0.9, "trust": -0.5}, "te robó comida")
	var side := rel.directed("a", "b")
	_check(float(side.hostility) > 0.5 and float(side.trust) < 0.0, "Relaciones: aliado → enemigo con causa")
	rel.adjust_with_reason("c", "d", {"trust": -0.3}, "desconfianza")
	_check(rel.state_of("c", "d") == RelationshipSystem.RelationState.SUSPICIOUS,
		"Relaciones: desconfianza → SOSPECHOSO")
	# El estado es serializable (base para red/guardado).
	var copy := RelationshipSystem.new()
	copy.from_state(rel.to_state())
	_check(copy.state_of("a", "b") == rel.state_of("a", "b"), "Relaciones: estado serializable y recuperable")


# ---------------------------------------------------------------------------
# A. Infección (unitaria, determinista)
# ---------------------------------------------------------------------------

func _test_infection_unit() -> void:
	var inf := InfectionSystem.new(1234)
	inf.config.infection_chance = 1.0
	inf.register_mutant("m1", "cadena:uno")
	inf.register("v1")
	var res := inf.bite("m1", "v1")
	_check(bool(res.infected), "Infección: una mordida puede infectar (probabilidad 1)")
	_check(inf.stage_of("v1") == InfectionSystem.Stage.EXPOSED, "Infección: empieza EXPUESTO")
	_check(inf.chain_of("v1") == "cadena:uno", "Infección: la víctima hereda la cadena del mordedor")
	# Ciclo completo de etapas hasta la transformación.
	var transforms: Array = []
	for i in range(10):
		if not transforms.is_empty():
			break
		transforms = inf.tick(100.0)
	_check(transforms.size() == 1, "Infección: incubación → síntomas → transformación")
	_check(inf.stage_of("v1") == InfectionSystem.Stage.MUTANT, "Infección: termina en MUTANTE")
	# Repetir el tick no vuelve a emitir la misma transformación.
	_check(inf.tick(100.0).is_empty(), "Infección: una transformación se emite una sola vez")
	# Un agente ya infectado no se re-infecta (sin contagio duplicado).
	var res2 := inf.bite("m1", "v1")
	_check(not bool(res2.infected), "Infección: un infectado no se contagia dos veces")
	# Tratamiento antes de transformar cura.
	var inf2 := InfectionSystem.new(99)
	inf2.config.infection_chance = 1.0
	inf2.register_mutant("m2", "cadena:dos")
	inf2.register("v2")
	inf2.bite("m2", "v2")
	_check(inf2.treat("v2", 1.0), "Infección: el tratamiento cura antes de la transformación")
	_check(inf2.stage_of("v2") == InfectionSystem.Stage.HEALTHY, "Infección: tratado vuelve a SANO")
	# Registro de propagación con origen.
	_check(inf.propagation.size() >= 2, "Infección: registro de propagación con origen")
	var copy := InfectionSystem.new(1)
	copy.from_state(inf.to_state())
	_check(copy.stage_of("v1") == inf.stage_of("v1"), "Infección: estado serializable")


# ---------------------------------------------------------------------------
# A. Estadísticas de mutantes (eventos únicos)
# ---------------------------------------------------------------------------

func _test_mutant_stats() -> void:
	var ms := MutantStats.new()
	ms.record_bite("m1")
	ms.record_bite("m1")
	ms.record_infection("m1", "v1")
	_check(ms.record_transformation("m1", "v1", "cadena:uno"), "Mutantes: la primera transformación puntúa")
	_check(not ms.record_transformation("m1", "v1", "cadena:uno"),
		"Mutantes: la misma transformación no puntúa dos veces")
	_check(not ms.record_transformation("m2", "v1", "cadena:uno"),
		"Mutantes: otro mutante no repite la puntuación de la misma víctima")
	var before := ms.score_for("m1")
	ms.record_transformation("m1", "v2", "cadena:uno")
	_check(ms.score_for("m1") > before, "Mutantes: una conversión nueva sí suma")
	ms.record_bite("m2")
	var board := ms.leaderboard()
	_check(board.size() == 2 and String(board[0].mutant) == "m1", "Mutantes: clasificación ordenada por puntos")
	_check(int(board[0].position) == 1, "Mutantes: la tabla tiene posiciones")
	var copy := MutantStats.new()
	copy.from_state(ms.to_state())
	_check(is_equal_approx(copy.score_for("m1"), ms.score_for("m1")), "Mutantes: estado serializable")


# ---------------------------------------------------------------------------
# A. Contrato de red (preparación, no multijugador real)
# ---------------------------------------------------------------------------

func _test_network_contract() -> void:
	_check(NetworkContract.authority_for("inventory") == NetworkContract.Authority.SERVER,
		"Red: el inventario es autoridad del servidor")
	_check(NetworkContract.authority_for("infection") == NetworkContract.Authority.SERVER,
		"Red: la infección es autoridad del servidor")
	_check(NetworkContract.authority_for("position") == NetworkContract.Authority.CLIENT_PREDICTED,
		"Red: la posición se predice en el cliente")
	var client_msg := NetworkContract.envelope(NetworkContract.Message.COMMAND, "inventory", "p1", 10, {"add": "bandage"})
	var client_check := NetworkContract.validate(client_msg, false)
	_check(not bool(client_check.ok), "Red: se rechaza un comando de cliente sobre el inventario")
	var server_check := NetworkContract.validate(client_msg, true)
	_check(bool(server_check.ok), "Red: el servidor sí puede modificarlo")
	var bad := {"kind": NetworkContract.Message.EVENT}
	_check(not bool(NetworkContract.validate(bad, true).ok), "Red: un mensaje incompleto se rechaza")
	_check(NetworkContract.channel_for("position") == "unreliable_ordered",
		"Red: la posición usa canal no fiable ordenado")
	_check(NetworkContract.describe().size() == 9, "Red: reparto de autoridad documentado")


# ---------------------------------------------------------------------------
# A. Separación estado/representación y dependencias
# ---------------------------------------------------------------------------

func _test_architecture_separation() -> void:
	# El modelo de acciones no conoce nodos ni escena.
	var src := FileAccess.get_file_as_string("res://scripts/survival/inventory_actions.gd")
	_check(not src.contains("Node3D") and not src.contains("SurvivalMatch"),
		"Arquitectura: acciones de inventario sin dependencia de escena")
	# Infección y estadísticas son componentes puros.
	for path in ["res://scripts/survival/infection_system.gd", "res://scripts/survival/mutant_stats.gd"]:
		var text := FileAccess.get_file_as_string(path)
		_check(not text.contains("SurvivalMatch") and not text.contains("CharacterAdapter"),
			"Arquitectura: %s sin dependencias circulares" % path.get_file())
	# La visual del arma no guarda estadísticas de combate.
	var weapon_visual := WeaponVisual.new()
	_check(weapon_visual.get("stats") == null, "Arquitectura: la visual del arma no guarda estadísticas")
	weapon_visual.free()
	_check(WeaponModelDB.broken_paths().is_empty(), "Armas: todas las rutas de modelos existen")


# ---------------------------------------------------------------------------
# B. Integración en la partida real
# ---------------------------------------------------------------------------

func _test_match_integration() -> void:
	var game := SurvivalMatch.new()
	get_root().add_child(game)
	_check(game.start_match(30, 777), "Partida: se inicia")
	_check(game.player_data.inventory.slots.is_empty(), "Partida: el jugador empieza sin objetos")
	game.begin()
	for i in range(10):
		await physics_frame
	_check(game.loot.active_count() > 0, "Partida: hay recursos generados en el mundo (%d)" % game.loot.active_count())
	for i in range(5):
		await physics_frame

	_test_betrayal_in_match(game)
	_test_infection_chain(game)
	_test_treatment_in_match(game)
	_test_fps_weapon_bridge(game)
	await _test_inventory_in_match(game)
	await _test_weapons_in_match(game)
	await _test_performance(game)

	game.cleanup()
	game.queue_free()
	await process_frame


func _test_betrayal_in_match(game: SurvivalMatch) -> void:
	var npcs: Array = game.survivors.npc_nodes()
	if npcs.is_empty():
		_check(false, "Traición: hay NPC en la partida")
		return
	var npc: SurvivorNPC = npcs[0]
	var pid := String(game.player_data.id)
	if game.player_data.agent == null:
		game.player_data.agent = game.player
	npc.known_survivors[pid] = {"pos": game.player.global_position}
	npc.data.personality.aggression = 1.0
	npc.known_mutants.clear()
	npc.data.needs.health = 100.0
	npc.data.needs.nutrition = 80.0
	npc.data.needs.hydration = 80.0
	npc.data.needs.energy = 90.0
	npc.data.needs.sleep = 90.0
	game.relationships.adjust_with_reason(npc.data.id, pid, {"trust": 0.6}, "ayuda mutua")
	_check(game.relationships.state_of(npc.data.id, pid) == RelationshipSystem.RelationState.ALLIED,
		"Partida: NPC aliado del jugador")
	game.relationships.record_betrayal(pid, npc.data.id)
	game.relationships.adjust_with_reason(npc.data.id, pid, {"hostility": 0.6}, "intento de robo")
	_check(game.relationships.state_of(npc.data.id, pid) == RelationshipSystem.RelationState.BETRAYED,
		"Partida: el NPC pasa de aliado a traicionado")
	var action: Dictionary = npc.decision.evaluate(npc, game)
	_check(String(action.intent) == "atacar" or String(action.intent) == "romper",
		"Partida: la IA responde cambiando su objetivo (intención: %s)" % String(action.intent))


func _test_infection_chain(game: SurvivalMatch) -> void:
	var npcs: Array = game.survivors.npc_nodes()
	if npcs.size() < 2:
		_check(false, "Infección: hacen falta dos NPC")
		return
	game.infection.config.infection_chance = 1.0
	var npc1: SurvivorNPC = npcs[0]
	var npc2: SurvivorNPC = npcs[1]
	var id1 := String(npc1.data.id)
	var id2 := String(npc2.data.id)
	game.infection.register_mutant("mut_prueba", "cadena:prueba")
	var mutants_before := game.mutants.active_mutants().size()

	# Mordida → infección → transformación de NPC1.
	var bite: Dictionary = game.infection.bite("mut_prueba", id1)
	_check(bool(bite.infected), "Infección: la mordida infecta al NPC")
	var transforms := _force_transformations(game)
	_check(transforms.size() == 1, "Infección: el NPC se transforma")
	_check(npc1.data.eliminated, "Infección: el NPC infectado queda eliminado")
	_check(game.mutants.active_mutants().size() == mutants_before + 1, "Infección: nace un nuevo mutante")
	var newborn: MutantEntity = null
	for m in game.mutants.active_mutants():
		if String((m as MutantEntity).infection_chain) == "cadena:prueba":
			newborn = m
	_check(newborn != null, "Infección: el nuevo mutante hereda la cadena")

	# Transmisión secundaria: el nuevo mutante infecta al NPC2.
	if newborn != null:
		newborn._bite(id2)
		_check(game.infection.is_infected(id2), "Infección: transmisión secundaria del mutante al siguiente NPC")
		var transforms2 := _force_transformations(game)
		_check(transforms2.size() == 1, "Infección: el segundo NPC también se transforma")
		_check(String(game.infection.chain_of(id2)) == "cadena:prueba", "Infección: la cadena se conserva")
		var summary := game.mutant_stats.summary_for(String(newborn.mutant_id))
		_check(int(summary.conversions) >= 1, "Mutantes: la conversión se contabiliza una vez")
		_check(game.mutant_stats.already_counted("cadena:prueba", id2),
			"Mutantes: la víctima convertida no puede puntuar de nuevo")
		_check(game.mutant_leaderboard().size() >= 1, "Mutantes: hay clasificación consultable")


## El jugador puede ser mordido, la etapa se refleja en sus síntomas y la
## medicina la trata antes de la transformación.
func _test_treatment_in_match(game: SurvivalMatch) -> void:
	var pid := String(game.player_data.id)
	game.infection.config.infection_chance = 1.0
	game.infection.register_mutant("mut_jugador", "cadena:jugador")
	var bite: Dictionary = game.infection.bite("mut_jugador", pid)
	_check(bool(bite.infected), "Infección: el jugador puede ser mordido e infectado")
	game._tick_infection(100.0)
	_check(float(game.player_data.needs.infection) >= 30.0,
		"Infección: la etapa aparece como síntoma en las necesidades del jugador")
	game.player_data.inventory.add("antibiotics", 1, "mapa")
	var result := game.inventory_action("usar", "antibiotics")
	_check(bool(result.ok) and game.infection.stage_of(pid) == InfectionSystem.Stage.HEALTHY,
		"Infección: los antibióticos tratan y curan la infección antes de transformar")
	_check(float(game.player_data.needs.infection) <= 10.0,
		"Infección: el tratamiento reduce el síntoma en las necesidades")


## Fuerza el avance de la infección hasta la siguiente transformación y aplica
## el mismo manejador real de la partida.
func _force_transformations(game: SurvivalMatch) -> Array:
	var out: Array = []
	for i in range(12):
		var events := game.infection.tick(100.0)
		for ev in events:
			game._on_transformation(ev)
			out.append(ev)
		if not out.is_empty():
			break
	return out


## El sistema FPS de armas está gobernado por el inventario: sin arma equipada
## no se puede usar ninguna, y la munición sale del inventario.
func _test_fps_weapon_bridge(game: SurvivalMatch) -> void:
	var ws: WeaponSystem = game.player.weapon_system if game.player != null else null
	_check(ws != null, "Armas FPS: el jugador tiene el sistema de armas")
	if ws == null:
		return
	_check(not ws._enabled, "Armas FPS: sin arma en el inventario el jugador no empieza armado")
	_check(ws._available.is_empty(), "Armas FPS: no hay armas disponibles de regalo")
	var inv := game.player_data.inventory
	inv.add("rifle_survival", 1, "mapa")
	inv.equip("rifle_survival")
	game.sync_player_weapon(true)
	_check(ws._enabled and ws.get_weapon_id() == "kar98k",
		"Armas FPS: equipar el fusil habilita el arma correspondiente")
	_check(not ws.select_weapon(1), "Armas FPS: las teclas de arma no dan armas que no tienes")
	inv.loaded_ammo["rifle_survival"] = 5
	game.sync_player_weapon(true)
	var before := ws.get_ammo()
	ws.try_fire()
	_check(ws.get_ammo() == before - 1 and int(inv.loaded_ammo["rifle_survival"]) == before - 1,
		"Armas FPS: el disparo descuenta del inventario")
	inv.add("ammo_rifle", 2, "mapa")
	game.sync_player_weapon()
	ws.start_reload()
	ws._finish_reload()
	_check(int(inv.loaded_ammo["rifle_survival"]) == ws.get_ammo(),
		"Armas FPS: la recarga se refleja en el inventario")
	game.inventory_action("desequipar", "rifle_survival")
	_check(not ws._enabled, "Armas FPS: al desequipar el sistema queda desarmado")


func _test_inventory_in_match(game: SurvivalMatch) -> void:
	var inv := game.player_data.inventory
	inv.add("canned_food", 1, "mapa")
	var nutrition_before := float(game.player_data.needs.nutrition)
	var result := game.inventory_action("usar", "canned_food")
	_check(bool(result.ok) and not inv.has("canned_food"), "Inventario: consumir un objeto")
	_check(float(game.player_data.needs.nutrition) > nutrition_before, "Inventario: el consumo aplica sus efectos")
	inv.add("rifle_survival", 1, "mapa")
	inv.add("ammo_rifle", 2, "mapa")
	inv.add("scope_old", 1, "mapa")
	result = game.inventory_action("equipar", "rifle_survival")
	_check(bool(result.ok) and inv.equipped_weapon == "rifle_survival", "Inventario: equipar un arma")
	inv.loaded_ammo["rifle_survival"] = 0
	result = game.inventory_action("recargar", "rifle_survival")
	_check(bool(result.ok) and int(inv.loaded_ammo.get("rifle_survival", 0)) > 0, "Inventario: recargar")
	result = game.inventory_action("modificar", "scope_old")
	_check(bool(result.ok) and game.weapon_mods.mods_of("rifle_survival").has("scope"),
		"Inventario: instalar un módulo (mejorar el arma)")
	result = game.inventory_action("desequipar", "rifle_survival")
	_check(bool(result.ok) and inv.equipped_weapon == "", "Inventario: desequipar")
	inv.add("water_bottle", 1, "mapa")
	result = game.inventory_action("soltar", "water_bottle")
	_check(bool(result.ok) and not inv.has("water_bottle") and game.loot.dropped_count() >= 1,
		"Inventario: soltar devuelve el objeto al mundo")
	# Fabricación con herramienta y materiales reales.
	inv.add("cloth_scrap", 2, "mapa")
	inv.add("multitool", 1, "mapa")
	result = game.craft_for_player("bandage")
	_check(bool(result.get("ok", false)) and inv.has("bandage"), "Inventario: fabricar un objeto")
	# Objetos cercanos: el panel puede listarlos.
	_check(game.near_items() is Array, "Inventario: lista de objetos cercanos disponible")
	await physics_frame


func _test_weapons_in_match(game: SurvivalMatch) -> void:
	var inv := game.player_data.inventory
	if not inv.has("rifle_survival"):
		inv.add("rifle_survival", 1, "mapa")
	inv.equip("rifle_survival")
	var stats_before: Dictionary = game.weapon_mods.stats_for("rifle_survival").duplicate()
	var body: PlayerBody = game.player.body if game.player != null else null
	_check(body != null and body.weapon_visual != null, "Armas: el cuerpo del jugador tiene visual de arma")
	if body != null and body.weapon_visual != null:
		body.refresh_weapon_visual("rifle_survival")
		_check(body.weapon_visual.has_real_model(), "Armas: el GLB del arma se carga de verdad")
		_check(bool(body.weapon_visual.swap_model("res://assets/weapons/survivor_rifle.glb")),
			"Armas: se puede sustituir el modelo visible")
	var stats_after: Dictionary = game.weapon_mods.stats_for("rifle_survival")
	_check(stats_before == stats_after, "Armas: cambiar el modelo no altera las estadísticas de disparo")
	# Disparo y cambio de arma con la lógica existente.
	inv.add("ammo_rifle", 2, "mapa")
	inv.load_weapon()
	var loaded := int(inv.loaded_ammo.get("rifle_survival", 0))
	_check(loaded > 0 and inv.use_round(), "Armas: cargar y disparar consume munición")
	_check(int(inv.loaded_ammo.get("rifle_survival", 0)) == loaded - 1, "Armas: el disparo descuenta una bala")
	inv.add("pistol_survival", 1, "mapa")
	_check(inv.equip("pistol_survival") and inv.equipped_weapon == "pistol_survival",
		"Armas: cambiar de arma")
	_check(not WeaponModelDB.has_model("pistol_survival"),
		"Armas: las armas sin modelo usan representación procedural (sin rutas rotas)")
	await physics_frame


func _test_performance(game: SurvivalMatch) -> void:
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	print("[INFO] partida con sistemas nuevos: %.2f ms/frame; %d NPC vivos, %d mutantes" % [
		ms, game.survivors.alive_count(), game.mutants.active_mutants().size()])
	_check(ms < 16.0, "Rendimiento: menos de 16 ms/frame (%.2f ms)" % ms)
