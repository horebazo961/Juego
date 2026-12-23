## tools/smoke_etapa16.gd — Arranque rápido de una partida del modo supervivencia.
## Uso: Godot --headless --path . --fixed-fps 60 --script res://tools/smoke_etapa16.gd
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame
	scene._on_start_requested(30)
	for i in range(240):
		await physics_frame
	var game: SurvivalMatch = scene.game
	print("ESTADO: ", game.state_name())
	print("VIVOS: ", game.alive_count(), "/", game.total_survivors())
	print("MUTANTES ACTIVOS: ", game.mutants.count_active())
	print("RECURSOS ACTIVOS: ", game.loot.active_count())
	print("JUGADOR: ", game.player_data.summary())
	print("POSICIÓN: ", game.player.global_position, " en suelo=", game.player.is_on_floor())
	print("ARMA: '", game.player.weapon_system.get_weapon_name(), "' ", game.player.weapon_system.get_ammo(), "/", game.player.weapon_system.get_reserve())
	print("ENTORNO: ", game.environment.summary())
	var npc: SurvivorNPC = game.survivors.npc_nodes()[0]
	print("NPC 0: ", npc.data.summary(), " | objetivo=", npc.data.goal, " | tier=", npc.tier)
	# Avance rápido del temporizador para comprobar la resolución.
	game.time_left = 1.0
	game.advance(2.0)
	print("TRAS AGOTAR TIEMPO: ", game.state_name(), " | resultados=", game.results.size())
	game.return_to_menu()
	await process_frame
	print("DE VUELTA: ", game.state_name())
	quit(0)
