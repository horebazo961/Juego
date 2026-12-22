## tests/benchmark_etapa_08.gd — Medición real de rendimiento en Godot 4.8.
## Debe ejecutarse con ventana (no headless) para que haya render real:
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tests/benchmark_etapa_08.gd
extends SceneTree

const WARMUP_FRAMES := 60
const MEASURED_FRAMES := 240


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(world)

	for i in range(WARMUP_FRAMES):
		await process_frame

	var t0 := Time.get_ticks_usec()
	for i in range(MEASURED_FRAMES):
		await process_frame
	var elapsed := float(Time.get_ticks_usec() - t0) / 1000000.0
	var avg_ms := elapsed * 1000.0 / float(MEASURED_FRAMES)
	var avg_fps := float(MEASURED_FRAMES) / elapsed

	var enemies := 0
	var glb_enemies := 0
	for child in world.get_children():
		if child is CharacterBody3D and child.get("adapter") != null:
			enemies += 1
			if child.adapter.is_using_glb():
				glb_enemies += 1

	print("=== BENCHMARK ETAPA 08.1 (main.tscn, primera misión) ===")
	print("Renderizador: %s | Ventana: %s | VSync: desactivado" % [ProjectSettings.get_setting("rendering/renderer/rendering_method"), str(DisplayServer.window_get_size())])
	print("Enemigos: %d (GLB: %d)" % [enemies, glb_enemies])
	print("Frames medidas: %d | Tiempo total: %.3f s" % [MEASURED_FRAMES, elapsed])
	print("Frame time medio: %.2f ms | FPS medio: %.1f" % [avg_ms, avg_fps])
	print("Draw calls: %d | Primitivas: %d | Objetos: %d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
	])
	print("Nodos: %d | Memoria estática: %.1f MB | VRAM: %.1f MB" % [
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	])
	quit()
