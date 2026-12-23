class_name AudioManager
extends Node
## Audio del modo supervivencia (Etapa 17).
##
## - Capas ambientales en bucle que cambian según zona, clima, hora e interior:
##   viento siempre, lluvia con mal tiempo, bosque en zonas forestales, ciudad en
##   zonas urbanas/industriales y tono de interior bajo techo.
## - Truenos ocasionales durante la tormenta.
## - Sonidos 3D espacializados de un solo uso (disparos de NPC, rugidos,
#    explosiones) con límite de voces simultáneas.
## - Material del suelo para los pasos (hormigón, tierra, hierba, metal, madera, agua).
##
## Todo el audio es síntesis procedural original (SFX); no hay assets externos.

const MAX_VOICES := 12
const LAYER_SILENCE := -80.0

var ctx
## nombre -> AudioStreamPlayer
var layers: Dictionary = {}
var voices: Array = []
var _update_cd := 0.0
var _rng := RandomNumberGenerator.new()


func setup(context) -> void:
	ctx = context
	_rng.randomize()
	layers = {}
	voices = []
	_add_layer("viento", SFX.ambient_layer("wind"), -24.0)
	_add_layer("lluvia", SFX.ambient_layer("rain"), LAYER_SILENCE)
	_add_layer("bosque", SFX.ambient_layer("forest"), LAYER_SILENCE)
	_add_layer("ciudad", SFX.ambient_layer("urban"), LAYER_SILENCE)
	_add_layer("interior", SFX.ambient_layer("interior"), LAYER_SILENCE)


func _add_layer(layer_name: String, stream: AudioStream, volume: float) -> void:
	var p := AudioStreamPlayer.new()
	p.name = "Capa_" + layer_name
	p.stream = stream
	p.volume_db = volume
	p.autoplay = false
	add_child(p)
	if volume > LAYER_SILENCE:
		p.play()
	layers[layer_name] = p


func _process(delta: float) -> void:
	if ctx == null:
		return
	_update_cd -= delta
	if _update_cd > 0.0:
		return
	_update_cd = 0.7
	_update_layers()
	_cleanup_voices()


func _update_layers() -> void:
	var pos: Vector3 = ctx.focus_position()
	var zone_id: String = ctx.nav.sector_at(pos) if ctx.nav != null else ""
	var zone_type := "urban"
	if not zone_id.is_empty() and ctx.layout.get("zones", {}).has(zone_id):
		zone_type = String(ctx.layout.zones[zone_id].type)
	var indoor := is_indoor(pos)
	var raining: bool = ctx.environment != null and ctx.environment.weather != null and ctx.environment.weather.is_raining()
	var storm: bool = ctx.environment != null and ctx.environment.weather != null and ctx.environment.weather.state == "storm"
	var night: bool = ctx.environment != null and ctx.environment.is_night()

	_set_layer("viento", (-18.0 if not indoor else -34.0) + (-4.0 if night else 0.0))
	_set_layer("lluvia", -14.0 if raining and not indoor else (-24.0 if raining else LAYER_SILENCE))
	_set_layer("bosque", -18.0 if zone_type == "forest" and not indoor else LAYER_SILENCE)
	var urban_zone := zone_type in ["urban", "medical", "warehouse", "road", "military", "high_risk"]
	_set_layer("ciudad", -20.0 if urban_zone and not indoor else LAYER_SILENCE)
	_set_layer("interior", -16.0 if indoor else LAYER_SILENCE)

	# Trueno ocasional durante la tormenta.
	if storm and _rng.randf() < 0.12:
		play_at("thunder", pos + Vector3(_rng.randf_range(-40, 40), 25.0, _rng.randf_range(-40, 40)), -10.0)


func _set_layer(layer_name: String, target_db: float) -> void:
	if not layers.has(layer_name):
		return
	var p: AudioStreamPlayer = layers[layer_name]
	if target_db > LAYER_SILENCE:
		if not p.playing:
			p.play()
		p.volume_db = lerpf(p.volume_db, target_db, 0.35)
	else:
		p.volume_db = lerpf(p.volume_db, LAYER_SILENCE, 0.35)
		if p.volume_db <= -39.0 and p.playing:
			p.stop()


## ¿Está el punto bajo techo? Rayo hacia arriba que choque con geometría cercana.
func is_indoor(pos: Vector3) -> bool:
	var host := get_parent()
	if not (host is Node3D) or not (host as Node3D).is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.6, 0), pos + Vector3(0, 14.0, 0))
	q.collision_mask = 1
	var hit := (host as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty()


## Material del suelo para los pasos del jugador.
func surface_material(pos: Vector3) -> String:
	if is_indoor(pos):
		return "wood"
	var zone_id: String = ctx.nav.sector_at(pos) if ctx != null and ctx.nav != null else ""
	var zone_type := "urban"
	if ctx != null and not zone_id.is_empty() and ctx.layout.get("zones", {}).has(zone_id):
		zone_type = String(ctx.layout.zones[zone_id].type)
	match zone_type:
		"forest":
			return "grass"
		"road":
			return "dirt"
		"warehouse", "military":
			return "metal"
		"contaminated":
			return "dirt"
		_:
			return "concrete"


## Sonido de arma 3D con identidad por arma.
func play_weapon_shot(kind: String, pos: Vector3, indoor: bool = false, pitch: float = 1.0) -> void:
	play_stream(SFX.gunshot(kind, indoor), pos, -4.0, pitch)


## Sonido de un solo uso en una posición del mundo.
func play_at(kind: String, pos: Vector3, volume_db: float = -6.0) -> AudioStreamPlayer3D:
	var stream: AudioStream = null
	var pitch := _rng.randf_range(0.9, 1.1)
	match kind:
		"thunder":
			stream = SFX.ambient_layer("thunder")
		"explosion":
			stream = SFX.gunshot("explosion")
		"roar":
			stream = SFX.mech("hurt")
			pitch = 0.62
		"melee":
			stream = SFX.mech("hit")
			pitch = _rng.randf_range(1.0, 1.2)
		"mutant":
			stream = SFX.gunshot("smg", true)
		_:
			stream = SFX.gunshot("rifle")
	return play_stream(stream, pos, volume_db, pitch)


## Reproduce un stream como voz 3D temporal, respetando el límite de voces.
func play_stream(stream: AudioStream, pos: Vector3, volume_db: float = -6.0, pitch: float = 1.0) -> AudioStreamPlayer3D:
	if stream == null or voices.size() >= MAX_VOICES:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 14.0
	p.max_distance = 90.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(p)
	p.global_position = pos
	p.finished.connect(func():
		voices.erase(p)
		p.queue_free())
	voices.append(p)
	p.play()
	return p


func _cleanup_voices() -> void:
	for v in voices.duplicate():
		if not is_instance_valid(v) or not (v as AudioStreamPlayer3D).playing:
			voices.erase(v)


func active_voices() -> int:
	return voices.size()


func layer_volume(layer_name: String) -> float:
	if not layers.has(layer_name):
		return LAYER_SILENCE
	return (layers[layer_name] as AudioStreamPlayer).volume_db


func stop_all() -> void:
	for p in layers.values():
		if is_instance_valid(p):
			(p as AudioStreamPlayer).stop()
	for v in voices:
		if is_instance_valid(v):
			(v as Node).queue_free()
	voices.clear()
