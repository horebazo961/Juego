class_name SurvivalWorld
extends Node3D
## Escena raíz del modo de supervivencia postapocalíptica (Etapas 16-17).
##
## Conecta el HUD con el orquestador de partida y controla el flujo de
## interfaz: menú con selector de duración → partida → pausa → resultados →
## nueva partida o vuelta al menú. No toca la campaña original.

var hud: SurvivalHUD
var game: SurvivalMatch


func _ready() -> void:
	game = SurvivalMatch.new()
	game.name = "Partida"
	add_child(game)
	hud = SurvivalHUD.new()
	hud.name = "HUD"
	# El HUD debe responder también con el árbol en pausa (menú de pausa).
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	hud.start_requested.connect(_on_start_requested)
	hud.new_match_requested.connect(_on_new_match)
	hud.menu_requested.connect(_on_menu)
	hud.campaign_requested.connect(_on_campaign_requested)
	hud.resume_requested.connect(_on_resume)
	hud.restart_requested.connect(_on_restart)
	hud.quit_to_menu_requested.connect(_on_quit_to_menu)
	hud.pause_toggle_requested.connect(_on_pause_toggle)
	game.notice.connect(func(text: String): hud.show_notice(text))
	game.match_finished.connect(func(results: Array):
		hud.show_results(results, game.player_data.id if game.player_data != null else ""))
	game.player_ready.connect(_on_player_ready)
	game.state_changed.connect(_on_state_changed)
	hud.show_main_menu()


func _on_start_requested(minutes: int) -> void:
	get_tree().paused = false
	hud.hide_menu()
	game.start_match(minutes)
	game.begin()


func _on_new_match() -> void:
	get_tree().paused = false
	hud.hide_menu()
	game.restart()
	game.begin()


func _on_menu() -> void:
	get_tree().paused = false
	game.return_to_menu()
	hud.show_main_menu()


## Vuelve al modo clásico de campaña (sigue disponible en main.tscn).
func _on_campaign_requested() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_player_ready(link: SurvivalPlayerLink) -> void:
	hud.bind_match(game)
	link.panel_requested.connect(_on_panel_requested)
	link.inventory_changed.connect(func():
		if game.player != null and game.player.body != null and game.player_data != null:
			game.player.body.refresh_weapon_visual(game.player_data.inventory.equipped_weapon)
		if hud.current_panel() == "inventario":
			hud.update_inventory(game.player_data)
		elif hud.current_panel() == "fabricacion":
			hud.update_crafting())


func _on_panel_requested(panel: String) -> void:
	hud.toggle_panel(panel)
	if game.player_link != null:
		game.player_link.set_open_panel(hud.current_panel())
	# El ratón debe liberarse para usar los botones del panel y recapturarse al
	# cerrarlo (si no, la cámara y el jugador quedan mal controlados).
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud.current_panel() != "" else Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------------------
# Pausa
# ---------------------------------------------------------------------------

func _on_pause_toggle() -> void:
	if game == null or not game.is_active():
		return
	get_tree().paused = not get_tree().paused
	hud.toggle_pause()


func _on_resume() -> void:
	get_tree().paused = false
	if hud.is_paused_panel_open():
		hud.toggle_pause()


func _on_restart() -> void:
	get_tree().paused = false
	if hud.is_paused_panel_open():
		hud.toggle_pause()
	game.restart()
	game.begin()


func _on_quit_to_menu() -> void:
	get_tree().paused = false
	if hud.is_paused_panel_open():
		hud.toggle_pause()
	game.return_to_menu()
	hud.show_main_menu()


func _on_state_changed(state: int) -> void:
	if state == SurvivalMatch.State.MAIN_MENU:
		hud.show_main_menu()
