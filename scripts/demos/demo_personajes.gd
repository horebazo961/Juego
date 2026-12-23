extends Node3D
## demo_personajes.gd — Escena de demostración de la Etapa 08.2.
## Muestra a los dos personajes (aliado con ReconScout.glb como marcador provisional y
## eje con Rifleman.glb) recorriendo Idle → Walk → Run → Aim → Fire → Reload → Hit → Death
## con la máquina de estados y los clips reales disponibles en los GLB.
## Limitación conocida y documentada: los modelos Gobkit son chibi (marcadores CC0),
## no soldados realistas definitivos; no traen clip real de recarga y el gesto Special
## se usa como sustituto visual de la recarga en la demo.

const PHASES: Array = [
	{"id": "idle", "name": "EN REPOSO", "sub": "Idle", "dur": 1.6},
	{"id": "walk", "name": "CAMINANDO", "sub": "Walk (acelerado hacia la cámara)", "dur": 2.0},
	{"id": "run", "name": "CORRIENDO", "sub": "Run (vuelve a su puesto)", "dur": 1.8},
	{"id": "aim", "name": "APUNTANDO", "sub": "Aim — clip real Attack (Gobkit no tiene Aim)", "dur": 1.7},
	{"id": "fire", "name": "DISPARANDO", "sub": "Fire — reinicio rápido de Attack", "dur": 1.7},
	{"id": "reload", "name": "RECARGANDO", "sub": "Reload — clip Special como gesto provisional (no hay clip real)", "dur": 1.7},
	{"id": "hit", "name": "IMPACTO RECIBIDO", "sub": "Hit — reacción de daño y vuelta automática", "dur": 1.4},
	{"id": "death", "name": "CAÍDO", "sub": "Death — una sola vez, no se reinicia", "dur": 2.6},
]

const WALK_SPEED := 1.75
const RUN_SPEED := 5.2
const WALK_ADVANCE := 1.4
const RUN_BACK := 1.6
const HOME_Z := 0.15
const ACTORS: Array = [
	{
		"label": "ALIADO · ReconScout.glb (marcador provisional)",
		"path": "res://assets/models/characters/ReconScout.glb",
		"faction": HumanoidRig.Faction.ALLIED,
		"x": -1.25,
		"tint": Color(0.78, 0.86, 0.72),
	},
	{
		"label": "EJE · Rifleman.glb (marcador provisional)",
		"path": "res://assets/models/characters/Rifleman.glb",
		"faction": HumanoidRig.Faction.AXIS,
		"x": 1.25,
		"tint": Color(0.92, 0.82, 0.70),
	},
]

var _actors: Array = []
var _phase := -1
var _phase_t := 0.0
var _fire_timer := 0.0
var _ui_phase: Label
var _ui_sub: Label
var _ui_bar: ColorRect
var _restarting := false


func _ready() -> void:
	randomize()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_stage()
	_build_environment()
	_build_actors()
	_build_ui()
	_enter_phase(0)


# ---------------------------------------------------------------------------
# Escenario mínimo de presentación
# ---------------------------------------------------------------------------

