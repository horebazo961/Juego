## tools/capture_etapa19.gd — Evidencia visual de la Etapa 19 en la partida real.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa19.gd
extends SceneTree

const OUT_DIR := "user://capturas_etapa19"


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
	if game == null:
		print("SIN PARTIDA")
		quit(1)
		return
	# Inventario con objetos reales para el panel interactivo.
	var inv := game.player_data.inventory
	for i in range(20):
		await process_frame
	await _capture("00_inicio_sin_armas.png")
	inv.add("canned_food", 2, "mapa")
	inv.add("bandage", 1, "mapa")
	inv.add("rifle_survival", 1, "mapa")
	inv.add("ammo_rifle", 2, "mapa")
	inv.add("scope_old", 1, "mapa")
	inv.add("water_bottle", 1, "mapa")
	inv.equip("rifle_survival")
	game.player_link.inventory_changed.emit()
	scene.hud.toggle_panel("inventario")
	for i in range(6):
		await process_frame
	await _capture("01_inventario_interactivo.png")
	scene.hud.toggle_panel("inventario")
	# Infección en curso para la pausa.
	game.infection.config.infection_chance = 1.0
	game.infection.register_mutant("mut_demo", "cadena:demo")
	game.infection.bite("mut_demo", String(game.survivors.npc_nodes()[0].data.id))
	game.mutant_stats.record_bite("mut_demo")
	game.mutant_stats.record_transformation("mut_demo", "npc_demo", "cadena:demo")
	# El jugador mordido: la etapa se ve en el HUD.
	game.infection.bite("mut_demo", String(game.player_data.id))
	game._tick_infection(100.0)
	for i in range(6):
		await process_frame
	await _capture("03_jugador_infectado.png")
	scene._on_pause_toggle()
	for i in range(8):
		await process_frame
	await _capture("02_pausa_infeccion_mutantes.png")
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
