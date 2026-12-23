class_name WeaponSystem
extends Node3D
## Sistema de armas FPS de WWII Combat (Etapa 08.2).
## Vive como hijo de la cámara. Gestiona modelos procedurales, munición, miras (ADS),
## retroceso, recarga animada por arma, granadas, impactos, trazadoras y sonido.
## No conoce la IA ni las misiones: solo dispara raycast y emite señales.

signal weapon_changed(display_name: String)
signal ammo_changed(current: int, reserve: int)
signal reload_started(duration: float)
signal reload_finished
signal hit_confirmed(killed: bool)
signal recoil_applied(pitch: float, yaw: float, kick: float)
signal grenade_thrown(origin: Vector3, velocity: Vector3)
signal shot_fired

const WEAPON_ORDER: Array = ["kar98k", "garand", "mp40", "pistol", "grenade"]

## Configuración histórica y de juego de cada arma.
const WEAPON_CONFIG: Dictionary = {
	"kar98k": {
		"name": "Kar98k", "slot": 1, "kind": "gun", "damage": 100, "mag": 5, "reserve": 25,
		"fire_rate": 1.05, "auto": false, "reload": 2.7, "reload_kind": "bolt",
		"recoil_pitch": 0.050, "recoil_yaw": 0.014, "kick": 0.080, "bloom": 0.010,
		"spread": 0.0055, "ads_spread": 0.0012, "move_spread": 0.014, "ads_fov": 50.0,
		"sfx": "kar98k", "range": 120.0, "cycle_sfx": "bolt", "cycle_delay": 0.40,
	},
	"garand": {
		"name": "M1 Garand", "slot": 2, "kind": "gun", "damage": 90, "mag": 8, "reserve": 32,
		"fire_rate": 0.34, "auto": false, "reload": 2.9, "reload_kind": "enbloc",
		"recoil_pitch": 0.040, "recoil_yaw": 0.012, "kick": 0.065, "bloom": 0.008,
		"spread": 0.0060, "ads_spread": 0.0014, "move_spread": 0.014, "ads_fov": 48.0,
		"sfx": "garand", "range": 120.0, "cycle_sfx": "", "cycle_delay": 0.0,
	},
	"mp40": {
		"name": "MP40", "slot": 3, "kind": "gun", "damage": 26, "mag": 32, "reserve": 128,
		"fire_rate": 0.092, "auto": true, "reload": 2.25, "reload_kind": "mag",
		"recoil_pitch": 0.015, "recoil_yaw": 0.010, "kick": 0.034, "bloom": 0.0055,
		"spread": 0.020, "ads_spread": 0.010, "move_spread": 0.010, "ads_fov": 62.0,
		"sfx": "mp40", "range": 80.0, "cycle_sfx": "", "cycle_delay": 0.0,
	},
	"pistol": {
		"name": "Pistola M1911", "slot": 4, "kind": "gun", "damage": 38, "mag": 7, "reserve": 35,
		"fire_rate": 0.20, "auto": false, "reload": 1.7, "reload_kind": "slide",
		"recoil_pitch": 0.028, "recoil_yaw": 0.012, "kick": 0.050, "bloom": 0.007,
		"spread": 0.011, "ads_spread": 0.0035, "move_spread": 0.010, "ads_fov": 66.0,
		"sfx": "pistol", "range": 60.0, "cycle_sfx": "", "cycle_delay": 0.0,
	},
	"grenade": {
		"name": "Granada de mango", "slot": 5, "kind": "grenade", "damage": 150, "mag": 1, "reserve": 3,
		"fire_rate": 1.0, "auto": false, "reload": 0.0, "reload_kind": "none",
		"recoil_pitch": 0.0, "recoil_yaw": 0.0, "kick": 0.0, "bloom": 0.0,
		"spread": 0.0, "ads_spread": 0.0, "move_spread": 0.0, "ads_fov": 78.0,
		"sfx": "throw", "range": 0.0, "throw_time": 0.62, "cycle_sfx": "", "cycle_delay": 0.0,
	},
}

const FLASH_DURATION := 0.065
const SWITCH_TIME := 0.36
const ADS_SPEED := 11.0
const KICK_RECOVERY := 9.0
const BLOOM_RECOVERY := 5.5
const ADS_MODEL_SCALE := 0.86
## Topes de la Etapa 11: nunca munición ni granadas infinitas.
const MAX_GRENADES := 6
const RESERVE_CAP_MULT := 2
const AUDIO_VOICES := 16