func _textured_mat(file: String, tint: Color, tile: Vector3, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/world/" + file)
	m.albedo_color = tint
	m.uv1_scale = tile
	m.roughness = roughness
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_stage() -> void:
	var stage := Node3D.new()
	stage.name = "Escenario"
	add_child(stage)
	var cobble := _textured_mat("cobblestone_02.jpg", Color(0.92, 0.9, 0.86), Vector3(5, 5, 1))
	var plaster := _textured_mat("damaged_plaster.jpg", Color(0.82, 0.78, 0.70), Vector3(4, 2, 1))
	var bricks := _textured_mat("brick_wall_005.jpg", Color(0.80, 0.72, 0.64), Vector3(2, 2, 1))
	var wood := _textured_mat("wood_planks.jpg", Color(0.72, 0.58, 0.44), Vector3(1.5, 1.5, 1))
	var roof := _textured_mat("clay_roof_tiles.jpg", Color(0.80, 0.58, 0.48), Vector3(3, 1.5, 1))
	# Suelo, pared del fondo, franja de ladrillo y tejadillo.
	_add_box(stage, Vector3(0, -0.15, 0), Vector3(16, 0.3, 15), cobble)
	_add_box(stage, Vector3(0, 2.2, -4.6), Vector3(16, 4.4, 0.5), plaster)
	_add_box(stage, Vector3(0, 0.45, -4.3), Vector3(16, 0.9, 0.14), bricks)
	_add_box(stage, Vector3(0, 4.55, -4.55), Vector3(16.4, 0.22, 1.2), roof)
	# Cajas y barriles a los lados para dar profundidad.
	for sx in [-1.0, 1.0]:
		_add_box(stage, Vector3(sx * 4.3, 0.45, -2.6), Vector3(1.1, 0.9, 1.1), wood, sx * 0.18)
		_add_box(stage, Vector3(sx * 4.5, 0.38, -1.4), Vector3(0.8, 0.76, 0.8), wood, sx * -0.25)
		_add_box(stage, Vector3(sx * 5.6, 0.55, -3.2), Vector3(1.2, 1.1, 1.2), wood, sx * 0.1)
		_add_box(stage, Vector3(sx * 6.9, 2.6, -3.9), Vector3(0.9, 3.2, 0.9), plaster, 0)
	# Un par de sacos de arena junto a la pared.
	var sand := _textured_mat("concrete_wall_005.jpg", Color(0.74, 0.64, 0.46), Vector3(2, 2, 1))
	for i in range(5):
		var sb := CapsuleMesh.new()
		sb.radius = 0.5
		sb.height = 2.0
		sb.radial_segments = 8
		sb.rings = 3
		var mi := MeshInstance3D.new()
		mi.mesh = sb
		mi.material_override = sand
		mi.position = Vector3(-3.1 + i * 0.58, 0.13 + 0.02 * (i % 2), -3.55)
		mi.rotation.z = PI * 0.5
		mi.scale = Vector3(0.23, 0.36, 0.19)
		stage.add_child(mi)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.27, 0.34)
	sm.sky_horizon_color = Color(0.62, 0.56, 0.47)
	sm.ground_horizon_color = Color(0.45, 0.41, 0.35)
	sm.ground_bottom_color = Color(0.16, 0.15, 0.13)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.62, 0.68)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.54, 0.52)
	env.fog_light_energy = 0.6
	env.fog_density = 0.008
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.90, 0.78)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-2.5, 2.4, 2.6)
	fill.light_color = Color(0.78, 0.84, 1.0)
	fill.light_energy = 0.55
	fill.omni_range = 9.0
	fill.shadow_enabled = false
	add_child(fill)

	var cam := Camera3D.new()
	cam.name = "CamaraDemo"
	cam.fov = 52.0
	cam.far = 80.0
	cam.position = Vector3(0.0, 1.55, 5.1)
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.02, -0.25))
	cam.current = true


# ---------------------------------------------------------------------------
# Personajes
# ---------------------------------------------------------------------------

func _build_actors() -> void:
	for info in ACTORS:
		var body := CharacterBody3D.new()
		body.name = "Actor_" + str(info.faction)
		body.position = Vector3(float(info.x), 0.02, HOME_Z)
		body.rotation.y = PI  # miran hacia la cámara (+Z)
		add_child(body)

		var adapter := CharacterAdapter.new()
		adapter.name = "CharacterAdapter"
		adapter.glb_scale = 13.0
		adapter.glb_yaw_offset = PI
		body.add_child(adapter)
		adapter.setup(body, int(info.faction), 1.0, str(info.path))

		var tag := Label3D.new()
		tag.name = "Etiqueta"
		tag.text = str(info.label)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 34
		tag.pixel_size = 0.0026
		tag.outline_size = 10
		tag.outline_modulate = Color(0, 0, 0, 0.9)
		tag.modulate = info.tint
		tag.position = Vector3(float(info.x), 2.42, HOME_Z)
		tag.no_depth_test = false
		add_child(tag)

		var state_tag := Label3D.new()
		state_tag.name = "Estado"
		state_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		state_tag.font_size = 30
		state_tag.pixel_size = 0.0024
		state_tag.outline_size = 10
		state_tag.outline_modulate = Color(0, 0, 0, 0.9)
		state_tag.modulate = Color(0.98, 0.88, 0.58)
		state_tag.position = Vector3(float(info.x), 2.12, HOME_Z)
		add_child(state_tag)

		_actors.append({
			"body": body, "adapter": adapter, "tag": tag, "state_tag": state_tag,
			"home": Vector3(float(info.x), 0.02, HOME_Z), "info": info,
		})


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])

	var title := Label.new()
	title.text = "WWII COMBAT · DEMO DE PERSONAJES · ETAPA 08.2"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 6)
	title.position = Vector2(28, 18)
	layer.add_child(title)

	_ui_phase = Label.new()
	_ui_phase.add_theme_font_override("font", font)
	_ui_phase.add_theme_font_size_override("font_size", 34)
	_ui_phase.add_theme_color_override("font_color", Color(0.97, 0.95, 0.9))
	_ui_phase.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_ui_phase.add_theme_constant_override("outline_size", 7)
	_ui_phase.anchor_right = 1.0
	_ui_phase.offset_top = 64
	_ui_phase.offset_bottom = 108
	_ui_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_ui_phase)

	_ui_sub = Label.new()
	_ui_sub.add_theme_font_override("font", font)
	_ui_sub.add_theme_font_size_override("font_size", 18)
	_ui_sub.add_theme_color_override("font_color", Color(0.86, 0.85, 0.8))
	_ui_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_ui_sub.add_theme_constant_override("outline_size", 5)
	_ui_sub.anchor_right = 1.0
	_ui_sub.offset_top = 112
	_ui_sub.offset_bottom = 140
	_ui_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_ui_sub)

	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.5)
	bar_bg.anchor_left = 0.5
	bar_bg.anchor_right = 0.5
	bar_bg.anchor_top = 1.0
	bar_bg.anchor_bottom = 1.0
	bar_bg.offset_left = -220
	bar_bg.offset_right = 220
	bar_bg.offset_top = -62
	bar_bg.offset_bottom = -54
	layer.add_child(bar_bg)
	_ui_bar = ColorRect.new()
	_ui_bar.color = Color(0.95, 0.72, 0.30)
	_ui_bar.position = Vector2(1, 1)
	_ui_bar.size = Vector2(0, 6)
	bar_bg.add_child(_ui_bar)

	var note := Label.new()
	note.text = "Marcadores Gobkit CC0 (chibi): no son soldados realistas definitivos. Aim/Fire usan Attack; Reload usa el gesto Special como sustituto. La escena se repite automáticamente."
	note.add_theme_font_override("font", font)
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(0.86, 0.86, 0.82))
	note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	note.add_theme_constant_override("outline_size", 4)
	note.anchor_top = 1.0
	note.anchor_bottom = 1.0
	note.anchor_right = 1.0
	note.offset_top = -42
	note.offset_bottom = -14
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(note)


