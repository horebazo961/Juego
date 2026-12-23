## tools/capture_etapa16.gd — Captura frames reales del modo supervivencia.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa16.gd
extends SceneTree

const OUT_DIR := "user://capturas_etapa16"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	for i in range(10):
		await process_frame
	await _capture("01_menu.png")

	scene._on_start_requested(30)
	for i in range(90):
		await process_frame
	await _capture("02_partida.png")

	# Acerca un NPC y un mutante para verlos en escena.
	var game: SurvivalMatch = scene.game
	if game.survivors.npcs.size() > 0 and is_instance_valid(game.player):
		var npc: SurvivorNPC = game.survivors.npcs[0]
		npc.global_position = game.player.global_position + Vector3(2.5, 0, -6)
		npc.set_tier(0)
	if game.mutants.active_mutants().size() > 0 and is_instance_valid(game.player):
		var m: MutantEntity = game.mutants.active_mutants()[0]
		m.global_position = game.player.global_position + Vector3(-3.0, 0, -8)
	for i in range(30):
		await process_frame
	await _capture("03_personajes.png")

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

	# Agota el tiempo para llegar a resultados.
	game.time_left = 0.4
	game.advance(1.0)
	for i in range(10):
		await process_frame
	await _capture("06_resultados.png")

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
