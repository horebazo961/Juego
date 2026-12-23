## tools/capture_etapa18.gd — Evidencia visual de los personajes en la partida real (Etapa 18).
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa18.gd
## Coloca varias variantes delante del jugador y captura el frame real del juego.
extends SceneTree

const OUT_DIR := "user://capturas_etapa18"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame
	scene._on_start_requested(45)
	for i in range(60):
		await process_frame
	var game: SurvivalMatch = scene.game
	if game == null or not is_instance_valid(game.player):
		print("SIN PARTIDA")
		quit(1)
		return
	# Los primeros seis NPC, en abanico delante del jugador.
	var npcs: Array = game.survivors.npc_nodes()
	for i in range(mini(6, npcs.size())):
		var npc: SurvivorNPC = npcs[i]
		var x := -3.0 + i * 1.2
		npc.global_position = game.player.global_position + Vector3(x, 0, -5.0 - absf(x) * 0.3)
		npc.set_tier(0)
		npc.velocity = Vector3.ZERO
	# Un mutante de cada tipo a la derecha.
	var archetypes := ["stalker", "runner", "brute"]
	for i in range(archetypes.size()):
		var m: MutantEntity = game.mutants.spawn_at(game.player.global_position + Vector3(4.5 + i * 1.6, 0, -6.0), archetypes[i])
		if m != null:
			m.state = MutantEntity.State.PATROL
	for i in range(40):
		await process_frame
	await _capture("01_integracion_variantes.png")

	# HUD de pausa con el estado de todos.
	scene._on_pause_toggle()
	for i in range(8):
		await process_frame
	await _capture("02_pausa_estado.png")
	scene._on_resume()

	# Inventario y fabricación.
	scene.hud.toggle_panel("inventario")
	for i in range(5):
		await process_frame
	await _capture("03_inventario.png")
	scene.hud.toggle_panel("inventario")
	scene.hud.toggle_panel("fabricacion")
	for i in range(5):
		await process_frame
	await _capture("04_fabricacion.png")
	scene.hud.toggle_panel("fabricacion")

	print("CAPTURAS EN: ", ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	if img == null or img.is_empty():
		print("CAPTURA VACÍA: ", file_name)
		return
	img.save_png(OUT_DIR + "/" + file_name)
	print("CAPTURA: ", file_name)