## Etapa 13: secuencia de sonidos de recarga por tipo de arma.
## Cada paso es [evento, instante 0..1, volumen dB]. El orden temporal es creciente
## y cada evento suena una sola vez por recarga.
const RELOAD_STAGES: Dictionary = {
	"bolt": [
		["bolt_open", 0.14, -9.0], ["bolt_back", 0.30, -8.0],
		["clip_seat", 0.55, -7.0], ["bolt_forward", 0.72, -8.0], ["bolt_close", 0.90, -7.0],
	],
	"enbloc": [
		["bolt_back", 0.15, -9.0], ["clip_in", 0.40, -7.0],
		["clip_seat", 0.58, -6.0], ["bolt_forward", 0.78, -8.0], ["bolt_close", 0.92, -8.0],
	],
	"mag": [
		["mag_out", 0.20, -9.0], ["mag_in", 0.62, -7.0],
		["bolt_back", 0.80, -9.0], ["bolt_forward", 0.91, -8.0],
	],
	"slide": [
		["mag_out", 0.22, -9.0], ["mag_in", 0.60, -7.0], ["slide_release", 0.90, -6.0],
	],
}

static var _tracer_material: StandardMaterial3D = null

var _camera: Camera3D
var _player: CharacterBody3D
var _models: Dictionary = {}       # id -> dictionary de WeaponModels
var _ammo: Dictionary = {}
var _reserve: Dictionary = {}
var _index := 0
var _previous_gun_index := 0
var _current_id := "kar98k"
var _cooldown := 0.0
var _bloom := 0.0
var _kick := 0.0
var _flash_time := 0.0
var _cycle_time := 0.0
var _ads_wanted := false
var _ads_blend := 0.0
var _sway := Vector2.ZERO
var _bob_phase := 0.0
var _bob_amount := 0.0
var _motion_speed := 0.0
var _on_floor := true
var _sprinting := false
var _reloading := false
var _reload_left := 0.0
var _reload_total := 1.0
var _reload_kind := "bolt"
var _reload_events: Dictionary = {}
var _switching := false
var _switch_t := 0.0
var _switch_from := 0
var _switch_to := 0
var _throw_active := false
var _throw_t := 0.0
var _throw_spawned := false
var _audio_players: Array[AudioStreamPlayer] = []
var _audio_next := 0
var _enabled := true
## Generación de SFX: cualquier recarga, cambio de arma o cancelación la incrementa
## y los sonidos programados de la generación anterior se descartan (nunca suenan tarde).
var _sfx_gen := 0
## Canal exclusivo de recarga: no roba voces a los disparos.
var _reload_audio: AudioStreamPlayer
## Registro de eventos de recarga ya reproducidos (depuración y pruebas).
var reload_event_log: Array = []
## Capa de estadísticas acumulables (Etapa 11): no altera WEAPON_CONFIG.
var stats := WeaponStats.new()


## Perfil acústico del lugar (interior/exterior): lo ajusta el modo supervivencia.
var indoor := false


func setup(cam: Camera3D, body: CharacterBody3D) -> void:
	_camera = cam
	_player = body
	for id in WEAPON_ORDER:
		var data := WeaponModels.build(id)
		if id == "grenade":
			data["base_rot"] = Vector3(-0.38, 0.22, -0.30)
		data.root.visible = false
		add_child(data.root)
		_models[id] = data
		var cfg: Dictionary = WEAPON_CONFIG[id]
		_ammo[id] = int(cfg.mag) if cfg.kind == "gun" else int(cfg.reserve)
		_reserve[id] = int(cfg.reserve) if cfg.kind == "gun" else 0
	_build_audio_pool()
	_index = 0
	_current_id = WEAPON_ORDER[0]
	_models[_current_id].root.visible = true
	_apply_weapon_visible()
	weapon_changed.emit(get_weapon_name())
	ammo_changed.emit(_ammo[_current_id], _reserve[_current_id])


func _build_audio_pool() -> void:
	if not _audio_players.is_empty():
		return
	for i in range(AUDIO_VOICES):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_audio_players.append(p)
	_reload_audio = AudioStreamPlayer.new()
	_reload_audio.bus = "Master"
	_reload_audio.name = "CanalRecarga"
	add_child(_reload_audio)


