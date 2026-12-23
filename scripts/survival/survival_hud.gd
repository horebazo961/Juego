class_name SurvivalHUD
extends CanvasLayer
## HUD e interfaz del modo supervivencia (Etapa 16).
##
## Muestra necesidades, estado mental, arma, peso, temporizador, supervivientes,
## peligro, entorno y notificaciones. Incluye menú con selector de duración,
## panel de inventario, panel de fabricación y pantalla de resultados.
## Diseñado para ser legible a 1280×720 sin saturar la pantalla.

signal start_requested(minutes: int)
signal new_match_requested
signal menu_requested
signal panel_toggled(panel: String)
## Vuelta al modo clásico de campaña WWII (conservado en la rama legacy).
signal campaign_requested
signal resume_requested
signal restart_requested
signal quit_to_menu_requested
signal pause_toggle_requested

var match_ref: SurvivalMatch
var _duration := SurvivalConfig.DEFAULT_DURATION_MIN
var _bars: Dictionary = {}
var _status_label: Label
var _timer_label: Label
var _state_label: Label
var _alive_label: Label
var _weapon_label: Label
var _weight_label: Label
var _danger_label: Label
var _env_label: Label
var _prompt_label: Label
var _sector_label: Label
var _notice_box: VBoxContainer
var _menu: Control
var _inventory_panel: Control
var _craft_panel: Control
var _results_panel: Control
var _pause_panel: Control
var _pause_box: VBoxContainer
var _results_title: Label
var _score_label: Label
var _poi_label: Label
var _inventory_box: VBoxContainer
var _craft_box: VBoxContainer
var _results_box: VBoxContainer
var _duration_buttons: Dictionary = {}


func _ready() -> void:
	layer = 20
	_build_live_panels()
	_build_menu()
	_build_inventory()
	_build_crafting()
	_build_results()
	_build_pause()
	hide_all_overlays()


# ---------------------------------------------------------------------------
# Construcción de la interfaz
# ---------------------------------------------------------------------------

func _label(text: String, size: int = 14, color: Color = Color(0.95, 0.93, 0.86)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.05, 0.72)
	sb.border_color = Color(0.55, 0.55, 0.45, 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_live_panels() -> void:
	# --- Necesidades (arriba izquierda) ---
	var needs_panel := _panel()
	needs_panel.position = Vector2(12, 12)
	needs_panel.custom_minimum_size = Vector2(320, 0)
	add_child(needs_panel)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 3)
	needs_panel.add_child(nv)
	nv.add_child(_label("SUPERVIVIENTE", 16, Color(0.95, 0.85, 0.55)))
	for entry in SurvivalNeeds.new().bars():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lab := _label(String(entry.label), 12)
		lab.custom_minimum_size = Vector2(64, 0)
		row.add_child(lab)
		var bar := ProgressBar.new()
		bar.max_value = 100.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(190, 11)
		var fill := StyleBoxFlat.new()
		fill.bg_color = entry.color
		bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.1, 0.1, 0.1, 0.8)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		nv.add_child(row)
		_bars[String(entry.key)] = {"bar": bar, "fill": fill}
	_status_label = _label("ESTABLE", 12, Color(0.85, 0.75, 0.5))
	nv.add_child(_status_label)

	# --- Centro: sector, estado, temporizador, vivos, peligro ---
	var center := _panel()
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.offset_left = -180
	center.offset_right = 180
	center.offset_top = 10
	add_child(center)
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(cv)
	_sector_label = _label("SECTOR", 13, Color(0.85, 0.85, 0.75))
	_sector_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_sector_label)
	_poi_label = _label("", 12, Color(0.7, 0.8, 0.85))
	_poi_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_poi_label)
	_timer_label = _label("45:00", 30, Color(1.0, 0.95, 0.8))
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_timer_label)
	_state_label = _label("PARTIDA EN CURSO", 12)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_state_label)
	_alive_label = _label("SUPERVIVIENTES: 10", 13, Color(0.9, 0.7, 0.5))
	_alive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_alive_label)
	_score_label = _label("PUNTOS: 0", 13, Color(0.75, 0.85, 0.95))
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_score_label)
	_danger_label = _label("", 14, Color(0.95, 0.25, 0.2))
	_danger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_danger_label)

	# --- Arma e inventario (arriba derecha) ---
	var right := _panel()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -250
	right.offset_right = -12
	right.offset_top = 12
	add_child(right)
	var rv := VBoxContainer.new()
	right.add_child(rv)
	_weapon_label = _label("ARMA", 15, Color(0.92, 0.88, 0.7))
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(_weapon_label)
	_weight_label = _label("0/0 kg", 12)
	_weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(_weight_label)

	# --- Entorno (abajo derecha) ---
	var env_panel := _panel()
	env_panel.anchor_left = 1.0
	env_panel.anchor_right = 1.0
	env_panel.anchor_top = 1.0
	env_panel.anchor_bottom = 1.0
	env_panel.offset_left = -270
	env_panel.offset_right = -12
	env_panel.offset_top = -64
	env_panel.offset_bottom = -12
	add_child(env_panel)
	_env_label = _label("", 12)
	_env_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	env_panel.add_child(_env_label)

	# --- Interacción (abajo centro) ---
	_prompt_label = _label("", 16, Color(0.98, 0.92, 0.6))
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -260
	_prompt_label.offset_right = 260
	_prompt_label.offset_top = -70
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt_label)

	# --- Notificaciones (izquierda, bajo las necesidades) ---
	_notice_box = VBoxContainer.new()
	_notice_box.position = Vector2(14, 250)
	_notice_box.custom_minimum_size = Vector2(420, 0)
	_notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notice_box)


