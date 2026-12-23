extends Node3D
## Mundo jugable de WWII Combat (Etapa 10: arquitectura sectorial).
## Orquesta los subsistemas: SectorManager (mapa), MissionManager (campaña),
## SpawnManager (enemigos), HUD y ambiente. El jugador y el HUD se conservan.

const PLAYER := preload("res://scripts/player.gd")

var player
var hud
var sector_manager: SectorManager
var mission_manager: MissionManager
var spawn_manager: SpawnManager
var loot_manager: LootManager
var squad: SquadCoordinator
## Estado de la campaña expuesto para el HUD y las pruebas existentes.
var remaining := 0
var mission := 0
var complete := false
var campaign_done := false


func _ready():
	randomize()
	player = PLAYER.new()
	player.position = Vector3(0, 0.05, 19)
	add_child(player)
	player.died.connect(_dead)

	sector_manager = SectorManager.new()
	sector_manager.name = "SectorManager"
	add_child(sector_manager)
	sector_manager.setup(player)
	sector_manager.current_sector_changed.connect(_on_sector_changed)

	squad = SquadCoordinator.new()
	squad.name = "SquadCoordinator"
	add_child(squad)
	# Los disparos del jugador se oyen y atraen a los enemigos.
	player.weapon_system.shot_fired.connect(func():
		if squad != null:
			squad.report_gunshot(player.global_position))

	spawn_manager = SpawnManager.new()
	spawn_manager.setup(self, sector_manager, player, squad)

	loot_manager = LootManager.new()
	loot_manager.name = "LootManager"
	add_child(loot_manager)
	loot_manager.setup(self, sector_manager, player)

	mission_manager = MissionManager.new()
	mission_manager.name = "MissionManager"
	add_child(mission_manager)
	mission_manager.setup(spawn_manager)
	mission_manager.mission_started.connect(_on_mission_started)
	mission_manager.remaining_changed.connect(_on_remaining_changed)
	mission_manager.mission_complete.connect(_on_mission_complete)
	mission_manager.campaign_complete.connect(_on_campaign_complete)

	_hud()
	_ambience()
	_start_mission(0)


## Ambiente de guerra: viento en bucle y batalla lejana con intervalos aleatorios.
func _ambience():
	var ambience = WarAmbience.new()
	ambience.name = "AmbienteDeGuerra"
	add_child(ambience)


func _hud():
	hud = GameHUD.new()
	# El HUD sigue funcionando aunque el árbol esté en pausa.
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	hud.bind_player(player)


## Arranca una misión. A partir de la segunda, el jugador aparece en la entrada
## del sector objetivo para no perderse recorriendo todo el mapa.
func _start_mission(index):
	mission = index
	var sector := String(MissionManager.MISSIONS[index].sector)
	sector_manager.ensure_built(sector)
	if index > 0:
		player.global_position = sector_manager.get_entrance(sector)
	sector_manager.update_sectors(player.global_position)
	mission_manager.start_mission(index)


func _on_mission_started(index: int, sector_id: String, total: int):
	remaining = total
	complete = false
	hud.set_mission_title("OPERACIÓN %02d — %s" % [index + 1, SectorConfig.name_of(sector_id)])
	hud.set_objective("OBJETIVO: ELIMINA A TODOS (%d)" % total)
	hud.show_banner("OPERACIÓN EN CURSO")


func _on_remaining_changed(n: int):
	remaining = n
	hud.set_objective("ENEMIGOS RESTANTES: %d" % n)


func _on_mission_complete(_index: int):
	complete = true
	hud.show_banner("SECTOR ASEGURADO — PULSA N PARA CONTINUAR")


func _on_campaign_complete():
	complete = true
	campaign_done = true
	hud.show_banner("CAMPAÑA COMPLETADA — PULSA F5 PARA VOLVER A JUGAR")


func _on_sector_changed(_id: String, display_name: String):
	if hud:
		hud.set_sector_name(display_name)


func _dead():
	hud.show_banner("HAS CAÍDO — PULSA F5 PARA REINICIAR", Color(0.9, 0.25, 0.2), 999.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(e):
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode == KEY_F5:
		get_tree().paused = false
		get_tree().reload_current_scene()
	elif e.keycode == KEY_N and complete and not campaign_done:
		_start_mission(mission + 1)
	elif e.keycode == KEY_F9:
		# Cambia al modo de supervivencia postapocalíptica (Etapa 16).
		get_tree().change_scene_to_file("res://scenes/survival.tscn")


func _exit_tree() -> void:
	SFX.clear_cache()
	CharacterAdapter.clear_caches()
