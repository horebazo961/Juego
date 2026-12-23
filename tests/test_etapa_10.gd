## tests/test_etapa_10.gd — Pruebas de la expansión del mundo (Etapa 10).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_10.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

const PLAYER := preload("res://scripts/player.gd")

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
	print("=== ETAPA 10 — Pruebas de expansión del mundo ===")
	_test_config()
	_test_grafo()
	await _test_tipos_de_sector()
	await _test_sector_manager()
	await _test_conectividad_fisica()
	await _test_misiones()
	await _test_integracion_main()
	await _test_rendimiento()
	print("RESULTADO ETAPA 10: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_config() -> void:
	_check(SectorConfig.count() == 10, "Config: hay 10 sectores")
	var ids := {}
	for s in SectorConfig.all():
		ids[String(s.id)] = true
	_check(ids.size() == 10, "Config: todos los identificadores son únicos")
	var kinds := {}
	for s in SectorConfig.all():
		kinds[int(s.kind)] = true
	_check(kinds.size() == 10, "Config: los 10 sectores tienen tipo de escenario distinto")
	_check(SectorConfig.get_sector("pueblo").name == "PUEBLO DESTRUIDO", "Config: nombre visible del primer sector")
	_check(SectorConfig.get_sector("no_existe").is_empty(), "Config: sector inexistente devuelve vacío")
	_check(SectorConfig.name_of("bosque") == "BOSQUE", "Config: name_of resuelve el nombre")


func _test_grafo() -> void:
	var errors := SectorConfig.validate()
	_check(errors.is_empty(), "Mapa: grafo conectado y sin enlaces rotos (%s)" % str(errors))
	_check(SectorConfig.are_linked("pueblo", "residencial"), "Mapa: pueblo ↔ residencial están enlazados")
	_check(SectorConfig.are_linked("residencial", "pueblo"), "Mapa: el enlace es bidireccional")
	_check(not SectorConfig.are_linked("pueblo", "campo_abierto"), "Mapa: sectores lejanos no están enlazados directamente")
	# Los centros deben estar separados para que las parcelas no se solapen.
	var min_sep := INF
	for i in range(SectorConfig.count()):
		for j in range(i + 1, SectorConfig.count()):
			var a: Vector3 = SectorConfig.all()[i].center
			var b: Vector3 = SectorConfig.all()[j].center
			min_sep = minf(min_sep, a.distance_to(b))
	_check(min_sep >= SectorConfig.SIZE - 0.01, "Mapa: separación mínima entre sectores >= tamaño (%0.1f m)" % min_sep)


func _test_tipos_de_sector() -> void:
	var t0 := Time.get_ticks_msec()
	for cfg in SectorConfig.all():
		var b := LevelBuilder.new()
		get_root().add_child(b)
		b.position = cfg.center as Vector3
		b.build_kind(int(cfg.kind))
		var geo := b.get_node_or_null("Geometria")
		var col := b.get_node_or_null("Colisiones")
		_check(geo != null and geo.get_child_count() > 0, "Sector %s: geometría construida" % cfg.id)
		_check(col != null and col.get_child_count() > 0, "Sector %s: colisiones construidas" % cfg.id)
		_check(b.get_spawn_points().size() >= 3, "Sector %s: al menos 3 puntos de aparición" % cfg.id)
		_check(b.get_loot_points().size() >= 2, "Sector %s: al menos 2 puntos de suministros" % cfg.id)
		# El pueblo reutiliza el nivel original (calle con edificios).
		if int(cfg.kind) == SectorConfig.Kind.VILLAGE:
			_check(geo.get_child_count() >= 8, "Sector pueblo: conserva el nivel original (lotes por material)")
		b.queue_free()
		await process_frame
	print("[INFO] 10 sectores construidos en %d ms" % (Time.get_ticks_msec() - t0))


func _test_sector_manager() -> void:
	var sm := SectorManager.new()
	get_root().add_child(sm)
	sm.process_mode = Node.PROCESS_MODE_DISABLED  # control manual de la posición
	var dummy := Node3D.new()
	get_root().add_child(dummy)
	sm.setup(dummy)

	sm.update_sectors(Vector3(0, 0, 19))
	_check(sm.is_built("pueblo"), "SectorManager: construye el pueblo al estar cerca")
	_check(sm.is_active("pueblo"), "SectorManager: el pueblo queda activo")
	_check(sm.current_sector == "pueblo", "SectorManager: sector actual = pueblo")
	_check(sm.get_spawn_points("pueblo").size() >= 3, "SectorManager: puntos de aparición en coordenadas globales")

	# Desde el pueblo los sectores contiguos quedan cargados, los lejanos no.
	_check(sm.is_built("residencial"), "SectorManager: precarga el sector contiguo")
	_check(not sm.is_built("campo_abierto"), "SectorManager: no construye sectores lejanos")

	sm.update_sectors(Vector3(0, 0, -365))
	_check(sm.is_built("campo_abierto"), "SectorManager: construye el campo abierto al llegar")
	_check(not sm.is_built("pueblo"), "SectorManager: descarga el pueblo al alejarse")
	_check(not sm.is_active("pueblo"), "SectorManager: el pueblo descargado no está activo")
	_check(sm.current_sector == "campo_abierto", "SectorManager: sector actual = campo abierto")

	sm.update_sectors(Vector3(0, 0, 300))
	_check(sm.built_ids().is_empty(), "SectorManager: sin sectores cerca no queda nada cargado")

	sm.queue_free()
	dummy.queue_free()
	await process_frame


func _test_conectividad_fisica() -> void:
	# El jugador debe poder cruzar a pie la puerta del pueblo hacia el sector
	# residencial: demuestra que los sectores están conectados de verdad.
	var arena := Node3D.new()
	get_root().add_child(arena)
	for id in ["pueblo", "residencial"]:
		var b := LevelBuilder.new()
		b.position = SectorConfig.center_of(id)
		arena.add_child(b)
		b.build_kind(int(SectorConfig.get_sector(id).kind))
	var p := PLAYER.new()
	# x=-3 rodea el montón de escombros del fondo (x≈0) y pasa por la puerta.
	p.position = Vector3(-3.0, 0.05, -26.0)
	arena.add_child(p)
	await physics_frame
	await physics_frame
	p.cam_pivot.rotation.y = 0.0  # mirando hacia -Z, hacia la puerta
	Input.action_press("move_forward")
	for i in range(150):
		await physics_frame
	Input.action_release("move_forward")
	_check(p.global_position.z < -32.0,
		"Mundo: el jugador cruza la puerta del pueblo al sector residencial (z=%.1f)" % p.global_position.z)
	_check(p.global_position.y > -1.0, "Mundo: el jugador sigue sobre el suelo al cruzar (y=%.2f)" % p.global_position.y)
	arena.queue_free()
	await process_frame


func _test_misiones() -> void:
	var sm := SectorManager.new()
	get_root().add_child(sm)
	sm.process_mode = Node.PROCESS_MODE_DISABLED
	var dummy := Node3D.new()
	get_root().add_child(dummy)
	sm.setup(dummy)
	sm.ensure_built("pueblo")

	var spawn := SpawnManager.new()
	spawn.setup(dummy, sm, dummy, null)
	var mm := MissionManager.new()
	get_root().add_child(mm)
	mm.setup(spawn)

	var started := [0, "", 0]
	# Ojo: la lambda captura por valor; se muta el array (tipo referencia) para ver los cambios fuera.
	mm.mission_started.connect(func(i, s, t): started[0] = i; started[1] = s; started[2] = t)
	mm.start_mission(0)
	await process_frame
	_check(started[0] == 0 and started[1] == "pueblo" and started[2] == 4,
		"Misiones: arranca la misión 0 en el pueblo con 4 enemigos")
	_check(spawn.enemies.size() == 4, "SpawnManager: crea los 4 enemigos")
	_check(spawn.alive_count() == 4, "SpawnManager: cuenta 4 vivos")

	# Eliminar de verdad a los 4 enemigos.
	for e in spawn.enemies.duplicate():
		e.take_damage(1000)
	await create_timer(2.2).timeout
	_check(mm.remaining == 0, "Misiones: remaining llega a 0 tras eliminar la oleada")
	_check(mm.complete, "Misiones: la misión queda completada")
	_check(spawn.enemies.is_empty(), "SpawnManager: la lista queda vacía")

	# Fin de campaña en la última misión.
	mm.start_mission(MissionManager.MISSIONS.size() - 1)
	await process_frame
	var campaign := [false]
	mm.campaign_complete.connect(func(): campaign[0] = true)
	for i in range(10):
		spawn.enemy_eliminated.emit(null)
	_check(campaign[0], "Misiones: se emite campaign_complete al acabar la última")
	_check(mm.campaign_done, "Misiones: campaign_done activo")

	spawn.clear_all()
	mm.queue_free()
	sm.queue_free()
	dummy.queue_free()
	await process_frame


func _test_integracion_main() -> void:
	var main: PackedScene = load("res://scenes/main.tscn")
	var world: Node = main.instantiate()
	get_root().add_child(world)
	await process_frame
	await physics_frame
	_check(world.sector_manager != null and world.sector_manager.is_built("pueblo"), "main.tscn: SectorManager construye el pueblo")
	_check(world.mission_manager != null and world.mission_manager.index == 0, "main.tscn: MissionManager en la misión 0")
	_check(world.hud != null, "main.tscn: HUD conectado")
	var enemies := 0
	for c in world.get_children():
		if c is CharacterBody3D and c.get("adapter") != null:
			enemies += 1
	_check(enemies == 4, "main.tscn: 4 enemigos en la primera misión")
	world.queue_free()
	await process_frame


func _test_rendimiento() -> void:
	var t0 := Time.get_ticks_msec()
	var b := LevelBuilder.new()
	get_root().add_child(b)
	b.build_kind(int(SectorConfig.Kind.TRENCHES))
	var build_ms := Time.get_ticks_msec() - t0
	b.queue_free()
	print("[INFO] Construcción de un sector de trincheras: %d ms" % build_ms)
	_check(build_ms < 5000, "Rendimiento: un sector se construye en menos de 5 s")

	var sm := SectorManager.new()
	get_root().add_child(sm)
	sm.process_mode = Node.PROCESS_MODE_DISABLED
	var dummy := Node3D.new()
	get_root().add_child(dummy)
	sm.setup(dummy)
	sm.update_sectors(Vector3(0, 0, 0))
	var t1 := Time.get_ticks_usec()
	for i in range(200):
		sm.update_sectors(Vector3(0, 0, 0))
	var per_call := float(Time.get_ticks_usec() - t1) / 200.0
	print("[INFO] update_sectors: %.1f us por llamada" % per_call)
	_check(per_call < 2000.0, "Rendimiento: update_sectors < 2 ms por frame")
	sm.queue_free()
	dummy.queue_free()
	await process_frame
