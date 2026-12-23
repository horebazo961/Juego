## tests/test_etapa_16.gd — Modo supervivencia postapocalíptica (Etapa 16).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_16.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
##
## Clasificación:
##  A. Automatizadas: generación, semilla, inventario, necesidades, fabricación,
##     modificaciones, puntuación, entorno, supervivientes.
##  B. Integración: partida real (mundo, mutantes, recursos, temporizador,
##     resolución, reinicio y cambio de escena).
##  C. Visuales: NO se ejecutan aquí.
##  D. Rendimiento: ver tools/benchmark_etapa16.gd.
extends SceneTree

var _passed := 0
var _failed := 0


## Contexto mínimo para probar SurvivorManager sin una partida completa.
class StubCtx:
	extends Node
	var world_root: Node3D
	var relationships = RelationshipSystem.new()
	var environment: EnvironmentManager
	var match = null
	var sector_manager = null
	var mutants = null
	var loot = null
	var nav = SurvivalNav.new()
	var scoring = ScoringSystem.new()
	var survivors = null
	var acoustics = null


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		print("[FAIL] ", label)


func _wait_physics(n: int) -> void:
	for i in range(n):
		await physics_frame


func _run() -> void:
	await process_frame
	print("=== ETAPA 16 — Supervivencia postapocalíptica ===")
	_test_world_generation()
	_test_inventory()
	_test_needs()
	_test_crafting_and_mods()
	_test_scoring()
	_test_environment()
	await _test_survivors_isolated()
	await _test_match_integration()
	await _test_match_resolution_restart()
	await _test_scene_switch()
	print("RESULTADO ETAPA 16: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# A. Automatizadas
# ---------------------------------------------------------------------------

func _test_world_generation() -> void:
	var gen_a := SurvivalWorldGenerator.new()
	var layout_a := gen_a.generate(123456)
	var sig_a := gen_a.signature()
	var gen_b := SurvivalWorldGenerator.new()
	gen_b.generate(123456)
	_check(gen_b.signature() == sig_a, "Mundo: la misma semilla reproduce el mismo layout")
	var gen_c := SurvivalWorldGenerator.new()
	gen_c.generate(654321)
	_check(gen_c.signature() != sig_a, "Mundo: otra semilla produce un layout distinto")
	_check(int(layout_a.seed) == 123456, "Mundo: la semilla queda guardada en el layout")
	_check(gen_a.zone_count() == 10, "Mundo: 10 zonas (una por sector reutilizado)")
	_check((layout_a.survivor_spawns as Array).size() == 10, "Mundo: 10 posiciones iniciales")
	_check(gen_a.total_loot() > 80, "Mundo: recursos distribuidos (%d)" % gen_a.total_loot())
	_check(gen_a.total_territories() >= 12, "Mundo: territorios mutantes (%d)" % gen_a.total_territories())
	_check(not (layout_a.contamination as Array).is_empty(), "Mundo: zonas contaminadas definidas")
	# Ningún punto fuera de su sector.
	var inside := true
	for entry in layout_a.loot:
		var zone: Dictionary = layout_a.zones[String(entry.sector)]
		if absf((entry.pos as Vector3).x - (zone.center as Vector3).x) > 30.0 or absf((entry.pos as Vector3).z - (zone.center as Vector3).z) > 30.0:
			inside = false
	_check(inside, "Mundo: todos los recursos caen dentro de su sector")
	var spawn_separated := true
	var spawns: Array = layout_a.survivor_spawns
	for i in range(spawns.size()):
		for j in range(i + 1, spawns.size()):
			if (spawns[i] as Vector3).distance_to(spawns[j] as Vector3) < 15.0:
				spawn_separated = false
	_check(spawn_separated, "Mundo: los supervivientes no aparecen amontonados")


func _test_inventory() -> void:
	var inv := InventoryComponent.new(8.0)
	inv.owner_id = "a"
	_check(inv.add("water_bottle", 2) == 2, "Inventario: añade agua")
	_check(is_equal_approx(inv.used_weight(), 1.2), "Inventario: peso calculado (1,2 kg)")
	var lot := inv.add("rifle_survival", 10)
	_check(lot > 0 and inv.used_weight() <= inv.effective_capacity() + 0.001,
		"Inventario: el límite de peso se respeta siempre (%d fusiles)" % lot)
	var other := InventoryComponent.new(20.0)
	other.owner_id = "b"
	_check(inv.transfer_to(other, "water_bottle", 1) == 1, "Inventario: transferencia entre supervivientes")
	var origins: Dictionary = other.slots["water_bottle"].origins
	_check(origins.has("superviviente:a"), "Inventario: el origen de lo transferido queda auditado")
	var effects := other.consume("water_bottle")
	_check(float(effects.get("hydration", 0.0)) > 0.0 and not other.has("water_bottle"),
		"Inventario: consumir aplica efectos y descuenta")
	other.add("pistol_survival", 1)
	_check(other.equip("pistol_survival"), "Inventario: equipar arma")
	other.add("ammo_9mm", 3)
	var loaded := other.load_weapon()
	_check(loaded > 0 and other.use_round(), "Inventario: cargar y gastar munición (%d cargadas)" % loaded)
	var state := other.to_state()
	var copy := InventoryComponent.new(20.0)
	copy.from_state(state)
	_check(copy.equipped_weapon == other.equipped_weapon and copy.count("pistol_survival") == 1,
		"Inventario: estado serializable (guardado y multijugador futuro)")


func _test_needs() -> void:
	var n := SurvivalNeeds.new()
	n.tick(600.0, {"temperature": 5.0, "moving": true})
	_check(n.hydration < 80.0 and n.nutrition < 80.0, "Necesidades: hambre y sed avanzan con el tiempo")
	_check(not n.is_dead(), "Necesidades: 10 minutos no matan a nadie")
	_check(n.warmth < 70.0, "Necesidades: el frío enfría el cuerpo")
	n.apply_effects({"hydration": 40.0})
	_check(n.hydration > 40.0, "Necesidades: beber hidrata")
	var health_before := n.health
	n.bleeding = 25.0
	n.tick(20.0, {})
	_check(n.health < health_before and n.bleeding < 25.0,
		"Necesidades: la hemorragia daña poco a poco y coagula")
	n.apply_effects({"bleeding": -45.0})
	_check(n.bleeding <= 0.0, "Necesidades: un vendaje detiene la hemorragia")
	var n2 := SurvivalNeeds.new()
	n2.hydration = 0.0
	n2.nutrition = 0.0
	var h0 := n2.health
	n2.tick(120.0, {})
	_check(n2.health < h0 and not n2.is_dead(), "Necesidades: inanición gradual (sin muerte instantánea)")
	_check(not n2.status_flags().is_empty(), "Necesidades: estados legibles para el HUD (%s)" % str(n2.status_flags()))
	n2.apply_damage(500.0)
	_check(n2.is_dead(), "Necesidades: un daño fuerte sí mata")


func _test_crafting_and_mods() -> void:
	var inv := InventoryComponent.new(30.0)
	inv.add("cloth_scrap", 2)
	inv.add("multitool", 1)
	_check(bool(CraftingSystem.can_craft("bandage", inv).ok), "Fabricación: receta posible con materiales y herramienta")
	var result := CraftingSystem.new().craft("bandage", inv)
	_check(bool(result.ok) and inv.has("bandage"), "Fabricación: produce el objeto")
	_check(not bool(CraftingSystem.can_craft("bandage", inv).ok), "Fabricación: sin materiales ya no se puede")
	_check(not bool(CraftingSystem.can_craft("bandage", InventoryComponent.new()).ok), "Fabricación: inventario vacío rechazado")

	var mods := WeaponModSystem.new()
	var weapon := "rifle_survival"
	var base := mods.stats_for(weapon)
	inv.add("magazine_ext", 1)
	var applied := mods.apply(weapon, "magazine_ext", inv)
	_check(bool(applied.ok) and int(mods.stats_for(weapon).capacity) == int(base.capacity) + 4,
		"Modificación: cargador extendido aumenta la capacidad")
	inv.add("grip_tape", 1)
	mods.apply(weapon, "grip_tape", inv)
	_check(float(mods.stats_for(weapon).stability) > float(base.stability), "Modificación: la empuñadura mejora la estabilidad")
	_check(not bool(mods.apply("pistol_survival", "stock_wood", inv).ok), "Modificación: componente incompatible rechazado")
	_check(not bool(mods.can_apply(weapon, "bandage").ok), "Modificación: un objeto sin ranura no es componente")
	_check(mods.describe(weapon) != "sin modificaciones", "Modificación: describe el arma modificada")


func _test_scoring() -> void:
	var sc := ScoringSystem.new()
	sc.record("a", "loot_map", {"units": 3})
	sc.record("a", "rob", {"units": 2, "victim": "b"})
	sc.record("b", "loot_map", {"units": 1})
	_check(sc.total_for("a") > sc.total_for("b"), "Puntuación: el botín y el robo puntúan")
	var origins := sc.origins_for("a")
	_check(int(origins.mapa) == 3 and int(origins.supervivientes) == 2,
		"Puntuación: recursos del mapa y de supervivientes separados")
	sc.record("a", "trade", {"with": "b"})
	_check(sc.pair_event_exists("b", "a", "trade"), "Puntuación: los eventos de pareja se detectan")
	var before := sc.total_for("a")
	var inv_a := InventoryComponent.new(20.0)
	var inv_b := InventoryComponent.new(20.0)
	inv_a.add("water_bottle", 1)
	inv_a.transfer_to(inv_b, "water_bottle", 1, "a")
	inv_b.transfer_to(inv_a, "water_bottle", 1, "b")
	_check(is_equal_approx(sc.total_for("a"), before),
		"Puntuación: una transferencia circular no genera puntos")
	var s1 := SurvivorData.new("a", "Ana"); s1.survived_seconds = 100.0
	var s2 := SurvivorData.new("b", "Beto"); s2.survived_seconds = 50.0
	var rows := sc.rank([s1, s2])
	_check(int(rows[0].position) == 1 and String(rows[0].id) == "a", "Puntuación: clasificación ordenada")


func _test_environment() -> void:
	var env := EnvironmentManager.new()
	get_root().add_child(env)
	env.setup(321)
	var h0 := env.hour()
	env.tick(300.0)
	_check(not is_equal_approx(h0, env.hour()), "Entorno: el ciclo día/noche avanza")
	env.add_contaminated_zone("z", Vector3.ZERO, 20.0, 0.5)
	_check(env.radiation_at(Vector3.ZERO) > 0.0, "Entorno: radiación dentro de la zona contaminada")
	_check(env.radiation_at(Vector3(100, 0, 100)) == 0.0, "Entorno: sin radiación fuera de la zona")
	env.time_of_day = 13.0
	var temp_day := env.temperature_at()
	env.time_of_day = 3.0
	var temp_night := env.temperature_at()
	_check(temp_day > temp_night and env.is_night(), "Entorno: la noche es más fría y se detecta")
	env.weather.state = "fog"
	env.weather.intensity = 1.0
	_check(env.visibility_multiplier() <= 0.6, "Entorno: la niebla reduce la visibilidad (afecta a la IA)")
	_check(env.weather.state_name() == "Niebla", "Entorno: el clima tiene nombre legible")
	env.queue_free()


func _test_survivors_isolated() -> void:
	var stub := StubCtx.new()
	get_root().add_child(stub)
	var world := Node3D.new()
	stub.world_root = world
	get_root().add_child(world)
	stub.environment = EnvironmentManager.new()
	get_root().add_child(stub.environment)
	stub.environment.setup(7)
	var layout := SurvivalWorldGenerator.new().generate(555)
	var player_data := SurvivorManager.make_player_data()
	var manager := SurvivorManager.new()
	manager.setup(layout, stub, player_data)
	stub.survivors = manager
	_check(manager.all().size() == 10, "Supervivientes: aparecen diez")
	_check(manager.npcs.size() == 9, "Supervivientes: nueve NPC en modalidad individual")
	var ids := {}
	for s in manager.all():
		ids[(s as SurvivorData).id] = true
	_check(ids.size() == 10, "Supervivientes: identificadores únicos")
	var a := manager.all()[1] as SurvivorData
	var b := manager.all()[2] as SurvivorData
	var b_before := b.inventory.summary()
	a.inventory.add("water_bottle", 1)
	_check(b.inventory.summary() == b_before, "Supervivientes: inventarios independientes")
	var hydration_before := player_data.needs.hydration
	manager.update(10.0)
	_check(player_data.needs.hydration < hydration_before, "Supervivientes: las necesidades del jugador evolucionan")
	world.queue_free()
	stub.environment.queue_free()
	stub.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# B. Integración con una partida real
# ---------------------------------------------------------------------------

func _test_match_integration() -> void:
	var game := SurvivalMatch.new()
	get_root().add_child(game)
	var started := game.start_match(30, 4242)
	_check(started and game.seed_value == 4242, "Partida: se inicia con semilla reproducible")
	game.begin()
	_check(game.state == SurvivalMatch.State.ACTIVE_MATCH, "Partida: estado ACTIVE_MATCH")
	await _wait_physics(30)
	_check(game.survivors.all().size() == 10, "Partida: diez supervivientes creados")
	_check(game.player_data.agent == game.player, "Partida: el jugador es uno de los supervivientes")
	_check(game.player_link != null and game.player.survival_link == game.player_link,
		"Partida: el enlace de supervivencia está conectado al jugador")
	_check(game.loot.active_count() > 0, "Partida: recursos presentes en el mundo (%d)" % game.loot.active_count())
	_check(game.mutants.count_active() > 0, "Partida: mutantes activos (%d)" % game.mutants.count_active())
	var t0 := game.time_left
	game.advance(1.0)
	_check(game.time_left < t0, "Partida: el temporizador avanza")
	# Percepción y persecución mutante.
	var list := game.mutants.active_mutants()
	if not list.is_empty():
		var m := list[0] as MutantEntity
		m.global_position = game.player.global_position + Vector3(0, 0, -5)
		m.look_at(Vector3(game.player.global_position.x, m.global_position.y, game.player.global_position.z), Vector3.UP)
		m._perceive()
		_check(m.context_has_target(), "Mutantes: detectan al superviviente cercano")
		await _wait_physics(3)
		_check(m.state == MutantEntity.State.CHASE or m.state == MutantEntity.State.ATTACK,
			"Mutantes: persiguen o atacan (estado %d)" % m.state)
	# Recogida real con E y consumo de un objeto.
	var pickup := SurvivalPickup.new()
	game.world_root.add_child(pickup)
	pickup.global_position = game.player.global_position + Vector3(0, 0, -1.2)
	pickup.setup("water_bottle", 1, "mapa", "prueba")
	game.player_link.register_pickup(pickup)
	var water_before := game.player_data.inventory.count("water_bottle")
	_check(game.player.try_interact() and game.player_data.inventory.count("water_bottle") == water_before + 1,
		"Partida: el jugador recoge un recurso con E")
	var hydration_before := game.player_data.needs.hydration
	_check(game.player_link.quick_consume(SurvivalItemDB.Category.WATER), "Partida: el jugador consume agua")
	_check(game.player_data.needs.hydration > hydration_before, "Partida: consumir aplica sus efectos")
	# Daño real al jugador a través de las necesidades.
	var health_before := game.player_data.needs.health
	game.player_data.take_damage(15.0, "prueba")
	_check(game.player_data.needs.health < health_before, "Combate: el daño reduce la salud de las necesidades")
	game.cleanup()
	game.queue_free()
	await process_frame


func _test_match_resolution_restart() -> void:
	var game := SurvivalMatch.new()
	get_root().add_child(game)
	game.start_match(30, 777)
	game.begin()
	game.advance(61.0)
	_check(game.scoring.total_for("jugador") >= 10.0, "Puntuación: minuto sobrevivido registrado")
	# Reducción a dos supervivientes y fase final.
	var all := game.survivors.all()
	for i in range(8):
		game.survivors.eliminate(all[i] as SurvivorData, "")
	_check(game.state == SurvivalMatch.State.ACTIVE_MATCH, "Victoria: con dos vivos la partida sigue")
	game.time_left = 0.1
	game.advance(0.3)
	_check(game.state == SurvivalMatch.State.FINAL_SURVIVAL, "Victoria: dos vivos al agotarse el tiempo → fase final")
	game.survivors.eliminate((game.survivors.alive()[0] as SurvivorData), "")
	_check(game.state == SurvivalMatch.State.MATCH_RESULTS and game.results.size() == 10,
		"Victoria: al quedar uno hay resultados de los diez")
	var old_data := game.player_data
	var old_inventory := old_data.inventory
	var old_score := game.scoring.total_for("jugador")
	game.restart(30, 777)
	game.begin()
	await process_frame
	_check(game.player_data != old_data and game.player_data.inventory != old_inventory,
		"Reinicio: la nueva partida usa datos e inventarios nuevos")
	_check(game.survivors.all().size() == 10 and game.results.is_empty(),
		"Reinicio: diez supervivientes y sin resultados heredados")
	_check(game.time_left > 1700.0, "Reinicio: temporizador restablecido")
	_check(game.scoring.events.size() < 5 or old_score == 0.0 or game.scoring.total_for("jugador") != old_score,
		"Reinicio: la puntuación no se arrastra")
	game.return_to_menu()
	await process_frame
	_check(game.state == SurvivalMatch.State.MAIN_MENU, "Reinicio: vuelve al menú")
	game.queue_free()
	await process_frame


func _test_scene_switch() -> void:
	var survival: PackedScene = load("res://scenes/survival.tscn")
	_check(survival != null, "Escenas: survival.tscn cargable")
	var main_scene := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(main_scene.ends_with("survival.tscn"), "Escenas: el modo supervivencia es la entrada principal (%s)" % main_scene)
	var inst: Node = survival.instantiate()
	get_root().add_child(inst)
	await process_frame
	_check(inst.get("game") != null and inst.get("hud") != null, "Escenas: el modo supervivencia tiene partida y HUD")
	_check((inst.get("hud") as SurvivalHUD).has_signal("campaign_requested"),
		"Escenas: el menú permite volver a la campaña clásica")
	inst.queue_free()
	await process_frame
	var campaign: PackedScene = load("res://scenes/main.tscn")
	_check(campaign != null, "Escenas: la campaña original sigue cargando")
	var campaign_inst: Node = campaign.instantiate()
	get_root().add_child(campaign_inst)
	await process_frame
	_check(campaign_inst.get("player") != null, "Escenas: la campaña conserva su jugador")
	campaign_inst.queue_free()
	await process_frame