func _play_sound(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _audio_players.is_empty() or stream == null:
		return
	var p: AudioStreamPlayer = _audio_players[_audio_next]
	_audio_next = (_audio_next + 1) % _audio_players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func set_motion(speed: float, on_floor: bool, sprinting: bool, delta: float) -> void:
	_motion_speed = speed
	_on_floor = on_floor
	_sprinting = sprinting
	if on_floor and speed > 0.4:
		_bob_phase += delta * (6.0 + speed * 1.35)
		_bob_amount = move_toward(_bob_amount, clampf(speed / 6.8, 0.0, 1.0), delta * 6.0)
	else:
		_bob_amount = move_toward(_bob_amount, 0.0, delta * 7.0)


func add_look_input(relative: Vector2) -> void:
	_sway += Vector2(clampf(relative.x, -40.0, 40.0), clampf(relative.y, -40.0, 40.0)) * 0.05
	_sway = _sway.limit_length(6.0)


func set_ads(wanted: bool) -> void:
	_ads_wanted = wanted


func is_ads() -> bool:
	return _ads_wanted and not _reloading and not _switching and _current_id != "grenade"


func get_weapon_id() -> String:
	return _current_id


func get_weapon_name() -> String:
	return String(WEAPON_CONFIG[_current_id].name)


func get_weapon_index() -> int:
	return _index


func get_ammo() -> int:
	return int(_ammo.get(_current_id, 0))


func get_reserve() -> int:
	return int(_reserve.get(_current_id, 0))


func get_grenade_count() -> int:
	return int(_ammo.get("grenade", 0))


func is_reloading() -> bool:
	return _reloading


func is_switching() -> bool:
	return _switching or _throw_active


func is_automatic() -> bool:
	return bool(WEAPON_CONFIG[_current_id].auto)


func is_grenade() -> bool:
	return String(WEAPON_CONFIG[_current_id].kind) == "grenade"


func get_reload_progress() -> float:
	if not _reloading:
		return 0.0
	return clampf(1.0 - _reload_left / maxf(_reload_total, 0.01), 0.0, 1.0)


func get_current_model_data() -> Dictionary:
	return _models[_current_id]


## Capacidad del cargador con las mejoras aplicadas (la granada no tiene cargador).
func get_mag_capacity(id: String) -> int:
	var cfg: Dictionary = WEAPON_CONFIG[id]
	if String(cfg.kind) != "gun":
		return int(cfg.mag)
	return int(cfg.mag) + stats.mag_bonus(id)


## Aplica una mejora a la capa de estadísticas. Devuelve false si ya está al máximo.
func apply_upgrade(upgrade_id: String) -> bool:
	return stats.add(upgrade_id)


## Añade munición a la reserva de un arma respetando el tope. Devuelve lo añadido.
func add_reserve(id: String, amount: int) -> int:
	if not _reserve.has(id) or amount <= 0:
		return 0
	var cfg: Dictionary = WEAPON_CONFIG[id]
	var cap := int(cfg.reserve) * RESERVE_CAP_MULT
	var before := int(_reserve[id])
	_reserve[id] = mini(cap, before + amount)
	if id == _current_id:
		ammo_changed.emit(get_ammo(), get_reserve())
	return int(_reserve[id]) - before


## Añade granadas respetando MAX_GRENADES. Devuelve cuántas se añadieron.
func add_grenade_ammo(amount: int) -> int:
	var before := int(_ammo.get("grenade", 0))
	_ammo["grenade"] = mini(MAX_GRENADES, before + maxi(amount, 0))
	if _current_id == "grenade":
		ammo_changed.emit(get_ammo(), get_reserve())
	return int(_ammo["grenade"]) - before


func get_ads_fov() -> float:
	var base_fov := float(GameSettings.fov)
	return lerpf(base_fov, float(WEAPON_CONFIG[_current_id].ads_fov), _ads_blend)


func get_spread_radians() -> float:
	var cfg: Dictionary = WEAPON_CONFIG[_current_id]
	if String(cfg.kind) != "gun":
		return 0.0
	var s: float = float(cfg.ads_spread) if is_ads() else float(cfg.spread)
	var speed_factor := clampf(_motion_speed / 4.6, 0.0, 1.6)
	if not _on_floor:
		s += float(cfg.move_spread) * 2.2
	else:
		s += float(cfg.move_spread) * speed_factor * (0.45 if is_ads() else 1.0)
	s += _bloom * (0.45 if is_ads() else 1.0)
	return s * stats.spread_multiplier()


## Separación en píxeles (a 720p) para la mirilla dinámica del HUD.
func get_crosshair_gap() -> float:
	if not _camera:
		return 6.0
	var half_fov := deg_to_rad(_camera.fov * 0.5)
	var pixels := get_spread_radians() / maxf(tan(half_fov), 0.05) * 360.0
	return clampf(4.0 + pixels, 4.0, 46.0)


## Armas que se pueden seleccionar. En la campaña, todas; en supervivencia solo
## la equipada desde el inventario (Etapa 19).
var _available: Array = WEAPON_ORDER.duplicate()

func select_weapon(index: int) -> bool:
	# Sin arma utilizable (modo supervivencia sin arma equipada) no se cambia.
	if not _enabled:
		return false
	index = clampi(index, 0, WEAPON_ORDER.size() - 1)
	if not _available.has(WEAPON_ORDER[index]):
		return false
	if _switching or index == _index or _throw_active:
		return false
	if _reloading:
		_cancel_reload()
	# Al cambiar de arma se descarta cualquier sonido mecánico programado.
	_sfx_gen += 1
	_switching = true
	_switch_t = 0.0
	_switch_from = _index
	_switch_to = index
	return true


func select_weapon_by_id(id: String) -> bool:
	var idx := WEAPON_ORDER.find(id)
	if idx < 0:
		return false
	return select_weapon(idx)


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		_ads_wanted = false
		_cancel_reload()


## Arma utilizable o no, con el modelo FPS correspondiente (Etapa 19).
## Desarmado oculta todos los modelos: el jugador no lleva arma «de serie».
func set_armed(armed: bool, weapon_id: String = "") -> void:
	set_enabled(armed)
	if not armed:
		_available = []
		for id in _models.keys():
			_models[id].root.visible = false
		weapon_changed.emit("DESARMADO")
		return
	if weapon_id != "" and WEAPON_ORDER.has(weapon_id):
		# Solo esta arma está disponible: las teclas 1-5 no dan armas gratis.
		_available = [weapon_id]
		_switching = false
		_throw_active = false
		_index = WEAPON_ORDER.find(weapon_id)
		_current_id = weapon_id
		if _current_id != "grenade":
			_previous_gun_index = _index
		_apply_weapon_visible()
		weapon_changed.emit(get_weapon_name())


func is_armed() -> bool:
	return _enabled


## Sincroniza el cargador y la reserva con el inventario de supervivencia.
func sync_ammo(mag: int, reserve: int) -> void:
	if _models.is_empty():
		return
	_ammo[_current_id] = maxi(0, mag)
	_reserve[_current_id] = maxi(0, reserve)
	ammo_changed.emit(get_ammo(), get_reserve())


## Lanza una granada sin cambiar de arma de forma permanente (tecla G).
func quick_throw() -> bool:
	if not _enabled or not _available.has("grenade"):
		return false
	if _switching or _throw_active or _reloading or _cooldown > 0.0:
		return false
	if int(_ammo["grenade"]) <= 0:
		_cooldown = 0.25
		_play_sound(SFX.mech("dry"), -8.0)
		return false
	if _current_id != "grenade":
		_previous_gun_index = _index
		_index = WEAPON_ORDER.find("grenade")
		_current_id = "grenade"
		_apply_weapon_visible()
		weapon_changed.emit(get_weapon_name())
		ammo_changed.emit(get_ammo(), get_reserve())
	return _start_throw()


func _cancel_reload() -> void:
	_reloading = false
	_sfx_gen += 1
	if _reload_audio:
		_reload_audio.stop()
	_reset_reload_pose()


func _reset_reload_pose() -> void:
	for id in _models.keys():
		var d: Dictionary = _models[id]
		if d.bolt:
			d.bolt.position = d.bolt.get_meta("rest_pos", d.bolt.position)
			d.bolt.rotation = d.bolt.get_meta("rest_rot", Vector3.ZERO)
		if d.mag:
			d.mag.position = d.mag.get_meta("rest_pos", d.mag.position)
			d.mag.visible = bool(d.mag.get_meta("rest_visible", true))
		if d.clip:
			d.clip.visible = false
			d.clip.position = d.clip.get_meta("rest_pos", d.clip.position)
		if d.left_hand:
			d.left_hand.position = d.left_rest
		if d.right_hand:
			d.right_hand.position = d.right_rest


func _store_rest_positions(d: Dictionary) -> void:
	if d.bolt and not d.bolt.has_meta("rest_pos"):
		d.bolt.set_meta("rest_pos", d.bolt.position)
		d.bolt.set_meta("rest_rot", d.bolt.rotation)
	if d.mag and not d.mag.has_meta("rest_pos"):
		d.mag.set_meta("rest_pos", d.mag.position)
		d.mag.set_meta("rest_visible", d.mag.visible)
	if d.clip and not d.clip.has_meta("rest_pos"):
		d.clip.set_meta("rest_pos", d.clip.position)


func _apply_weapon_visible() -> void:
	for id in _models.keys():
		_models[id].root.visible = _enabled and (id == _current_id)


func start_reload() -> bool:
	if not _enabled or _reloading or _switching or _throw_active or is_grenade():
		return false
	var cfg: Dictionary = WEAPON_CONFIG[_current_id]
	var mag := get_mag_capacity(_current_id)
	if int(_ammo[_current_id]) >= mag or int(_reserve[_current_id]) <= 0:
		return false
	_reloading = true
	_reload_total = float(cfg.reload) * stats.reload_multiplier()
	_reload_left = _reload_total
	_reload_kind = String(cfg.reload_kind)
	_reload_events = {}
	_ads_wanted = false
	# Corta el ciclo del arma y cualquier sonido programado pendiente.
	_sfx_gen += 1
	if _reload_audio:
		_reload_audio.stop()
	reload_started.emit(_reload_total)
	return true


func try_fire() -> bool:
	if not _enabled or _reloading or _switching or _throw_active or _cooldown > 0.0:
		return false
	if is_grenade():
		return _start_throw()
	var cfg: Dictionary = WEAPON_CONFIG[_current_id]
	if int(_ammo[_current_id]) <= 0:
		if int(_reserve[_current_id]) > 0:
			start_reload()
		else:
			_cooldown = 0.25
			_play_sound(SFX.mech("dry"), -8.0)
		return false
	_ammo[_current_id] = int(_ammo[_current_id]) - 1
	_cooldown = float(cfg.fire_rate)
	_bloom = minf(_bloom + float(cfg.bloom), 0.035)
	ammo_changed.emit(get_ammo(), get_reserve())
	# El peine vacío del Garand salta al gastar el último cartucho (ping metálico).
	if _current_id == "garand" and int(_ammo[_current_id]) == 0:
		_schedule_mech("ping", 0.22, -5.0)
	_fire_raycast(cfg)
	_start_visual_fire(cfg)
	recoil_applied.emit(float(cfg.recoil_pitch) * stats.recoil_multiplier(), randf_range(-float(cfg.recoil_yaw), float(cfg.recoil_yaw)) * stats.recoil_multiplier(), float(cfg.kick))
	shot_fired.emit()
	return true


func _start_visual_fire(cfg: Dictionary) -> void:
	var d: Dictionary = _models[_current_id]
	_kick = float(cfg.kick)
	_flash_time = FLASH_DURATION
	if d.flash:
		d.flash.visible = true
		d.flash.rotation.z = randf() * TAU
		d.flash.scale = Vector3.ONE * randf_range(0.8, 1.35)
	var pitch := randf_range(0.94, 1.06)
	_play_sound(SFX.gunshot(String(cfg.sfx), indoor), -1.0, pitch)
	if String(cfg.cycle_sfx) != "":
		_cycle_time = float(cfg.cycle_delay) + 0.25
		var sfx_name := String(cfg.cycle_sfx)
		_schedule_mech(sfx_name, float(cfg.cycle_delay), -7.0)
	# Corredera / cerrojo de retroceso inmediato en semiautomáticas.
	if d.slide:
		d.slide.position.z = 0.038


func _schedule_mech(kind: String, delay: float, volume_db: float) -> void:
	if not is_inside_tree():
		return
	var gen := _sfx_gen
	get_tree().create_timer(delay).timeout.connect(func():
		# Si mientras tanto hubo recarga, cambio de arma o cancelación, se descarta:
		# así nunca suena un cerrojo encima de la recarga.
		if is_inside_tree() and gen == _sfx_gen:
			_play_sound(SFX.mech(kind), volume_db, randf_range(0.95, 1.05))
	)


func _fire_raycast(cfg: Dictionary) -> void:
	if _camera == null:
		return
	var origin := _camera.global_position
	var basis := _camera.global_transform.basis
	var spread := get_spread_radians()
	var dir := (-basis.z + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
	var max_range := float(cfg.range)
	var end := origin + dir * max_range
	if is_inside_tree() and _camera.is_inside_tree():
		var space := _camera.get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(origin, end)
		query.collide_with_areas = false
		if _player != null:
			query.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			end = hit.position
			var collider = hit.get("collider")
			var killed := false
			if collider != null and collider.has_method("take_damage"):
				# La posición real del impacto permite zonas corporales (cabeza, torso, piernas).
				collider.take_damage(int(cfg.damage), hit.position)
				if collider.get("health") != null:
					killed = int(collider.health) <= 0
				hit_confirmed.emit(killed)
				_play_sound(SFX.mech("kill" if killed else "hit"), -5.0, 1.0 if killed else randf_range(0.95, 1.05))
			_spawn_impact(hit.position, hit.get("normal", Vector3.UP), collider != null and collider.has_method("take_damage"))
	var muzzle_world := global_position
	var d: Dictionary = _models[_current_id]
	if d.root and d.root.is_inside_tree():
		muzzle_world = d.root.to_global(d.muzzle)
	_spawn_tracer(muzzle_world, end)


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var dist := from.distance_to(to)
	if dist < 1.2 or _player == null or _player.get_parent() == null:
		return
	var parent := _player.get_parent()
	if parent == null:
		return
	if _tracer_material == null:
		_tracer_material = StandardMaterial3D.new()
		_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_material.albedo_color = Color(1.0, 0.86, 0.52, 0.72)
		_tracer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.014, 0.014, dist)
	mi.mesh = bm
	mi.material_override = _tracer_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = (from + to) * 0.5
	var tdir := (to - from).normalized()
	if absf(tdir.dot(Vector3.UP)) < 0.98:
		mi.look_at(to, Vector3.UP)
	get_tree().create_timer(0.055).timeout.connect(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)


func _spawn_impact(pos: Vector3, normal: Vector3, flesh: bool) -> void:
	if _player == null or _player.get_parent() == null:
		return
	var parent := _player.get_parent()
	var fx := CPUParticles3D.new()
	fx.amount = 7 if flesh else 9
	fx.lifetime = 0.5
	fx.one_shot = true
	fx.explosiveness = 0.95
	fx.direction = normal
	fx.spread = 38.0
	fx.initial_velocity_min = 1.0
	fx.initial_velocity_max = 3.2
	fx.gravity = Vector3(0, -5.0, 0)
	fx.scale_amount_min = 0.5
	fx.scale_amount_max = 1.25
	fx.color = Color(0.36, 0.16, 0.12) if flesh else Color(0.62, 0.58, 0.50)
	var pm := SphereMesh.new()
	pm.radius = 0.035
	pm.height = 0.07
	pm.radial_segments = 5
	pm.rings = 2
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.75, 0.72, 0.62) if not flesh else Color(0.5, 0.3, 0.22)
	pmat.roughness = 1.0
	pm.material = pmat
	fx.mesh = pm
	parent.add_child(fx)
	fx.global_position = pos + normal * 0.03
	fx.emitting = true
	get_tree().create_timer(0.8).timeout.connect(func():
		if is_instance_valid(fx):
			fx.queue_free()
	)


