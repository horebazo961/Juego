## tests/benchmark_etapa_08_2.gd — Medición real de rendimiento de la Etapa 08.2.
## Debe ejecutarse con ventana (no headless) para que haya render real:
##   Godot_v4.8-stable_win64_console.exe --path . --resolution 960x540 --script res://tests/benchmark_etapa_08_2.gd
## Escenarios: misión 1 (4 enemigos en reposo), misión 6 (10 enemigos en combate con
## disparos del jugador) y misión 6 sin sombras dinámicas. No usa VSync.
extends SceneTree

const WARMUP_FRAMES := 45
const MEASURED_FRAMES := 240


func _initialize() -> void:
	_run.call_deferred()


func _measure(label: String, world: Node, fire: bool, keep_alive: bool) -> void:
	var player = world.player
	for i in range(WARMUP_FRAMES):
		if keep_alive:
			player.heal_full()
		if fire:
			player.weapon_system.try_fire()
		await process_frame

	var draw_sum := 0.0
	var draw_max := 0
	var prim_sum := 0.0
	var prim_max := 0
	var obj_sum := 0.0
	var frames_done := 0
	var deltas_ms: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	for i in range(MEASURED_FRAMES):
		if keep_alive:
			player.heal_full()
		if fire:
			player.weapon_system.try_fire()
		await process_frame
		var now := Time.get_ticks_usec()
		deltas_ms.append(float(now - last) / 1000.0)
		last = now
		frames_done += 1
		var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var pr := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var ob := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		draw_sum += float(dc)
		draw_max = maxi(draw_max, dc)
		prim_sum += float(pr)
		prim_max = maxi(prim_max, pr)
		obj_sum += float(ob)
	var elapsed := float(Time.get_ticks_usec() - t0) / 1000000.0
	var avg_ms := elapsed * 1000.0 / float(maxi(frames_done, 1))
	var avg_fps := float(frames_done) / elapsed
	deltas_ms.sort()
	var worst_ms: float = deltas_ms[deltas_ms.size() - 1] if not deltas_ms.is_empty() else avg_ms
	var p95_ms: float = deltas_ms[int(floor(float(deltas_ms.size() - 1) * 0.95))] if not deltas_ms.is_empty() else avg_ms

	var enemies := 0
	var glb_enemies := 0
	var anim_playing := 0
	for child in world.get_children():
		if child is CharacterBody3D and child.get("adapter") != null:
			enemies += 1
			var a: CharacterAdapter = child.adapter
			if a.is_using_glb():
				glb_enemies += 1
				if a.anim_player != null and a.anim_player.is_playing():
					anim_playing += 1

	print("[%s]" % label)
	print("  Enemigos: %d (GLB: %d) | AnimationPlayer reproduciendo: %d" % [enemies, glb_enemies, anim_playing])
	print("  Frames medidas: %d | Tiempo total: %.3f s" % [frames_done, elapsed])
	print("  Frame time medio: %.2f ms | FPS medio: %.1f | Frame p95: %.2f ms | Peor frame: %.2f ms (%.1f FPS)" % [avg_ms, avg_fps, p95_ms, worst_ms, 1000.0 / maxf(worst_ms, 0.001)])
	print("  Draw calls medio/máx: %.1f / %d | Primitivas medio/máx: %.0f / %d | Objetos medio: %.1f" % [draw_sum / float(frames_done), draw_max, prim_sum / float(frames_done), prim_max, obj_sum / float(frames_done)])
	print("  Nodos: %d | Memoria estática: %.1f MB | VRAM: %.1f MB | Texturas: %.1f MB" % [
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
	])


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(world)
	await process_frame

	print("=== BENCHMARK ETAPA 08.2 ===")
	print("Renderizador: %s | Ventana: %s | Viewport: %s | VSync: desactivado" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		str(DisplayServer.window_get_size()),
		str(get_root().get_visible_rect().size),
	])

	# A) Primera misión: 4 enemigos GLB a >25 m (en reposo, sin IA activa).
	await _measure("A · Misión 1 · 4 enemigos en reposo", world, false, false)

	# B) Sexta misión: 10 enemigos GLB que ven al jugador (IA, locomoción, apuntado,
	#    disparo enemigo) y el jugador dispara el Kar98k (impactos, partículas, sonido).
	world._start_mission(5)
	await process_frame
	await physics_frame
	await _measure("B · Misión 6 · 10 enemigos en combate + disparos del jugador", world, true, true)

	# C) Mismo combate con las sombras dinámicas del sol desactivadas.
	for child in world.level.get_children():
		if child is DirectionalLight3D:
			child.shadow_enabled = false
	await _measure("C · Misión 6 · igual que B pero sin sombras dinámicas", world, true, true)
	quit()
