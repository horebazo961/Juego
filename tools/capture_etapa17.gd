## tools/capture_etapa17.gd — Captura frames reales del modo mundo abierto.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa17.gd
extends SceneTree

const OUT_DIR := "user://capturas_etapa17"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	for i in range(10):
		await process_frame
	await _capture("01_menu.png")
	scene._on_start_requested(45)
	for i in range(120):
		await process_frame
	# Colocarse junto a un POI del sector actual para que se vea la exploración real.
	var game: SurvivalMatch = scene.game
	var current := String(game.sector_manager.current_sector) if game.sector_manager != null else ""
	if not current.is_empty() and (game.layout.zones[current].get("pois", []) as Array).size() > 0 and is_instance_valid(game.player):
		var poi: Dictionary = (game.layout.zones[current].pois as Array)[0]
		game.player.global_position = (poi.center as Vector3) + Vector3(0, 0.6, 6.0)
		for i in range(20):
			await process_frame
	await _capture("02_mundo_abierto.png")

	if game.survivors.npcs.size() > 0 and is_instance_valid(game.player):
		var npc: SurvivorNPC = game.survivors.npcs[0]
		npc.global_position = game.player.global_position + Vector3(2.5, 0, -6)
		npc.set_tier(0)
	if game.mutants.active_mutants().size() > 0 and is_instance_valid(game.player):
		var m: MutantEntity = game.mutants.active_mutants()[0]
		m.global_position = game.player.global_position + Vector3(-3.0, 0, -9)
	for i in range(30):
		await process_frame
	await _capture("03_supervivientes_mutante.png")

	scene.hud.toggle_panel("inventario")
	for i in range(5):
		await process_frame
	await _capture("04_inventario.png")
	scene.hud.toggle_panel("inventario")

	scene.hud.toggle_panel("fabricacion")
	for i in range(5):
		await process_frame
	await _capture("05_fabricacion.png")
	scene.hud.toggle_panel("fabricacion")

	# Pausa real (el árbol se pausa y el HUD sigue visible).
	scene._on_pause_toggle()
	for i in range(5):
		await process_frame
	await _capture("06_pausa.png")
	scene._on_resume()

	# Resultados.
	game.time_left = 0.4
	game.advance(1.0)
	for i in range(10):
		await process_frame
	await _capture("07_resultados.png")

	print("CAPTURAS EN: ", ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	if img == null or img.is_empty():
		print("CAPTURA VACÍA: ", file_name)
		return
	var path := OUT_DIR + "/" + file_name
	img.save_png(path)
	print("CAPTURA: ", path)