func _start_throw() -> bool:
	if int(_ammo["grenade"]) <= 0:
		_cooldown = 0.25
		_play_sound(SFX.mech("dry"), -8.0)
		return false
	_throw_active = true
	_throw_t = 0.0
	_throw_spawned = false
	_cooldown = float(WEAPON_CONFIG["grenade"].fire_rate)
	_play_sound(SFX.mech("switch"), -9.0)
	return true


func _spawn_grenade() -> void:
	_ammo["grenade"] = int(_ammo["grenade"]) - 1
	ammo_changed.emit(get_ammo(), get_reserve())
	var forward := -_camera.global_transform.basis.z
	var right := _camera.global_transform.basis.x
	var up := _camera.global_transform.basis.y
	var origin := _camera.global_position + forward * 0.55 + right * 0.12 - up * 0.10
	var velocity := forward * 15.5 + Vector3.UP * 3.4
	if _player != null:
		velocity += _player.velocity * 0.5
	grenade_thrown.emit(origin, velocity)
	_play_sound(SFX.mech("throw"), -5.0)
	# Proyectil físico real (si estamos en un árbol de escena).
	if is_inside_tree() and _player != null:
		var parent := _player.get_parent()
		if parent == null:
			parent = get_tree().current_scene
		if parent != null:
			var proj := GrenadeProjectile.new()
			parent.add_child(proj)
			proj.global_position = origin
			proj.linear_velocity = velocity
			proj.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-2.0, 2.0), randf_range(-4.0, 4.0))


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_update_animation(delta)


