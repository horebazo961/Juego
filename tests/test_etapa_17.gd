## tests/test_etapa_17.gd — Mundo abierto, IA autónoma y audio (Etapa 17).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_17.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
##
## Clasificación:
##  A. Unitarias   → generación contextual, navegación, relaciones, necesidades,
##                   inventario, audio procedural, acústica pura, serialización.
##  B. Integración → partida real: supervivientes, percepción visual/acústica,
##                   reacciones a sonidos, combate, huida, alianzas, audio,
##                   pausa, rendimiento.
##  C. Escena      → survival.tscn y campaña clásica.
##  D. Manuales    → las que dependen de ver la pantalla o del ratón/teclado no
##                   se declaran aquí como superadas.
extends SceneTree

var _passed := 0
var _failed := 0
var _game: SurvivalMatch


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


func _wait_process(n: int) -> void:
	for i in range(n):
		await process_frame


func _run() -> void:
	await process_frame
	print("=== ETAPA 17 — Mundo abierto, IA autónoma y audio ===")
	_test_world_generation()
	_test_contextual_loot()
	_test_navigation()
	_test_relationships()
	_test_needs_and_inventory()
	_test_sfx_layers()
	await _test_acoustics_unit()
	_test_serialization()
	await _test_match_integration()
	await _test_victory_paths()
	await _test_scene_and_pause()
	print("RESULTADO ETAPA 17: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# A. Unitarias
# ---------------------------------------------------------------------------

func _test_world_generation() -> void:
	var gen_a := SurvivalWorldGenerator.new()
	var layout_a := gen_a.generate(987654)
	var sig_a := gen_a.signature()
	var gen_b := SurvivalWorldGenerator.new()
	gen_b.generate(987654)
	_check(gen_b.signature() == sig_a, "Mundo: misma semilla → mismo layout")
	gen_b.generate(123)
	_check(gen_b.signature() != sig_a, "Mundo: otra semilla → otro layout")
	_check(int(layout_a.seed) == 987654, "Mundo: semilla guardada")
	_check(gen_a.zone_count() == 10, "Mundo: 10 zonas")
	_check(gen_a.total_loot() > 100, "Mundo: recursos distribuidos (%d)" % gen_a.total_loot())
	var all_have_pois := true
	var poi_count := 0
	for id in layout_a.zones.keys():
		var pois: Array = layout_a.zones[id].get("pois", [])
		poi_count += pois.size()
		if pois.is_empty():
			all_have_pois = false
	_check(all_have_pois and poi_count >= 20, "Mundo: cada zona tiene POIs contextuales (%d)" % poi_count)
	var inside := true
	for entry in layout_a.loot:
		var zone: Dictionary = layout_a.zones[String(entry.sector)]
		if absf((entry.pos as Vector3).x - (zone.center as Vector3).x) > 30.0 \
				or absf((entry.pos as Vector3).z - (zone.center as Vector3).z) > 30.0:
			inside = false
	_check(inside, "Mundo: ningún recurso fuera de su sector")


func _test_contextual_loot() -> void:
	var gen := SurvivalWorldGenerator.new()
	var layout := gen.generate(4321)
	# Cada objeto de un POI pertenece exactamente a la tabla de ese POI.
	var coherent := true
	var by_poi: Dictionary = {}
	for entry in layout.loot:
		var poi := String(entry.poi)
		if poi == "calle":
			continue
		if not by_poi.has(poi):
			by_poi[poi] = []
		by_poi[poi].append(String(entry.item))
		if not SurvivalWorldGenerator.poi_pool(poi).has(String(entry.item)):
			coherent = false
	_check(coherent, "Loot contextual: cada objeto sale de la tabla de su POI")
	# Hospital: solo botín sanitario; armería: armas/munición; gasolinera: combustible.
	var hospital_ok := true
	for item in by_poi.get("hospital", []):
		if not ["bandage", "antibiotics", "painkillers", "radiation_pills", "disinfectant", "splint", "cloth_scrap", "water_bottle"].has(item):
			hospital_ok = false
	_check(hospital_ok and by_poi.has("hospital"), "Loot contextual: el hospital no suelta munición de fusil")
	var armory_ok := true
	for item in by_poi.get("armory", []):
		var cat := int(SurvivalItemDB.get_item(item).get("cat", -1))
		if not [SurvivalItemDB.Category.WEAPON, SurvivalItemDB.Category.AMMO,
				SurvivalItemDB.Category.PROTECTION, SurvivalItemDB.Category.TOOLS].has(cat):
			armory_ok = false
	_check(armory_ok and by_poi.has("armory"), "Loot contextual: la armería da armas, munición y protección")
	var fuel_found := false
	for item in by_poi.get("gas_station", []):
		if item == "fuel_can":
			fuel_found = true
	_check(fuel_found, "Loot contextual: la gasolinera puede dar combustible")
	_check(SurvivalWorldGenerator.poi_label("hospital") == "Hospital", "Loot contextual: etiqueta legible del POI")


func _test_navigation() -> void:
	var nav := SurvivalNav.new()
	_check(nav.sector_at(Vector3(0, 0, 0)) == "pueblo", "Navegación: sector identificado por posición")
	var path := nav.path_sectors("pueblo", "bosque")
	_check(path.size() >= 3 and String(path[0]) == "pueblo" and String(path[-1]) == "bosque",
		"Navegación: camino BFS por sectores enlazados (%d)" % path.size())
	var points := nav.waypoints(Vector3(0, 0, 0), SectorConfig.center_of("bosque"))
	_check(points.size() >= 2 and (points[-1] as Vector3).distance_to(SectorConfig.center_of("bosque")) < 0.01,
		"Navegación: los waypoints terminan en el destino")
	_check((points[0] as Vector3).distance_to(Vector3(0, 0, 0).lerp(SectorConfig.center_of("residencial"), 0.5) + Vector3(0, 0.05, 0)) < 0.01,
		"Navegación: el primer waypoint es el borde del siguiente sector")


func _test_relationships() -> void:
	var rel := RelationshipSystem.new()
	rel.record_attack("a", "b")
	var victim_view := rel.directed("b", "a")
	_check(float(victim_view.hostility) > 0.0 and float(victim_view.trust) < 0.2,
		"Relaciones: la víctima recuerda la agresión")
	_check(int(victim_view.attacks) == 1, "Relaciones: historial de agresiones")
	var trust_before_help := float(rel.directed("b", "a").trust)
	rel.record_help("a", "b")
	_check(float(rel.directed("b", "a").trust) > trust_before_help,
		"Relaciones: recibir ayuda aumenta la confianza")
	var before := float(rel.directed("a", "b").trust)
	rel.record_trade("a", "b")
	_check(float(rel.directed("a", "b").trust) > before, "Relaciones: intercambiar mejora la confianza")
	_check(not rel.is_hostile("a", "b"), "Relaciones: hostilidad solo con umbral y confianza negativa")


func _test_needs_and_inventory() -> void:
	var needs := SurvivalNeeds.new()
	needs.tick(300.0, {"temperature": 2.0, "moving": true})
	_check(needs.hydration < 80.0 and needs.nutrition < 80.0, "Necesidades: hambre y sed progresan")
	_check(needs.warmth < 70.0, "Necesidades: el frío baja la temperatura corporal")
	needs.apply_effects({"hydration": 30.0, "nutrition": 20.0})
	_check(needs.hydration > 30.0, "Necesidades: comer y beber recupera")
	needs.bleeding = 20.0
	var hp := needs.health
	needs.tick(10.0, {})
	_check(needs.health < hp, "Necesidades: hemorragia daña gradualmente")
	var inv := InventoryComponent.new(6.0)
	inv.owner_id = "a"
	_check(inv.add("water_bottle", 3) == 3, "Inventario: añade objetos")
	_check(inv.add("rifle_survival", 10) >= 1 and inv.used_weight() <= inv.effective_capacity() + 0.001,
		"Inventario: respeta el límite de peso")
	var other := InventoryComponent.new(20.0)
	other.owner_id = "b"
	inv.transfer_to(other, "water_bottle", 1)
	_check((other.slots["water_bottle"].origins as Dictionary).has("superviviente:a"),
		"Inventario: origen auditado en la transferencia")


func _test_sfx_layers() -> void:
	var metal := SFX.footstep_material("metal")
	var grass := SFX.footstep_material("grass")
	_check(metal != null and grass != null and metal != grass, "Audio: pasos distintos por material")
	_check(metal.data.size() > 500 and grass.data.size() > 500, "Audio: los pasos tienen muestras reales")
	var rain := SFX.ambient_layer("rain")
	var forest := SFX.ambient_layer("forest")
	_check(rain != null and forest != null and rain != forest, "Audio: capas ambientales distintas")
	_check(rain.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Audio: el ambiente es un bucle sin cortes")
	var thunder := SFX.ambient_layer("thunder")
	_check(thunder.loop_mode != AudioStreamWAV.LOOP_FORWARD, "Audio: el trueno no se repite en bucle")
	var outdoor := SFX.gunshot("kar98k", false)
	var indoor := SFX.gunshot("kar98k", true)
	_check(outdoor != indoor and outdoor.data != indoor.data, "Audio: disparo interior ≠ exterior")
	_check(SFX.gunshot("kar98k", false).data == outdoor.data, "Audio: los sonidos se cachean (no se resintetizan)")


func _test_acoustics_unit() -> void:
	var host := Node3D.new()
	get_root().add_child(host)
	var acoustics := AcousticEventSystem.new()
	host.add_child(acoustics)
	acoustics.setup(null)
	var event := acoustics.emit_event("gunshot", Vector3.ZERO, 1.0, "prueba")
	_check(float(event.radius) > 30.0, "Acústica: radio estimado del disparo")
	var near := acoustics.audible_to(Vector3(0, 0, 10), event)
	var far := acoustics.audible_to(Vector3(0, 0, 100), event)
	_check(near > 0.5 and far == 0.0, "Acústica: más audible cerca que lejos (%.2f / %.2f)" % [near, far])
	# Un muro entre oyente y fuente reduce la audibilidad.
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 10, 1)
	col.shape = box
	wall.add_child(col)
	wall.position = Vector3(0, 5, 5)
	host.add_child(wall)
	await _wait_physics(2)
	var occluded := acoustics.audible_to(Vector3(0, 0, 10), event)
	_check(occluded < near, "Acústica: un muro interpuesto reduce la audibilidad (%.2f < %.2f)" % [occluded, near])
	acoustics.tick(30.0)
	_check(acoustics.recent(3.0).is_empty(), "Acústica: los eventos caducan de la memoria")
	host.queue_free()
	await process_frame


func _test_serialization() -> void:
	var inv := InventoryComponent.new(10.0)
	inv.add("bandage", 2, "mapa")
	var copy := InventoryComponent.new(1.0)
	copy.from_state(inv.to_state())
	_check(copy.count("bandage") == 2, "Guardado: inventario serializado")
	var needs := SurvivalNeeds.new()
	needs.health = 42.0
	var needs_copy := SurvivalNeeds.new()
	needs_copy.from_state(needs.to_state())
	_check(is_equal_approx(needs_copy.health, 42.0), "Guardado: necesidades serializadas")
	var env := EnvironmentManager.new()
	get_root().add_child(env)
	env.setup(5)
	env.add_contaminated_zone("z", Vector3.ZERO, 10, 0.4)
	var env_copy := EnvironmentManager.new()
	get_root().add_child(env_copy)
	env_copy.setup(5)
	env_copy.from_state(env.to_state())
	_check(env_copy.contaminated_zones.size() == 1 and is_equal_approx(env_copy.hour(), env.hour()),
		"Guardado: entorno serializado")
	env.queue_free()
	env_copy.queue_free()


# ---------------------------------------------------------------------------
# B. Integración con una partida real
# ---------------------------------------------------------------------------

func _test_match_integration() -> void:
	_game = SurvivalMatch.new()
	get_root().add_child(_game)
	_check(_game.start_match(30, 24680), "Partida: se inicia")
	_game.begin()
	await _wait_physics(30)
	_check(_game.survivors.all().size() == 10, "Partida: diez supervivientes")
	_check(_game.survivors.npcs.size() == 9, "Partida: nueve NPC")
	_check(_game.acoustics != null, "Partida: sistema acústico activo")
	_check(_game.audio != null and _game.audio.layers.size() == 5, "Audio: cinco capas ambientales creadas")

	# Audio espacial y material de suelo.
	var voice = _game.audio.play_at("thunder", _game.focus_position() + Vector3(0, 20, 0), -10.0)
	_check(voice != null and _game.audio.active_voices() >= 1, "Audio: se reproduce una voz 3D")
	var material: String = _game.audio.surface_material(_game.focus_position())
	_check(["concrete", "dirt", "grass", "metal", "wood", "water"].has(material),
		"Audio: material de suelo reconocido (%s)" % material)
	_game.audio.play_weapon_shot("kar98k", _game.focus_position(), false)
	_check(_game.audio.active_voices() >= 1, "Audio: disparo espacializado")

	# Percepción acústica real: disparo cerca de un NPC.
	var npc: SurvivorNPC = _game.survivors.npc_nodes()[0]
	npc.set_tier(1)
	npc.global_position = _game.player.global_position + Vector3(6, 0, 0)
	npc.heard_events.clear()
	_game.acoustics.emit_event("gunshot", npc.global_position + Vector3(8, 0, 0), 1.0, "prueba")
	_check(not npc.heard_events.is_empty(), "IA acústica: el NPC percibe un disparo cercano")
	if not npc.heard_events.is_empty():
		var heard: Dictionary = npc.heard_events[-1]
		_check(not bool(heard.exact) or (heard.pos as Vector3).distance_to(npc.global_position + Vector3(8, 0, 0)) < 2.5,
			"IA acústica: la posición es aproximada, no un dato exacto gratuito")

	# Reacciones distintas según personalidad (utilidad explicable).
	npc.data.needs.health = 100.0
	npc.data.needs.nutrition = 100.0
	npc.data.needs.hydration = 100.0
	npc.data.personality.curiosity = 1.0
	npc.data.personality.caution = 0.0
	npc.data.personality.greed = 0.0
	npc.known_mutants.clear()
	npc.known_survivors.clear()
	npc.known_loot.clear()
	var action := NPCDecisionSystem.new().evaluate(npc, _game)
	_check(String(action.kind) == "investigate_sound", "IA acústica: un curioso investiga el ruido (%s)" % action.kind)
	npc.data.personality.curiosity = 0.0
	npc.data.personality.caution = 1.0
	npc.data.needs.health = 25.0
	npc.data.needs.fear = 100.0
	action = NPCDecisionSystem.new().evaluate(npc, _game)
	_check(String(action.kind) in ["hide", "flee_noise"], "IA acústica: un herido y miedoso se esconde o huye (%s)" % action.kind)
	npc.data.personality.caution = 0.0
	npc.data.personality.greed = 1.0
	npc.data.needs.health = 100.0
	npc.data.needs.fear = 0.0
	npc.heard_events.clear()
	_game.acoustics.emit_event("gunshot", npc.global_position + Vector3(5, 0, 0), 1.0, "prueba")
	action = NPCDecisionSystem.new().evaluate(npc, _game)
	_check(String(action.kind) == "exploit_noise", "IA acústica: un codicioso aprovecha el ruido (%s)" % action.kind)

	# Percepción visual real NPC → jugador.
	npc.global_position = _game.player.global_position + Vector3(0, 0, -5)
	npc.known_survivors.clear()
	npc._perceive()
	_check(npc.known_survivors.has("jugador"), "IA visual: el NPC ve al jugador a 5 m con línea de visión")

	# Combate NPC ↔ mutante.
	var mutant: MutantEntity = _game.mutants.spawn_at(npc.global_position + Vector3(3, 0, 0), "runner")
	await _wait_physics(2)
	var mh := mutant.health
	npc.data.inventory.equipped_weapon = "rifle_survival"
	npc.data.inventory.loaded_ammo["rifle_survival"] = 5
	npc._attack_cd = 0.0
	var voices_before := _game.audio.active_voices()
	npc._shoot_mutant(mutant)
	_check(mutant.health < mh or mutant.is_dead(), "Combate: el NPC dispara y daña al mutante")
	_check(_game.audio.active_voices() > voices_before, "Audio: el disparo del NPC suena en el mundo 3D")
	# El mutante ataca al NPC.
	mutant.target_agent = npc
	mutant._attack_cd = 0.0
	var npc_hp := npc.data.needs.health
	voices_before = _game.audio.active_voices()
	mutant._try_attack()
	_check(npc.data.needs.health < npc_hp, "Combate: el mutante daña al NPC")
	_check(_game.audio.active_voices() > voices_before, "Audio: el rugido del mutante suena en el mundo 3D")

	# Los POIs generados se localizan desde la posición del jugador (HUD de exploración).
	var poi_zone: String = String(_game.layout.zones.keys()[0])
	var poi0: Dictionary = (_game.layout.zones[poi_zone].pois as Array)[0]
	var near_poi := _game.nearest_poi(poi0.center as Vector3, 1.0)
	_check(not near_poi.is_empty() and float(near_poi.distance) < 0.01,
		"Mundo: el POI más cercano se localiza por su centro (%s)" % near_poi.get("label", "?"))
	_check(_game.nearest_poi(Vector3(99999, 0, 99999), 5.0).is_empty(),
		"Mundo: sin POI cerca no se inventa una etiqueta")

	# Alianzas temporales entre supervivientes.
	var npc_b: SurvivorNPC = _game.survivors.npc_nodes()[1]
	npc.data.ally_id = ""
	npc_b.data.ally_id = ""
	npc._do_social(npc_b.data, "aliarse")
	_check(npc.data.ally_id == npc_b.data.id and npc_b.data.ally_id == npc.data.id,
		"Relaciones: dos NPC forman una alianza temporal")
	npc._do_social(npc_b.data, "romper")
	_check(npc.data.ally_id == "" and npc_b.data.ally_id == "", "Relaciones: la alianza se rompe")

	# Rendimiento de la partida en curso.
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	print("[INFO] partida real: %.2f ms/frame; %d supervivientes, %d mutantes, %d recursos" % [
		ms, _game.alive_count(), _game.mutants.count_active(), _game.loot.active_count()])
	_check(ms < 16.0, "Rendimiento: menos de 16 ms/frame de simulación (%.2f ms)" % ms)

	_game.cleanup()
	_game.queue_free()
	_game = null
	await process_frame


# ---------------------------------------------------------------------------
# Victoria y derrota
# ---------------------------------------------------------------------------

func _test_victory_paths() -> void:
	# 1) Se agota el tiempo con más de dos vivos → clasificación.
	var g1 := SurvivalMatch.new()
	get_root().add_child(g1)
	g1.start_match(30, 111)
	g1.begin()
	g1.time_left = 0.1
	g1.advance(0.3)
	_check(g1.state == SurvivalMatch.State.MATCH_RESULTS and g1.results.size() == 10,
		"Victoria: al agotarse el tiempo con 10 vivos se resuelve por puntuación")
	_check(String(g1.results[0].id) != "", "Victoria: hay un ganador por clasificación")
	g1.queue_free()
	await process_frame

	# 2) Quedan dos → fase final; al morir uno → ganador único.
	var g2 := SurvivalMatch.new()
	get_root().add_child(g2)
	g2.start_match(30, 222)
	g2.begin()
	var all := g2.survivors.all()
	for i in range(8):
		g2.survivors.eliminate(all[i] as SurvivorData, "")
	g2.time_left = 0.1
	g2.advance(0.3)
	_check(g2.state == SurvivalMatch.State.FINAL_SURVIVAL, "Victoria: dos vivos al agotarse el tiempo → fase final")
	g2.survivors.eliminate((g2.survivors.alive()[0] as SurvivorData), "")
	_check(g2.state == SurvivalMatch.State.MATCH_RESULTS, "Victoria: al quedar uno termina la fase final")
	g2.queue_free()
	await process_frame

	# 3) Un único superviviente antes del límite → victoria inmediata.
	var g3 := SurvivalMatch.new()
	get_root().add_child(g3)
	g3.start_match(30, 333)
	g3.begin()
	var all3 := g3.survivors.all()
	for i in range(9):
		g3.survivors.eliminate(all3[i] as SurvivorData, "")
	_check(g3.state == SurvivalMatch.State.MATCH_RESULTS, "Victoria: con un solo superviviente gana inmediatamente")
	g3.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# C. Escena, pausa y menús
# ---------------------------------------------------------------------------

func _test_scene_and_pause() -> void:
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame
	_check(String(ProjectSettings.get_setting("application/run/main_scene", "")).ends_with("survival.tscn"),
		"Escena: supervivencia es la entrada principal")
	_check(scene.hud.has_signal("campaign_requested"), "Escena: el menú conecta con la campaña clásica")
	_check(scene.hud._poi_label != null, "Escena: el HUD tiene la línea de POI más cercano")
	scene._on_start_requested(30)
	await _wait_physics(20)
	_check(scene.game.is_active(), "Escena: la partida arranca desde el menú")
	scene._on_pause_toggle()
	_check(paused and scene.hud.is_paused_panel_open(), "Escena: Esc abre la pausa")
	scene._on_resume()
	_check(not paused and not scene.hud.is_paused_panel_open(), "Escena: reanudar cierra la pausa")
	# Pantalla de resultados con título de victoria/derrota.
	scene.game.time_left = 0.1
	scene.game.advance(0.3)
	await _wait_process(2)
	_check(scene.hud._results_panel.visible, "Escena: se muestra la pantalla de resultados")
	_check(String(scene.hud._results_title.text) in ["VICTORIA", "SUPERVIVISTE", "DERROTA"],
		"Escena: título de resultado (%s)" % scene.hud._results_title.text)
	scene.queue_free()
	await process_frame
	# La campaña clásica sigue cargando.
	var campaign: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(campaign)
	await process_frame
	_check(campaign.get("player") != null, "Escena: la campaña clásica sigue funcional")
	campaign.queue_free()
	await process_frame