func _overlay() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := _panel()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	return root


func _overlay_content(root: Control) -> VBoxContainer:
	var center: CenterContainer = root.get_child(0) as CenterContainer
	var panel: PanelContainer = center.get_child(0) as PanelContainer
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


func _build_menu() -> void:
	_menu = _overlay()
	var box := _overlay_content(_menu)
	var title := _label("SUPERVIVENCIA POSTAPOCALÍPTICA", 26, Color(0.95, 0.8, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := _label("Diez supervivientes. Un mundo hostil. Solo uno puede quedar en pie.", 14, Color(0.85, 0.85, 0.8))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(_label("DURACIÓN DE LA PARTIDA", 15, Color(0.9, 0.9, 0.75)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for minutes in SurvivalConfig.DURATIONS_MIN:
		var b := Button.new()
		b.text = "%d MIN" % minutes
		b.custom_minimum_size = Vector2(110, 38)
		b.pressed.connect(func(): _select_duration(int(minutes)))
		row.add_child(b)
		_duration_buttons[minutes] = b
	_select_duration(SurvivalConfig.DEFAULT_DURATION_MIN)
	var start := Button.new()
	start.text = "INICIAR PARTIDA"
	start.custom_minimum_size = Vector2(0, 44)
	start.pressed.connect(func(): start_requested.emit(_duration))
	box.add_child(start)
	var campaign := Button.new()
	campaign.text = "CAMPAÑA WWII (MODO CLÁSICO)"
	campaign.custom_minimum_size = Vector2(0, 34)
	campaign.pressed.connect(func(): campaign_requested.emit())
	box.add_child(campaign)
	var hint := _label("WASD mover · ratón mirar · E recoger · Z beber · X comer · C curar · V medicina\nI inventario · K fabricar · T interactuar · Esc pausa · F5 reiniciar", 12, Color(0.75, 0.75, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _select_duration(minutes: int) -> void:
	_duration = minutes
	for m in _duration_buttons.keys():
		var b: Button = _duration_buttons[m]
		b.disabled = int(m) == minutes


func _build_inventory() -> void:
	_inventory_panel = _overlay()
	var box := _overlay_content(_inventory_panel)
	box.add_child(_label("INVENTARIO  [I] CERRAR", 22, Color(0.95, 0.8, 0.45)))
	_inventory_box = VBoxContainer.new()
	_inventory_box.add_theme_constant_override("separation", 2)
	box.add_child(_inventory_box)
	box.add_child(_label("Botones por objeto: usar · equipar · recargar · instalar módulo · soltar · info\nZ beber · X comer · C curar · V medicina · K fabricar", 12, Color(0.75, 0.75, 0.7)))


func _build_crafting() -> void:
	_craft_panel = _overlay()
	var box := _overlay_content(_craft_panel)
	box.add_child(_label("FABRICACIÓN  [K] CERRAR", 22, Color(0.95, 0.8, 0.45)))
	_craft_box = VBoxContainer.new()
	_craft_box.add_theme_constant_override("separation", 3)
	box.add_child(_craft_box)
	box.add_child(_label("Pulsa el número de la receta para fabricarla (necesita materiales y herramienta).", 12, Color(0.75, 0.75, 0.7)))


func _build_results() -> void:
	_results_panel = _overlay()
	var box := _overlay_content(_results_panel)
	_results_title = _label("RESULTADOS DE LA PARTIDA", 24, Color(0.95, 0.8, 0.45))
	box.add_child(_results_title)
	_results_box = VBoxContainer.new()
	_results_box.add_theme_constant_override("separation", 4)
	box.add_child(_results_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var again := Button.new()
	again.text = "NUEVA PARTIDA"
	again.pressed.connect(func(): new_match_requested.emit())
	row.add_child(again)
	var menu := Button.new()
	menu.text = "MENÚ PRINCIPAL"
	menu.pressed.connect(func(): menu_requested.emit())
	row.add_child(menu)


func _build_pause() -> void:
	_pause_panel = _overlay()
	var box := _overlay_content(_pause_panel)
	box.add_child(_label("PAUSA", 24, Color(0.95, 0.8, 0.45)))
	_pause_box = VBoxContainer.new()
	_pause_box.add_theme_constant_override("separation", 2)
	box.add_child(_pause_box)
	var resume := Button.new()
	resume.text = "REANUDAR"
	resume.pressed.connect(func(): resume_requested.emit())
	box.add_child(resume)
	var restart := Button.new()
	restart.text = "REINICIAR PARTIDA"
	restart.pressed.connect(func(): restart_requested.emit())
	box.add_child(restart)
	var menu := Button.new()
	menu.text = "MENÚ PRINCIPAL"
	menu.pressed.connect(func(): quit_to_menu_requested.emit())
	box.add_child(menu)


## Abre/cierra la pausa (el árbol de escena se pausa desde SurvivalWorld).
func toggle_pause() -> void:
	_pause_panel.visible = not _pause_panel.visible
	if _pause_panel.visible:
		update_pause_list()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func is_paused_panel_open() -> bool:
	return _pause_panel != null and _pause_panel.visible


## Esc abre/cierra la pausa. El HUD procesa siempre (aunque el árbol esté en pausa),
## así que también puede cerrarla.
func _unhandled_input(event) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE and match_ref != null and match_ref.is_active():
		pause_toggle_requested.emit()
		get_viewport().set_input_as_handled()


## Estado de todos los NPC en la pausa: nombre, vida, salud y objetivo.
func update_pause_list() -> void:
	for c in _pause_box.get_children():
		c.queue_free()
	if match_ref == null or match_ref.survivors == null:
		return
	for s in match_ref.survivors.all():
		var sd := s as SurvivorData
		var line := "%s %-18s %s %s" % [
			"▶" if sd.is_player else " ",
			sd.name,
			("VIVO" if sd.is_alive() else "ELIMINADO"),
			("· %d%% salud · %s" % [int(sd.needs.health), sd.goal]) if sd.is_alive() else "",
		]
		var color := Color(0.85, 0.85, 0.75) if sd.is_alive() else Color(0.55, 0.5, 0.45)
		if sd.is_player:
			color = Color(0.95, 0.85, 0.55)
		_pause_box.add_child(_label(line, 12, color))
	# Etapa 19: estado de infección de cada superviviente.
	if match_ref.infection != null:
		var counts: Dictionary = match_ref.infection.counts()
		_pause_box.add_child(_label("INFECCIÓN: %d sanos · %d expuestos · %d infectados · %d sintomáticos · %d transformando · %d mutantes" % [
			int(counts.sanos), int(counts.expuestos), int(counts.infectados),
			int(counts.sintomaticos), int(counts.transformando), int(counts.mutantes)],
			12, Color(0.85, 0.6, 0.55)))
	# Clasificación de mutantes (puntuación por eventos únicos).
	var board: Array = match_ref.mutant_leaderboard()
	if not board.is_empty():
		_pause_box.add_child(_label("MUTANTES", 13, Color(0.85, 0.7, 0.5)))
		var shown := 0
		for row in board:
			if shown >= 5:
				break
			_pause_box.add_child(_label("  #%d %s · %d pts · %d mordidas · %d infecciones · %d conversiones" % [
				int(row.position), String(row.mutant), int(row.score), int(row.bites),
				int(row.infections), int(row.conversions)], 12, Color(0.8, 0.65, 0.6)))
			shown += 1


func hide_all_overlays() -> void:
	for panel in [_menu, _inventory_panel, _craft_panel, _results_panel, _pause_panel]:
		if panel != null:
			panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------------------
# API en juego
# ---------------------------------------------------------------------------

func bind_match(m: SurvivalMatch) -> void:
	match_ref = m


func _process(_delta: float) -> void:
	if match_ref == null or match_ref.player_data == null or match_ref.survivors == null:
		return
	if match_ref.state != SurvivalMatch.State.ACTIVE_MATCH and match_ref.state != SurvivalMatch.State.FINAL_SURVIVAL:
		return
	var pd := match_ref.player_data
	for entry in pd.needs.bars():
		var key := String(entry.key)
		if _bars.has(key):
			(_bars[key].bar as ProgressBar).value = float(entry.value)
	var flags := pd.needs.status_flags()
	# Etapa de la infección transmisible (mordidas), no solo la barra numérica.
	var infection_text := ""
	if match_ref.infection != null and match_ref.infection.has(pd.id):
		var stage := match_ref.infection.stage_of(pd.id)
		if stage > InfectionSystem.Stage.HEALTHY and stage < InfectionSystem.Stage.MUTANT:
			infection_text = "INFECCIÓN: %s" % InfectionSystem.STAGE_NAMES[stage]
			flags.push_front(infection_text)
	_status_label.text = ", ".join(flags) if not flags.is_empty() else "ESTABLE"
	_timer_label.text = match_ref.timer_text()
	_state_label.text = match_ref.state_name()
	_alive_label.text = "SUPERVIVIENTES: %d / %d" % [match_ref.alive_count(), match_ref.total_survivors()]
	_score_label.text = "PUNTOS: %d" % int(match_ref.scoring.total_for(pd.id))
	var sector := match_ref.sector_manager.current_sector if match_ref.sector_manager != null else ""
	var zone: Dictionary = match_ref.layout.get("zones", {}).get(sector, {})
	_sector_label.text = String(zone.get("name", sector.to_upper()))
	# POI más cercano: nombre del edificio y distancia (orienta la exploración).
	var poi := match_ref.nearest_poi(pd.agent.global_position) if pd.agent != null else {}
	_poi_label.text = ("%s · %d m" % [String(poi.label).to_upper(), int(poi.distance)]) if not poi.is_empty() else ""
	_env_label.text = match_ref.environment.summary() if match_ref.environment != null else ""
	if match_ref.player != null and is_instance_valid(match_ref.player) and match_ref.player.weapon_system != null:
		var ws: WeaponSystem = match_ref.player.weapon_system
		_weapon_label.text = "%s\n%d / %d" % [ws.get_weapon_name().to_upper(), ws.get_ammo(), ws.get_reserve()] if ws.is_armed() else "DESARMADO"
	_weight_label.text = "%.1f / %.1f kg · %d objetos" % [pd.inventory.used_weight(), pd.inventory.effective_capacity(), pd.inventory.slots.size()]
	_prompt_label.text = match_ref.player_link.get_interaction_text() if match_ref.player_link != null else ""
	var threat = match_ref.mutants.nearest(pd.agent.global_position, 20.0) if match_ref.mutants != null and pd.agent != null else null
	_danger_label.text = "⚠ PELIGRO MUTANTE" if threat != null else ""


func show_notice(text: String) -> void:
	var l := _label(text, 14, Color(0.98, 0.9, 0.65))
	_notice_box.add_child(l)
	var tween := create_tween()
	tween.tween_interval(3.5)
	tween.tween_property(l, "modulate:a", 0.0, 1.0)
	tween.tween_callback(l.queue_free)


func show_main_menu() -> void:
	hide_all_overlays()
	_menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_menu() -> void:
	_menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle_panel(panel: String) -> void:
	if panel == "inventario":
		if _inventory_panel.visible:
			_inventory_panel.visible = false
			return
		hide_other_panels(_inventory_panel)
		update_inventory(match_ref.player_data if match_ref != null else null)
		_inventory_panel.visible = true
	elif panel == "fabricacion":
		if _craft_panel.visible:
			_craft_panel.visible = false
			return
		hide_other_panels(_craft_panel)
		update_crafting()
		_craft_panel.visible = true
	panel_toggled.emit(panel)


func hide_other_panels(keep: Control) -> void:
	for p in [_inventory_panel, _craft_panel]:
		if p != null and p != keep:
			p.visible = false


func is_panel_open() -> bool:
	return (_inventory_panel != null and _inventory_panel.visible) or (_craft_panel != null and _craft_panel.visible)


## Panel abierto actualmente ("" si ninguno).
func current_panel() -> String:
	if _inventory_panel != null and _inventory_panel.visible:
		return "inventario"
	if _craft_panel != null and _craft_panel.visible:
		return "fabricacion"
	return ""


func update_inventory(data: SurvivorData) -> void:
	for c in _inventory_box.get_children():
		c.queue_free()
	if data == null:
		return
	_inventory_box.add_child(_label("Peso: %.1f / %.1f kg" % [data.inventory.used_weight(), data.inventory.effective_capacity()], 14))
	var by_cat: Dictionary = {}
	for id in data.inventory.slots.keys():
		var cat := int(SurvivalItemDB.get_item(String(id)).get("cat", 0))
		if not by_cat.has(cat):
			by_cat[cat] = []
		by_cat[cat].append(id)
	for cat in by_cat.keys():
		_inventory_box.add_child(_label(SurvivalItemDB.category_name(int(cat)).to_upper(), 13, Color(0.85, 0.8, 0.6)))
		for id in by_cat[cat]:
			var slot: Dictionary = data.inventory.slots[id]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var line := "%s x%d · %.2f kg" % [SurvivalItemDB.display_name(String(id)), int(slot.qty), SurvivalItemDB.weight_of(String(id)) * int(slot.qty)]
			var info := _label(line, 12)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			for action in _actions_for(String(id)):
				var b := Button.new()
				b.text = String(action.label).to_upper()
				b.disabled = not bool(action.enabled)
				b.tooltip_text = String(action.reason)
				var action_id := String(action.id)
				var item_id := String(id)
				b.pressed.connect(func(): _on_inventory_action(action_id, item_id))
				row.add_child(b)
			_inventory_box.add_child(row)
	if data.inventory.equipped_weapon != "":
		_inventory_box.add_child(_label("Arma equipada: %s · %d balas cargadas" % [
			SurvivalItemDB.display_name(data.inventory.equipped_weapon),
			int(data.inventory.loaded_ammo.get(data.inventory.equipped_weapon, 0))], 13, Color(0.85, 0.8, 0.6)))
	# Módulos instalados en el arma equipada: se pueden retirar (Etapa 20).
	if data.inventory.equipped_weapon != "" and match_ref != null and match_ref.weapon_mods != null:
		var mods: Dictionary = match_ref.weapon_mods.mods_of(data.inventory.equipped_weapon)
		if not mods.is_empty():
			_inventory_box.add_child(_label("MÓDULOS INSTALADOS", 13, Color(0.85, 0.8, 0.6)))
			for slot in mods.keys():
				var mod_row := HBoxContainer.new()
				mod_row.add_theme_constant_override("separation", 6)
				var mod_info := _label("%s: %s" % [String(slot), SurvivalItemDB.display_name(String(mods[slot]))], 12)
				mod_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				mod_row.add_child(mod_info)
				var remove_btn := Button.new()
				remove_btn.text = "QUITAR"
				var slot_id := String(slot)
				remove_btn.pressed.connect(func():
					match_ref.remove_mod_for_player(slot_id)
					update_inventory(match_ref.player_data))
				mod_row.add_child(remove_btn)
				_inventory_box.add_child(mod_row)
	# Objetos cercanos en el mundo: se recogen con un botón real.
	if match_ref != null:
		var near: Array = match_ref.near_items()
		if not near.is_empty():
			_inventory_box.add_child(_label("OBJETOS CERCANOS", 13, Color(0.85, 0.8, 0.6)))
			for pickup in near:
				if not is_instance_valid(pickup):
					continue
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 6)
				var info := _label("%s x%d" % [SurvivalItemDB.display_name(String(pickup.item_id)), int(pickup.qty)], 12)
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(info)
				var b := Button.new()
				b.text = "RECOGER"
				var target: SurvivalPickup = pickup
				b.pressed.connect(func(): _on_collect(target))
				row.add_child(b)
				_inventory_box.add_child(row)


func _actions_for(item_id: String) -> Array:
	if match_ref == null:
		return []
	return match_ref.inventory_actions(item_id)


func _on_inventory_action(action: String, item_id: String) -> void:
	if match_ref == null:
		return
	match_ref.inventory_action(action, item_id)
	update_inventory(match_ref.player_data)


func _on_collect(pickup: SurvivalPickup) -> void:
	if match_ref == null:
		return
	match_ref.collect_item(pickup)
	update_inventory(match_ref.player_data)


func update_crafting() -> void:
	for c in _craft_box.get_children():
		c.queue_free()
	if match_ref == null or match_ref.crafting == null or match_ref.player_data == null:
		return
	var ids := CraftingSystem.recipe_ids()
	for i in range(ids.size()):
		var recipe := CraftingSystem.get_recipe(String(ids[i]))
		var check := CraftingSystem.can_craft(String(ids[i]), match_ref.player_data.inventory)
		var inputs: Array = []
		for item_id in (recipe.inputs as Dictionary).keys():
			inputs.append("%s x%d" % [SurvivalItemDB.display_name(String(item_id)), int(recipe.inputs[item_id])])
		var color := Color(0.7, 0.9, 0.7) if bool(check.ok) else Color(0.65, 0.6, 0.55)
		_craft_box.add_child(_label("%d. %s ← %s%s" % [i + 1, String(recipe.name), ", ".join(inputs), "" if bool(check.ok) else "  (faltan)"], 13, color))


func show_results(results: Array, player_id: String = "") -> void:
	hide_all_overlays()
	_results_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# El panel en vivo deja de mentir: la partida ha terminado.
	if _timer_label != null:
		_timer_label.text = "FIN"
		_state_label.text = "PARTIDA TERMINADA"
		_danger_label.text = ""
		_prompt_label.text = ""
	# Título de victoria/derrota según el puesto del jugador.
	if _results_title != null and not results.is_empty():
		var winner_id := String(results[0].id)
		var player_row: Dictionary = {}
		for row in results:
			if String(row.id) == player_id:
				player_row = row
				break
		if winner_id == player_id:
			_results_title.text = "VICTORIA"
		elif not player_row.is_empty() and bool(player_row.alive):
			_results_title.text = "SUPERVIVISTE"
		else:
			_results_title.text = "DERROTA"
	for c in _results_box.get_children():
		c.queue_free()
	if results.is_empty():
		return
	var winner: Dictionary = results[0]
	_results_box.add_child(_label("GANADOR: %s" % String(winner.name).to_upper(), 20, Color(0.95, 0.85, 0.5)))
	for row in results:
		var origins: Dictionary = row.origins
		var line := "%d. %-18s  %6.1f pts   [mapa %d · supervivientes %d]" % [
			int(row.position), String(row.name), float(row.score), int(origins.mapa), int(origins.supervivientes)]
		_results_box.add_child(_label(line, 13, Color(0.85, 0.85, 0.75) if bool(row.alive) else Color(0.65, 0.6, 0.55)))
	var detail := ""
	for kind in results[0].breakdown.keys():
		detail += "%s %+.0f  " % [kind, float(results[0].breakdown[kind])]
	_results_box.add_child(_label("Desglose del ganador: " + detail, 11, Color(0.7, 0.7, 0.6)))