# ---------------------------------------------------------------------------
# Ciclo de demostración
# ---------------------------------------------------------------------------

func _enter_phase(index: int) -> void:
	_phase = index
	_phase_t = 0.0
	_fire_timer = 0.0
	var phase: Dictionary = PHASES[index]
	_ui_phase.text = str(phase.name)
	_ui_sub.text = str(phase.sub)
	for a in _actors:
		var adapter: CharacterAdapter = a.adapter
		var state_tag: Label3D = a.state_tag
		state_tag.text = "%s · %s" % [str(a.info.label).get_slice("·", 0).strip_edges(), str(phase.name)]
		match str(phase.id):
			"idle":
				adapter.play_aim(false)
				adapter.sync_locomotion(0.016, Vector3.ZERO, true)
			"walk":
				adapter.play_aim(false)
			"run":
				adapter.play_aim(false)
			"aim":
				adapter.play_aim(false)
				adapter.sync_locomotion(0.016, Vector3.ZERO, true)
				adapter.play_aim(true)
			"fire":
				adapter.play_aim(true)
			"reload":
				adapter.play_aim(false)
				adapter.sync_locomotion(0.016, Vector3.ZERO, true)
				adapter.play_gesture("reload")
			"hit":
				adapter.play_aim(true)
				adapter.play_hit()
			"death":
				adapter.play_death()


func _process(delta: float) -> void:
	if _restarting or _phase < 0:
		return
	var phase: Dictionary = PHASES[_phase]
	var dur := float(phase.dur)
	_phase_t += delta
	var total := 0.0
	for p in PHASES:
		total += float(p.dur)
	var elapsed_before := 0.0
	for i in range(_phase):
		elapsed_before += float(PHASES[i].dur)
	var cycle_t := elapsed_before + minf(_phase_t, dur)
	_ui_bar.size.x = 438.0 * clampf(cycle_t / maxf(total, 0.01), 0.0, 1.0)

	var pid := str(phase.id)
	if pid == "walk" or pid == "run":
		var speed := WALK_SPEED if pid == "walk" else RUN_SPEED
		var target_z := HOME_Z + WALK_ADVANCE if pid == "walk" else HOME_Z - RUN_BACK
		for a in _actors:
			var adapter: CharacterAdapter = a.adapter
			var body: CharacterBody3D = a.body
			body.position.z = move_toward(body.position.z, target_z, speed * delta)
			adapter.sync_locomotion(delta, Vector3(0, 0, -speed), true)
	elif pid == "fire":
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = 0.42
			for a in _actors:
				(a.adapter as CharacterAdapter).play_fire()
	elif pid == "death":
		for a in _actors:
			# Death no se reinicia aunque lleguen más llamadas.
			if _phase_t > 0.9 and _phase_t < 0.93:
				(a.adapter as CharacterAdapter).play_death()

	if _phase_t >= dur:
		if _phase + 1 < PHASES.size():
			_enter_phase(_phase + 1)
		else:
			_restarting = true
			_phase_t = 0.0
			if is_inside_tree():
				get_tree().reload_current_scene()
			else:
				_restarting = false
