class_name GameHUD
extends CanvasLayer
## HUD de combate de WWII Combat (Etapa 08.2).
## Barra de vida, arma/munición, mirilla dinámica, marcador de impacto, recarga,
## viñeta de daño, avisos de misión y mensajes breves. Todo por código y en español.

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv) * 1.42;
	float v = smoothstep(0.34, 1.0, d);
	COLOR = vec4(0.42, 0.02, 0.02, v * intensity);
}
"""

var player: CharacterBody3D
var _title_label: Label
var _objective_label: Label
var _health_fill: ColorRect
var _health_label: Label
var _weapon_label: Label
var _ammo_label: Label
var _reload_label: Label
var _reload_fill: ColorRect
var _reload_bg: ColorRect
var _grenade_label: Label
var _hint_label: Label
var _sector_label: Label
var _prompt_label: Label
var _banner_label: Label
var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _cross_root: Control
var _bars: Array[ColorRect] = []
var _hit_ticks: Array[ColorRect] = []
var _hit_time := 0.0
var _hit_kill := false
var _damage_alpha := 0.0
var _banner_time := 0.0
var _banner_hold := false
var _health_shown := 100.0
var _font: SystemFont


func _ready() -> void:
	layer = 5
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])
	_build()
	# El HUD nunca debe consumir entrada: si algún Control queda con mouse_filter STOP,
	# con el ratón capturado (centrado en pantalla) se tragaría los eventos de mirada.
	_ignore_mouse_recursive(self)


func _ignore_mouse_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_recursive(child)


func _make_label(text: String, size: int, color: Color = Color(0.95, 0.92, 0.82)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _build() -> void:
	var root := Control.new()
	root.name = "Raiz"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Viñeta de daño (debajo de todo).
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = shader
	_vignette.material = _vignette_mat
	root.add_child(_vignette)

	# Panel superior izquierdo: misión, objetivo y salud.
	var left_panel := ColorRect.new()
	left_panel.color = Color(0.03, 0.04, 0.03, 0.42)
	left_panel.position = Vector2(16, 14)
	left_panel.size = Vector2(350, 118)
	left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_panel)
	_title_label = _make_label("WWII COMBAT | LEGACY EDITION", 17, Color(0.98, 0.86, 0.55))
	_title_label.position = Vector2(26, 20)
	root.add_child(_title_label)
	_objective_label = _make_label("OBJETIVO", 15)
	_objective_label.position = Vector2(26, 48)
	root.add_child(_objective_label)
	var health_bg := ColorRect.new()
	health_bg.color = Color(0.08, 0.08, 0.08, 0.85)
	health_bg.position = Vector2(26, 82)
	health_bg.size = Vector2(232, 18)
	root.add_child(health_bg)
	_health_fill = ColorRect.new()
	_health_fill.color = Color(0.52, 0.68, 0.34)
	_health_fill.position = Vector2(2, 2)
	_health_fill.size = Vector2(228, 14)
	health_bg.add_child(_health_fill)
	_health_label = _make_label("SALUD 100", 14)
	_health_label.position = Vector2(266, 81)
	root.add_child(_health_label)

	# Panel superior derecho: arma, munición, recarga y granadas.
	var right_panel := ColorRect.new()
	right_panel.color = Color(0.03, 0.04, 0.03, 0.42)
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.offset_left = -286
	right_panel.offset_top = 14
	right_panel.offset_right = -16
	right_panel.offset_bottom = 136
	right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_panel)
	_weapon_label = _make_label("Kar98k", 17, Color(0.98, 0.86, 0.55))
	_weapon_label.anchor_left = 1.0
	_weapon_label.anchor_right = 1.0
	_weapon_label.offset_left = -276
	_weapon_label.offset_right = -26
	_weapon_label.offset_top = 20
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_weapon_label)
	_ammo_label = _make_label("5 / 25", 34)
	_ammo_label.anchor_left = 1.0
	_ammo_label.anchor_right = 1.0
	_ammo_label.offset_left = -276
	_ammo_label.offset_right = -26
	_ammo_label.offset_top = 44
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_ammo_label)
	_grenade_label = _make_label("GRANADAS x3", 13)
	_grenade_label.anchor_left = 1.0
	_grenade_label.anchor_right = 1.0
	_grenade_label.offset_left = -276
	_grenade_label.offset_right = -26
	_grenade_label.offset_top = 112
	_grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_grenade_label)
	_reload_bg = ColorRect.new()
	_reload_bg.color = Color(0.08, 0.08, 0.08, 0.85)
	_reload_bg.anchor_left = 1.0
	_reload_bg.anchor_right = 1.0
	_reload_bg.offset_left = -276
	_reload_bg.offset_right = -26
	_reload_bg.offset_top = 102
	_reload_bg.offset_bottom = 110
	_reload_bg.visible = false
	root.add_child(_reload_bg)
	_reload_fill = ColorRect.new()
	_reload_fill.color = Color(0.95, 0.72, 0.30)
	_reload_fill.position = Vector2(1, 1)
	_reload_fill.size = Vector2(0, 6)
	_reload_bg.add_child(_reload_fill)
	_reload_label = _make_label("RECARGANDO", 12, Color(0.98, 0.86, 0.55))
	_reload_label.anchor_left = 1.0
	_reload_label.anchor_right = 1.0
	_reload_label.offset_left = -276
	_reload_label.offset_right = -26
	_reload_label.offset_top = 84
	_reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reload_label.visible = false
	root.add_child(_reload_label)

	# Mirilla dinámica en el centro.
	_cross_root = Control.new()
	_cross_root.anchor_left = 0.5
	_cross_root.anchor_right = 0.5
	_cross_root.anchor_top = 0.5
	_cross_root.anchor_bottom = 0.5
	_cross_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cross_root)
	var center := ColorRect.new()
	center.color = Color(0.96, 0.95, 0.9, 0.9)
	center.position = Vector2(-1.5, -1.5)
	center.size = Vector2(3, 3)
	_cross_root.add_child(center)
	for i in range(4):
		var bar := ColorRect.new()
		bar.color = Color(0.96, 0.95, 0.9, 0.88)
		bar.size = Vector2(2, 9) if i < 2 else Vector2(9, 2)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cross_root.add_child(bar)
		_bars.append(bar)
	for i in range(4):
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.95)
		tick.size = Vector2(2, 9)
		tick.pivot_offset = Vector2(1, 4.5)
		tick.position = Vector2(-1, -4.5)
		tick.rotation_degrees = 45.0 if i % 2 == 0 else -45.0
		tick.visible = false
		_cross_root.add_child(tick)
		_hit_ticks.append(tick)

	# Aviso central (misión / avisos breves).
	_banner_label = _make_label("", 26, Color(0.98, 0.88, 0.55))
	_banner_label.anchor_right = 1.0
	_banner_label.offset_top = 112
	_banner_label.offset_bottom = 160
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.modulate.a = 0.0
	root.add_child(_banner_label)

	# Sector actual (arriba, centrado).
	_sector_label = _make_label("SECTOR", 14, Color(0.92, 0.90, 0.82))
	_sector_label.anchor_left = 0.5
	_sector_label.anchor_right = 0.5
	_sector_label.offset_left = -240
	_sector_label.offset_right = 240
	_sector_label.offset_top = 14
	_sector_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_sector_label)

	# Indicador de interacción, justo debajo de la mirilla.
	_prompt_label = _make_label("", 15, Color(0.98, 0.93, 0.75))
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 0.5
	_prompt_label.anchor_bottom = 0.5
	_prompt_label.offset_left = -280
	_prompt_label.offset_right = 280
	_prompt_label.offset_top = 34
	_prompt_label.offset_bottom = 60
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt_label)

	# Ayuda de controles y estado de ajustes.
	_hint_label = _make_label("WASD MOVER · SHIFT CORRER · ESPACIO SALTAR · CLIC DISPARAR · CLIC DER. APUNTAR · R RECARGAR · 1-5 ARMA · G GRANADA", 13)
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.anchor_right = 1.0
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -10
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.modulate = Color(1, 1, 1, 0.82)
	root.add_child(_hint_label)


func bind_player(p: CharacterBody3D) -> void:
	player = p
	player.health_changed.connect(_on_health_changed)
	player.damaged.connect(_on_damaged)
	player.hit_confirmed.connect(_on_hit_confirmed)
	player.weapon_changed.connect(_on_weapon_changed)
	player.notice.connect(show_banner)
	player.ammo_changed.connect(func(_c, _r): pass)
	player.died.connect(func(): show_banner("HAS CAÍDO", Color(0.9, 0.25, 0.2), 999.0))
	_on_health_changed(player.health)
	_on_weapon_changed(player.weapon_system.get_weapon_name())
	_health_shown = float(player.health)


func set_mission_title(title: String) -> void:
	_title_label.text = title


func set_objective(text: String) -> void:
	_objective_label.text = text


func set_sector_name(text: String) -> void:
	if _sector_label:
		_sector_label.text = "SECTOR: " + text


func _on_health_changed(value: int) -> void:
	_health_label.text = "SALUD %d" % value


func _on_damaged(amount: int) -> void:
	_damage_alpha = minf(_damage_alpha + 0.38 + float(amount) * 0.02, 1.0)


func _on_hit_confirmed(killed: bool) -> void:
	_hit_time = 0.22 if killed else 0.14
	_hit_kill = killed
	for tick in _hit_ticks:
		tick.color = Color(1.0, 0.32, 0.24, 0.98) if killed else Color(1, 1, 1, 0.95)


func _on_weapon_changed(display_name: String) -> void:
	_weapon_label.text = display_name.to_upper()


## Muestra un aviso centrado; duration <= 0 usa 1.6 s. duration >= 900 lo mantiene fijo.
func show_banner(text: String, color: Color = Color(0.98, 0.88, 0.55), duration: float = 0.0) -> void:
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", color)
	_banner_hold = duration >= 900.0
	_banner_time = 1.6 if duration <= 0.0 else duration
	_banner_label.modulate.a = 1.0


func clear_banner() -> void:
	_banner_hold = false
	_banner_time = 0.0
	_banner_label.modulate.a = 0.0


## Pausa desde el HUD: al estar en PROCESS_MODE_ALWAYS sigue recibiendo ESC
## aunque el resto del árbol esté pausado (si no, no se podría reanudar).
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		var pausing := not get_tree().paused
		get_tree().paused = pausing
		if pausing:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			show_banner("PAUSA — ESC PARA SEGUIR", Color(0.95, 0.92, 0.82), 999.0)
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			clear_banner()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	# Indicador de interacción (E para recoger suministros).
	var prompt := ""
	if player.has_method("get_interaction_text"):
		prompt = player.get_interaction_text()
	_prompt_label.text = prompt
	_prompt_label.visible = prompt != ""
	# Aviso si el ratón no está capturado: el juego no recibe mirada ni clics.
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_hint_label.text = "CLIC PARA JUGAR · ESC PAUSA · F5 REINICIAR"
		_hint_label.modulate = Color(1.0, 0.85, 0.4, 0.95)
	else:
		_hint_label.text = "WASD MOVER · SHIFT CORRER · CTRL AGACHARSE · ESPACIO SALTAR · CLIC DISPARAR · CLIC DER. APUNTAR · R RECARGAR · E RECOGER · 1-5 ARMA · G GRANADA"
		_hint_label.modulate = Color(1, 1, 1, 0.82)
	# Salud suavizada.
	var max_hp := float(player.max_health)
	_health_shown = lerpf(_health_shown, float(player.health), clampf(delta * 8.0, 0.0, 1.0))
	var ratio := clampf(_health_shown / maxf(max_hp, 1.0), 0.0, 1.0)
	_health_fill.size.x = 228.0 * ratio
	_health_fill.color = Color(0.52, 0.68, 0.34) if ratio > 0.5 else (Color(0.86, 0.64, 0.25) if ratio > 0.25 else Color(0.78, 0.22, 0.18))
	_health_label.text = "SALUD %d" % player.health

	var ws: WeaponSystem = player.weapon_system
	if ws == null:
		return
	_ammo_label.text = "%d / %d" % [ws.get_ammo(), ws.get_reserve()]
	if ws.is_grenade():
		_ammo_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.45))
	else:
		_ammo_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	_grenade_label.text = "GRANADAS x%d" % ws.get_grenade_count()
	var reloading := ws.is_reloading()
	_reload_bg.visible = reloading
	_reload_label.visible = reloading
	if reloading:
		_reload_fill.size.x = 248.0 * ws.get_reload_progress()

	# Mirilla dinámica: se oculta al apuntar (ADS), recargar, cambiar o si está muerto.
	var show_cross: bool = not ws.is_ads() and not ws.is_reloading() and not ws.is_switching() \
		and not ws.is_grenade() and not player.is_dead() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_cross_root.visible = true
	for b in _bars:
		b.visible = show_cross
	var gap := ws.get_crosshair_gap()
	if show_cross:
		_bars[0].position = Vector2(-1, -gap - 9.0)
		_bars[1].position = Vector2(-1, gap)
		_bars[2].position = Vector2(-gap - 9.0, -1)
		_bars[3].position = Vector2(gap, -1)

	if _hit_time > 0.0:
		_hit_time -= delta
		var spread := 10.0 if _hit_kill else 8.0
		var tick_positions := [
			Vector2(-spread, -spread), Vector2(spread, -spread),
			Vector2(-spread, spread), Vector2(spread, spread),
		]
		var angles := [-45.0, 45.0, 45.0, -45.0]
		for i in range(4):
			_hit_ticks[i].visible = true
			_hit_ticks[i].position = tick_positions[i]
			_hit_ticks[i].rotation_degrees = angles[i]
	else:
		for tick in _hit_ticks:
			tick.visible = false

	# Viñeta de daño.
	_damage_alpha = maxf(0.0, _damage_alpha - delta * 1.15)
	_vignette_mat.set_shader_parameter("intensity", _damage_alpha)

	# Avisos.
	if _banner_time > 0.0 and not _banner_hold:
		_banner_time -= delta
		if _banner_time < 0.45:
			_banner_label.modulate.a = clampf(_banner_time / 0.45, 0.0, 1.0)
		if _banner_time <= 0.0:
			_banner_label.modulate.a = 0.0
