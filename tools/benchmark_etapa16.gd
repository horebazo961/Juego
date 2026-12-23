## tools/benchmark_etapa16.gd — Benchmark REAL del modo supervivencia.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/benchmark_etapa16.gd
## Mide FPS medio, peor frame, memoria, entidades activas, decisiones de IA y
## tiempo de generación del mundo en el equipo real.
extends SceneTree

const FRAMES := 300


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("[BENCH16] GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	print("[BENCH16] Ventana: %dx%d | %s" % [get_root().size.x, get_root().size.y,
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	for i in range(30):
		await process_frame
	var t0 := Time.get_ticks_msec()
	scene._on_start_requested(45)
	var gen_ms := Time.get_ticks_msec() - t0
	print("[BENCH16] Arranque de partida (semilla, supervivientes, mundo): %d ms" % gen_ms)

	# Calentamiento.
	for i in range(120):
		await process_frame
	var game: SurvivalMatch = scene.game
	var frame_times: Array = []
	var start := Time.get_ticks_usec()
	for i in range(FRAMES):
		var f0 := Time.get_ticks_usec()
		await process_frame
		frame_times.append(float(Time.get_ticks_usec() - f0) / 1000.0)
	var total_s := float(Time.get_ticks_usec() - start) / 1000000.0
	var avg_fps := float(FRAMES) / maxf(total_s, 0.0001)
	var worst := 0.0
	var sum := 0.0
	for ft in frame_times:
		worst = maxf(worst, float(ft))
		sum += float(ft)
	var avg_ms := sum / maxf(float(frame_times.size()), 1.0)
	var near_npc := 0
	for n in game.survivors.npc_nodes():
		if (n as SurvivorNPC).tier <= 1:
			near_npc += 1
	print("[BENCH16] %d frames → %.1f FPS medios (%.2f ms) · peor frame %.2f ms" % [FRAMES, avg_fps, avg_ms, worst])
	print("[BENCH16] Supervivientes vivos: %d | NPC cerca/media: %d | Mutantes activos: %d | Recursos: %d" % [
		game.alive_count(), near_npc, game.mutants.count_active(), game.loot.active_count()])
	print("[BENCH16] Entidades animadas (aprox.): %d | Decisiones de IA/s (estimadas): %d" % [
		near_npc + game.mutants.count_active(), int(float(near_npc) * (1.0 / 0.5) + float(game.mutants.count_active()) * 2.5)])
	print("[BENCH16] Memoria estática: %.1f MB | Objetos: %d" % [
		float(OS.get_static_memory_usage()) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT)])
	quit(0)
