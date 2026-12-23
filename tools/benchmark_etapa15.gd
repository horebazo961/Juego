## tools/benchmark_etapa15.gd — Benchmark de rendimiento REAL (con renderizado).
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/benchmark_etapa15.gd
## Mide FPS y ms/frame con 4 enemigos y con 16, en la escena principal, sin vsync.
extends SceneTree

const ENEMY_SCRIPT := "res://scripts/enemy.gd"
const WARMUP := 180
const FRAMES := 300


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("[BENCH] GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	print("[BENCH] Ventana: %dx%d | renderizador: %s" % [
		get_root().size.x, get_root().size.y,
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])

	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(world)
	for i in range(WARMUP):
		await process_frame

	# El jugador no debe morir durante la medición.
	if is_instance_valid(world.player):
		world.player.health = 100000
		world.player.max_health = 100000

	var base_count: int = _count_enemies(world)
	var fps_base := await _measure()
	_print_result("base", base_count, fps_base)

	# Enemigos extra alrededor del jugador: primero 4 (total ~8), luego 8 más (total ~16).
	var extra: Array = []
	var enemy_script: GDScript = load(ENEMY_SCRIPT)
	var classes := EnemyClass.ids()
	for i in range(12):
		var e: CharacterBody3D = enemy_script.new()
		e.player = world.player
		e.enemy_class_id = String(classes[i % classes.size()])
		var a := TAU * float(i) / 12.0
		e.position = world.player.position + Vector3(cos(a) * 5.0, 0.0, sin(a) * 5.0 - 7.0)
		world.add_child(e)
		extra.append(e)
		if i == 3 or i == 11:
			for j in range(90):
				await process_frame
			_print_result("cargada", _count_enemies(world), await _measure())

	print("[BENCH] Memoria estática: %.1f MB | Objetos: %d" % [
		float(OS.get_static_memory_usage()) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT)])
	quit(0)


func _count_enemies(world: Node) -> int:
	var n := 0
	for child in world.get_children():
		if child.has_method("get_state_name") and int(child.get("health")) > 0:
			n += 1
	return n


func _measure() -> float:
	for i in range(10):
		await process_frame
	var t0 := Time.get_ticks_usec()
	for i in range(FRAMES):
		await process_frame
	var seconds := float(Time.get_ticks_usec() - t0) / 1000000.0
	return float(FRAMES) / maxf(seconds, 0.0001)


func _print_result(label: String, enemies: int, fps: float) -> void:
	print("[BENCH] %s: %d enemigos vivos → %.1f FPS (%.2f ms/frame)" % [label, enemies, fps, 1000.0 / maxf(fps, 0.0001)])
