class_name SurvivalWorld
extends Node3D
## Escena raíz del modo de supervivencia postapocalíptica (Etapa 16).
##
## Conecta el HUD con el orquestador de partida y controla el flujo de
## interfaz: menú con selector de duración → partida → resultados → nueva
## partida o vuelta al menú. No toca la campaña original.

var hud: SurvivalHUD
var game: SurvivalMatch


func _ready() -> void:
	game = SurvivalMatch.new()
	game.name = "Partida"
	add_child(game)
	hud = SurvivalHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.start_requested.connect(_on_start_requested)
	hud.new_match_requested.connect(_on_new_match)
	hud.menu_requested.connect(_on_menu)
	hud.campaign_requested.connect(_on_campaign_requested)
	game.notice.connect(func(text: String): hud.show_notice(text))
	game.match_finished.connect(func(results: Array): hud.show_results(results))
	game.player_ready.connect(_on_player_ready)
	game.state_changed.connect(_on_state_changed)
	hud.show_main_menu()


func _on_start_requested(minutes: int) -> void:
	hud.hide_menu()
	game.start_match(minutes)
	game.begin()


func _on_new_match() -> void:
	hud.hide_menu()
	game.restart()
	game.begin()


func _on_menu() -> void:
	game.return_to_menu()
	hud.show_main_menu()


## Vuelve al modo clásico de campaña (sigue disponible en main.tscn).
func _on_campaign_requested() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_player_ready(link: SurvivalPlayerLink) -> void:
	hud.bind_match(game)
	link.panel_requested.connect(_on_panel_requested)
	link.inventory_changed.connect(func():
		if hud.current_panel() == "inventario":
			hud.update_inventory(game.player_data)
		elif hud.current_panel() == "fabricacion":
			hud.update_crafting())


func _on_panel_requested(panel: String) -> void:
	hud.toggle_panel(panel)
	if game.player_link != null:
		game.player_link.set_open_panel(hud.current_panel())


func _on_state_changed(state: int) -> void:
	if state == SurvivalMatch.State.MAIN_MENU:
		hud.show_main_menu()


func _exit_tree() -> void:
	# Libera las cachés compartidas de los modelos de personaje al cerrar el modo.
	CharacterAdapter.clear_caches()
