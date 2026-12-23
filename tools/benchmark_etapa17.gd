## tools/benchmark_etapa17.gd — Benchmark REAL del modo mundo abierto.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/benchmark_etapa17.gd
## Mide FPS medio, peor frame, memoria, entidades activas y decisiones de IA/s
## en dos momentos de la partida (inicio y tras 15 s de simulación).
extends SceneTree

const FRAMES := 240


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("[BENCH17] GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	print("[BENCH17] Ventana %dx%d | %s" % [get_root().size.x, get_root().size.y,
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	for i in range(30):
		await process_frame
	var t0 := Time.get_ticks_msec()
	scene._on_start_requested(45)
	var start_ms := Time.get_ticks_msec() - t0
	print("[BENCH17] Arranque de partida: %d ms" % start_ms)
	for i in range(180):
		await process_frame
	var game: SurvivalMatch = scene.game
	await _measure("inicio", game)
	for i in range(900):
		await process_frame
	await _measure("tras 15 s", game)
	quit(0)


func _measure(label: String, game: SurvivalMatch) -> void:
	var dec0 := NPCDecisionSystem.evaluations
	var worst := 0.0
	var sum := 0.0
	var t0 := Time.get_ticks_usec()
	for i in range(FRAMES):
		var f0 := Time.get_ticks_usec()
		await process_frame
		var ft := float(Time.get_ticks_usec() - f0) / 1000.0
		worst = maxf(worst, ft)
		sum += ft
	var seconds := float(Time.get_ticks_usec() - t0) / 1000000.0
	var fps := float(FRAMES) / maxf(seconds, 0.0001)
	var decisions := float(NPCDecisionSystem.evaluations - dec0) / maxf(seconds, 0.0001)
	var near := 0
	for n in game.survivors.npc_nodes():
		if (n as SurvivorNPC).tier <= 1:
			near += 1
	print("[BENCH17] %s: %.1f FPS (%.2f ms medio, peor %.2f ms) · vivos %d · NPC cerca %d · mutantes %d · recursos %d · voces %d · IA %.1f dec/s · %.1f MB" % [
		label, fps, sum / FRAMES, worst, game.alive_count(), near, game.mutants.count_active(),
		game.loot.active_count(), game.audio.active_voices(), decisions,
		float(OS.get_static_memory_usage()) / 1048576.0])
