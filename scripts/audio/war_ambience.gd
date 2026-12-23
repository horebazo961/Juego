class_name WarAmbience
extends Node3D
## Ambiente sonoro de guerra (Etapa 13).
## Viento en bucle + artillería y ráfagas lejanas en AudioStreamPlayer3D.
## Los intervalos y el tono son aleatorios: no se repiten de forma mecánica.
## Todo el audio es procedural (SFX): sin assets externos ni licencias.

const MAX_DISTANT_VOICES := 4

var _wind: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer3D] = []
var _timer: Timer
var _rng := RandomNumberGenerator.new()
## Tipos de sonido lejano con sus pesos (más artillería que ráfagas).
var _kinds: Array = ["artillery", "explosion_far", "artillery", "burst_far", "explosion_far"]


func _ready() -> void:
	_rng.randomize()
	# Viento continuo.
	_wind = AudioStreamPlayer.new()
	var stream := SFX.ambient()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wind.stream = stream
	_wind.volume_db = -22.0
	add_child(_wind)
	_wind.play()
	# Voces lejanas espaciales.
	for i in range(MAX_DISTANT_VOICES):
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 160.0
		p.unit_size = 18.0
		add_child(p)
		_voices.append(p)
	# Programador aleatorio (no un Timer periódico fijo).
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_distant_sound)
	_schedule_next()


func _schedule_next() -> void:
	_timer.wait_time = _rng.randf_range(4.0, 11.0)
	_timer.start()


func _on_distant_sound() -> void:
	if not _voices.is_empty():
		var v: AudioStreamPlayer3D = _voices[_rng.randi() % _voices.size()]
		var kind: String = String(_kinds[_rng.randi() % _kinds.size()])
		v.stream = SFX.gunshot(kind)
		v.pitch_scale = _rng.randf_range(0.6, 0.95)
		v.volume_db = _rng.randf_range(-28.0, -14.0)
		# Fuente lejana en cualquier dirección alrededor del oyente.
		v.global_position = global_position + Vector3(
			_rng.randf_range(-160.0, 160.0), _rng.randf_range(2.0, 20.0), _rng.randf_range(-160.0, 160.0))
		v.play()
	_schedule_next()


## Detiene el ambiente (por ejemplo al descargar el mundo).
func stop() -> void:
	if _wind:
		_wind.stop()
	if _timer:
		_timer.stop()
	for v in _voices:
		v.stop()


func _exit_tree() -> void:
	stop()
