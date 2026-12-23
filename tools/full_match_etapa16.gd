## tools/full_match_etapa16.gd — Partida completa de 45 minutos (simulación).
## Uso: Godot --headless --path . --fixed-fps 60 --script res://tools/full_match_etapa16.gd
## Avanza la partida segundo a segundo con un frame de física por segundo para que
## la IA cercana actúe, y comprueba que llega al estado de resultados.
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame
	scene._on_start_requested(45)
	var game: SurvivalMatch = scene.game
	var seconds := 0
	var t0 := Time.get_ticks_msec()
	while game.state != SurvivalMatch.State.MATCH_RESULTS and seconds < 45 * 60 + 90:
		game.advance(1.0)
		await physics_frame
		seconds += 1
	var real_s := float(Time.get_ticks_msec() - t0) / 1000.0
	print("=== PARTIDA COMPLETA ===")
	print("Tiempo simulado: %d s (%.1f min) en %.1f s reales" % [seconds, seconds / 60.0, real_s])
	print("Estado final: ", game.state_name())
	print("Semilla: ", game.seed_value)
	print("Supervivientes vivos: %d / %d" % [game.alive_count(), game.total_survivors()])
	print("Mutantes activos: %d | Recursos activos: %d" % [game.mutants.count_active(), game.loot.active_count()])
	print("Eventos de puntuación: %d" % game.scoring.events.size())
	for row in game.results.slice(0, 5):
		print("  #%d %-18s %6.1f pts  vivo=%s  %s" % [int(row.position), String(row.name), float(row.score), str(row.alive), str(row.origins)])
	if not game.results.is_empty():
		var winner: Dictionary = game.results[0]
		print("GANADOR: ", winner.name, " con ", winner.score, " puntos")
		print("Desglose: ", winner.breakdown)
	print("RESULTADO: ", "OK" if game.state == SurvivalMatch.State.MATCH_RESULTS else "NO TERMINÓ")
	quit(0 if game.state == SurvivalMatch.State.MATCH_RESULTS else 1)
