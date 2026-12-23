## tools/capture_etapa15.gd — Captura frames reales del juego para revisión visual.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa15.gd
## Guarda PNG en user://capturas_etapa15/ (imprime la ruta absoluta).
extends SceneTree

const OUT_DIR := "user://capturas_etapa15"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(world)
	for i in range(10):
		await process_frame
	await _capture("01_primera_persona.png")

	# Vista con enemigos: apunta a uno y colócalo delante.
	if world.spawn_manager != null and not world.spawn_manager.enemies.is_empty():
		var e: Node3D = world.spawn_manager.enemies[0]
		if is_instance_valid(e) and is_instance_valid(world.player):
			e.global_position = world.player.global_position + Vector3(0, 0, -7)
			for i in range(6):
				await process_frame
			await _capture("02_enemigo_cerca.png")

	# Agachado.
	if is_instance_valid(world.player):
		world.player.crouching = true
		for i in range(20):
			await process_frame
		await _capture("03_agachado.png")
		world.player.crouching = false
		for i in range(20):
			await process_frame

	# Disparo (retroceso y brazos).
	if is_instance_valid(world.player) and world.player.weapon_system:
		world.player.weapon_system.try_fire()
		for i in range(3):
			await process_frame
		await _capture("04_disparo.png")

	# Muerte: cámara de muerte y cuerpo en tercera persona.
	if is_instance_valid(world.player):
		world.player.take_damage(1000)
		for i in range(40):
			await process_frame
		await _capture("05_muerte.png")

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