func _update_timers(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_bloom = maxf(0.0, _bloom - BLOOM_RECOVERY * delta)
	_kick = maxf(0.0, _kick - _kick * KICK_RECOVERY * delta - delta * 0.004)
	_sway = _sway.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
	if _cycle_time > 0.0:
		_cycle_time = maxf(0.0, _cycle_time - delta)
	if _flash_time > 0.0:
		_flash_time = maxf(0.0, _flash_time - delta)
	_ads_blend = move_toward(_ads_blend, 1.0 if is_ads() else 0.0, delta * ADS_SPEED)

	# Cambio de arma: baja, intercambia en el punto medio y sube.
	if _switching:
		_switch_t += delta / SWITCH_TIME
		if _switch_t >= 0.5 and _switch_from != _switch_to and _index != _switch_to:
			_reset_reload_pose()
			_index = _switch_to
			_current_id = WEAPON_ORDER[_index]
			if _current_id != "grenade":
				_previous_gun_index = _index
			_apply_weapon_visible()
			weapon_changed.emit(get_weapon_name())
			ammo_changed.emit(get_ammo(), get_reserve())
		if _switch_t >= 1.0:
			_switching = false
			_switch_t = 0.0

	# Recarga: temporizador y sonidos por fases.
	if _reloading:
		_reload_left = maxf(0.0, _reload_left - delta)
		var t := 1.0 - _reload_left / maxf(_reload_total, 0.01)
		_process_reload_sounds(t)
		if _reload_left <= 0.0:
			_finish_reload()

	# Granada: viento, suelta y vuelta al arma anterior.
	if _throw_active:
		_throw_t += delta
		var cfg_g: Dictionary = WEAPON_CONFIG["grenade"]
		var total := float(cfg_g.throw_time)
		if not _throw_spawned and _throw_t >= total * 0.32:
			_throw_spawned = true
			_spawn_grenade()
		if _throw_t >= total * 0.72:
			_throw_active = false
			_throw_t = 0.0
			_reset_reload_pose()
			if _switch_to != _previous_gun_index or _index == WEAPON_ORDER.find("grenade"):
				_switching = true
				_switch_t = 0.0
				_switch_from = _index
				_switch_to = _previous_gun_index


func _process_reload_sounds(t: float) -> void:
	var stages: Array = get_reload_stages(_reload_kind)
	for i in range(stages.size()):
		var stage: Array = stages[i]
		var key := "%s_%d" % [String(stage[0]), i]
		if _reload_events.has(key):
			continue
		if t >= float(stage[1]):
			_reload_events[key] = true
			_play_reload_sound(String(stage[0]), float(stage[2]))


## Secuencia de sonidos de recarga de un tipo de arma (ordenada por instante).
static func get_reload_stages(reload_kind: String) -> Array:
	return RELOAD_STAGES.get(reload_kind, [])


## Reproduce un sonido de recarga en el canal exclusivo y lo registra.
func _play_reload_sound(kind: String, volume_db: float) -> void:
	reload_event_log.append(kind)
	if _reload_audio == null:
		return
	_reload_audio.stream = SFX.mech(kind)
	_reload_audio.volume_db = volume_db
	_reload_audio.pitch_scale = randf_range(0.98, 1.02)
	_reload_audio.play()


func _finish_reload() -> void:
	_reloading = false
	if _reload_kind == "enbloc":
		# El peine se expulsa al cerrar el cerrojo (ping ya sonó en la fase 0.66).
		pass
	var cfg: Dictionary = WEAPON_CONFIG[_current_id]
	var needed := get_mag_capacity(_current_id) - int(_ammo[_current_id])
	var take := mini(needed, int(_reserve[_current_id]))
	_ammo[_current_id] = int(_ammo[_current_id]) + take
	_reserve[_current_id] = int(_reserve[_current_id]) - take
	_reset_reload_pose()
	ammo_changed.emit(get_ammo(), get_reserve())
	reload_finished.emit()


func _update_animation(delta: float) -> void:
	if _models.is_empty():
		return
	var d: Dictionary = _models[_current_id]
	for id in _models.keys():
		_store_rest_positions(_models[id])
	if d.root == null:
		return
	var cfg: Dictionary = WEAPON_CONFIG[_current_id]
	var is_g: bool = String(cfg.kind) == "grenade"
	var pos: Vector3 = (d.base_pos as Vector3).lerp(d.ads_pos, _ads_blend) if not is_g else (d.base_pos as Vector3)
	var rot := Vector3.ZERO
	if d.has("base_rot"):
		rot += d.base_rot
	var ads_damp := lerpf(1.0, 0.25, _ads_blend) if not is_g else 1.0

	# Balanceo por mirada (sway) y por paso (bob).
	pos += Vector3(-_sway.x * 0.0022, _sway.y * 0.0018, 0.0) * ads_damp
	rot += Vector3(-_sway.y * 0.0035, -_sway.x * 0.0045, -_sway.x * 0.0030) * ads_damp
	var bob := _bob_amount * (0.55 if not is_g else 0.8)
	pos += Vector3(cos(_bob_phase * 0.5) * 0.010, -absf(sin(_bob_phase * 0.5)) * 0.010, 0.0) * bob * ads_damp
	rot.z += cos(_bob_phase * 0.5) * 0.012 * bob * ads_damp
	rot.x += sin(_bob_phase) * 0.006 * bob * ads_damp

	# Retroceso del arma (se recupera solo con _kick).
	pos.z += _kick * 0.95
	pos.y += _kick * 0.12
	rot.x += _kick * 1.9

	# Disparo: deslizamiento de corredera / cerrojo.
	if d.slide:
		d.slide.position.z = move_toward(d.slide.position.z, 0.0, delta * 0.32)
	if d.bolt:
		var rest_pos: Vector3 = d.bolt.get_meta("rest_pos", d.bolt.position)
		if _cycle_time > 0.0:
			var ct := 1.0 - _cycle_time / 0.60
			var pull := sin(clampf(ct, 0.0, 1.0) * PI)
			d.bolt.position = rest_pos + Vector3(0, 0, 0.095 * pull)
		else:
			d.bolt.position = rest_pos
	if d.flash:
		d.flash.visible = _flash_time > 0.0
	if d.light:
		d.light.light_energy = (_flash_time / FLASH_DURATION) * 3.2 if _flash_time > 0.0 else 0.0

	# Recarga animada por tipo de arma.
	if _reloading:
		_apply_reload_pose(d, _reload_kind, 1.0 - _reload_left / maxf(_reload_total, 0.01), pos, rot)

	# Cambio de arma: baja y sube.
	if _switching:
		var sw := _switch_t
		var dip := sin(clampf(sw, 0.0, 1.0) * PI)
		pos.y -= dip * 0.28
		rot.x -= dip * 0.55
		rot.z += dip * 0.18

	# Lanzamiento de granada.
	if _throw_active:
		var total := float(cfg.throw_time)
		var tt := clampf(_throw_t / total, 0.0, 1.0)
		if tt < 0.32:
			var windup := sin(tt / 0.32 * PI * 0.5)
			pos += Vector3(0.05, 0.10, 0.16) * windup
			rot.x += 0.55 * windup
		elif tt < 0.72:
			var release := clampf((tt - 0.32) / 0.40, 0.0, 1.0)
			pos += Vector3(-0.14, 0.02, -0.42) * release
			rot.x -= 0.85 * release
			rot.y += 0.35 * release
		else:
			pos.y -= 0.35
			rot.x -= 0.5

	# Asegura que el bloqueo de disparo respete la recarga/mirilla.
	if _reloading or _switching or _throw_active:
		rot.x -= (1.0 - _ads_blend) * 0.0
	d.root.position = pos
	d.root.rotation = rot
	# En miras el modelo se reduce ligeramente para que las piezas cercanas (alza,
	# cerrojo, guardamanos) no tapen la línea de visión.
	d.root.scale = Vector3.ONE * (lerpf(1.0, ADS_MODEL_SCALE, _ads_blend) if not is_g else 1.0)


func _apply_reload_pose(d: Dictionary, kind: String, t: float, pos: Vector3, rot: Vector3) -> void:
	var dip := sin(clampf(t, 0.0, 1.0) * PI)
	match kind:
		"bolt":
			rot.x -= dip * 0.34
			rot.y += dip * 0.16
			rot.z += dip * 0.24
			pos.y -= dip * 0.075
			pos.x -= dip * 0.035
			if d.bolt:
				var rest_b: Vector3 = d.bolt.get_meta("rest_pos", d.bolt.position)
				var lift := smoothstep(0.14, 0.24, t) * (1.0 - smoothstep(0.76, 0.84, t))
				var pull := smoothstep(0.22, 0.36, t) * (1.0 - smoothstep(0.60, 0.76, t))
				d.bolt.position = rest_b + Vector3(0, 0.012 * lift, 0.11 * pull)
				d.bolt.rotation.z = -0.55 * lift
			if d.left_hand:
				var reach := smoothstep(0.10, 0.26, t) * (1.0 - smoothstep(0.74, 0.9, t))
				var pull2 := smoothstep(0.24, 0.36, t) * (1.0 - smoothstep(0.60, 0.76, t))
				d.left_hand.position = (d.left_rest as Vector3) + Vector3(0.075 * reach, 0.145 * reach, (0.03 + 0.10 * pull2) * reach)
		"enbloc":
			rot.x += dip * 0.22
			rot.z += dip * 0.20
			pos.y += dip * 0.03
			pos.x -= dip * 0.02
			if d.clip:
				var show := t >= 0.22 and t <= 0.66
				d.clip.visible = show
				if show:
					var rest_c: Vector3 = d.clip.get_meta("rest_pos", d.clip.position)
					var push := clampf((t - 0.22) / 0.40, 0.0, 1.0)
					d.clip.position = rest_c + Vector3(0, lerpf(0.085, -0.022, push), 0)
			if d.left_hand:
				var press := smoothstep(0.20, 0.30, t) * (1.0 - smoothstep(0.58, 0.72, t))
				d.left_hand.position = (d.left_rest as Vector3) + Vector3(0.0, 0.16 * press, 0.02 * press)
		"mag":
			rot.x -= dip * 0.26
			rot.z += dip * 0.34
			pos.y -= dip * 0.085
			var drop := smoothstep(0.16, 0.40, t) * (1.0 - smoothstep(0.56, 0.82, t))
			if d.mag:
				var rest_m: Vector3 = d.mag.get_meta("rest_pos", d.mag.position)
				d.mag.position = rest_m + Vector3(0, -0.27 * drop, 0.0)
			if d.left_hand:
				d.left_hand.position = (d.left_rest as Vector3) + Vector3(-0.02 * drop, -0.25 * drop, 0.03 * drop)
		"slide":
			rot.x -= dip * 0.30
			rot.z += dip * 0.30
			pos.y -= dip * 0.075
			pos.x -= dip * 0.03
			var drop2 := smoothstep(0.18, 0.42, t) * (1.0 - smoothstep(0.58, 0.82, t))
			if d.mag:
				d.mag.visible = true
				var rest_m2: Vector3 = d.mag.get_meta("rest_pos", d.mag.position)
				d.mag.position = rest_m2 + Vector3(0, -0.17 * drop2, 0.06 * drop2)
			if d.slide:
				var rack := smoothstep(0.80, 0.88, t) * (1.0 - smoothstep(0.90, 0.98, t))
				d.slide.position.z = 0.042 * rack
			if d.left_hand:
				d.left_hand.position = (d.left_rest as Vector3) + Vector3(-0.03 * drop2, -0.14 * drop2, 0.035 * drop2)
	if not _reloading:
		_reset_reload_pose()
