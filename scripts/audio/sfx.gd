class_name SFX
extends RefCounted
## Sonido procedural de WWII Combat (Etapa 08.2).
## Todo se sintetiza una vez en memoria como AudioStreamWAV PCM 16 bits mono:
## no hay assets de audio externos ni licencias de terceros.
## Reutiliza y amplía la base de `local/jugabilidad-nave-ui/scripts/audio/sfx.gd`.

const RATE := 22050

static var _cache: Dictionary = {}

## [duración, decaimiento, Hz del golpe grave, mezcla de ruido]
const SHOT_CONFIG := {
	"kar98k": [0.62, 11.0, 74.0, 0.58],
	"garand": [0.46, 15.0, 88.0, 0.64],
	"mp40": [0.20, 30.0, 148.0, 0.78],
	"pistol": [0.24, 27.0, 132.0, 0.72],
	"rifle": [0.62, 11.0, 74.0, 0.58],
	"smg": [0.20, 30.0, 148.0, 0.78],
	"explosion": [1.30, 4.2, 40.0, 0.52],
	# Perfiles lejanos para el ambiente de guerra (más graves y difusos).
	"artillery": [1.80, 3.0, 32.0, 0.60],
	"explosion_far": [1.50, 3.4, 38.0, 0.55],
	"burst_far": [0.60, 9.0, 60.0, 0.62],
}


static func _cached(key: String, builder: Callable) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStreamWAV = builder.call()
	_cache[key] = stream
	return stream


## Libera la caché de sonidos (al cerrar el mundo, para no dejar recursos vivos).
static func clear_cache() -> void:
	_cache.clear()


static func _to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


static func gunshot(kind: String = "kar98k", indoor: bool = false) -> AudioStreamWAV:
	var c: Array = SHOT_CONFIG.get(kind, SHOT_CONFIG["kar98k"])
	return _cached("shot_%s_%s" % [kind, indoor], func(): return _synth_shot(float(c[0]), float(c[1]), float(c[2]), float(c[3]), indoor))


static func _synth_shot(duration: float, decay: float, thump_hz: float, noise_mix: float, indoor: bool = false) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * decay)
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.14)
		# Capas: transitorio, cuerpo, mecánica y cola.
		var crack := noise * exp(-t * 55.0)
		var body := low * 1.6 * exp(-t * decay * 0.7)
		var thump := sin(t * TAU * thump_hz) * exp(-t * 15.0) * 0.8
		var mech := sin(t * TAU * 1700.0) * exp(-maxf(t - 0.045, 0.0) * 90.0) * (0.18 if t > 0.045 else 0.0)
		var tail := low * 0.55 * exp(-t * decay * 0.45)
		if indoor:
			# Interior: cola más corta y reflexión temprana más marcada.
			tail = tail * 0.65 + low * 0.25 * exp(-maxf(t - 0.06, 0.0) * 22.0) * (1.0 if t > 0.06 else 0.0)
		var s := (noise * noise_mix + body + crack * 0.55 + thump + mech) * env + tail
		out[i] = s * 0.85
	return _to_wav(out)


## Efectos mecánicos breves: cerrojo, peine, ping del Garand, cargador, etc.
static func mech(kind: String = "dry") -> AudioStreamWAV:
	return _cached("mech_" + kind, func(): return _synth_mech(kind))


static func _synth_mech(kind: String) -> AudioStreamWAV:
	match kind:
		"ping":
			return _synth_ping()
		"bolt":
			return _synth_clicks([0.0, 0.11, 0.30], [1700.0, 2100.0, 1450.0], 0.34)
		# Etapa 13: fases del cerrojo / cargador / corredera, distintas por arma.
		"bolt_open":
			return _synth_clicks([0.0, 0.05], [1150.0, 860.0], 0.16)
		"bolt_back":
			return _synth_clicks([0.0, 0.07], [720.0, 540.0], 0.20)
		"bolt_forward":
			return _synth_clicks([0.0, 0.06], [980.0, 1280.0], 0.18)
		"bolt_close":
			return _synth_clicks([0.0, 0.045], [1480.0, 1880.0], 0.12)
		"clip_seat":
			return _synth_clicks([0.0, 0.06], [1380.0, 1080.0], 0.14)
		"slide_back":
			return _synth_clicks([0.0, 0.05], [1080.0, 780.0], 0.12)
		"slide_release":
			return _synth_clicks([0.0, 0.05], [1760.0, 1380.0], 0.10)
		"impact":
			return _synth_clicks([0.0, 0.03], [900.0, 620.0], 0.08)
		"clip_in":
			return _synth_clicks([0.0, 0.07], [1900.0, 1200.0], 0.16)
		"mag_out":
			return _synth_clicks([0.0, 0.06], [900.0, 650.0], 0.17)
		"mag_in":
			return _synth_clicks([0.0, 0.05], [1100.0, 1600.0], 0.16)
		"slide":
			return _synth_clicks([0.0, 0.08], [2100.0, 1500.0], 0.15)
		"switch":
			return _synth_clicks([0.0], [700.0], 0.12)
		"hit":
			return _synth_clicks([0.0], [1350.0], 0.055)
		"kill":
			return _synth_clicks([0.0, 0.055], [1650.0, 2100.0], 0.16)
		"hurt":
			return _synth_clicks([0.0, 0.04], [260.0, 180.0], 0.20)
		"dry":
			return _synth_clicks([0.0], [2300.0], 0.06)
		"throw":
			return _synth_clicks([0.0, 0.12], [480.0, 620.0], 0.20)
		_:
			return _synth_clicks([0.0], [1500.0], 0.08)


static func _synth_clicks(times: Array, freqs: Array, duration: float) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + int(duration * 1000.0)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in times.size():
			var dt: float = t - float(times[k])
			if dt < 0.0:
				continue
			var f: float = float(freqs[k % freqs.size()])
			var env := exp(-dt * 42.0)
			var noise := rng.randf_range(-1.0, 1.0) * exp(-dt * 80.0) * 0.5
			s += (sin(dt * TAU * f) * 0.6 + sin(dt * TAU * f * 1.52) * 0.25 + noise) * env
		out[i] = s * 0.5
	return _to_wav(out)


## "Ping" metálico del peine en bloque del M1 Garand al expulsarse.
static func _synth_ping() -> AudioStreamWAV:
	var n := int(RATE * 0.48)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 9.5)
		var s := sin(t * TAU * 2090.0) * 0.55 + sin(t * TAU * 3170.0) * 0.32 + sin(t * TAU * 4710.0) * 0.18
		var strike := sin(t * TAU * 520.0) * exp(-t * 90.0) * 0.4
		out[i] = (s * env + strike) * 0.62
	return _to_wav(out)


## Paso sobre terreno: ruido filtrado + golpe grave.
static func footstep() -> AudioStreamWAV:
	return _cached("footstep", func(): return _synth_footstep())


static func _synth_footstep() -> AudioStreamWAV:
	var n := int(RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 34.0)
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.2)
		var thump := sin(t * TAU * 92.0) * exp(-t * 40.0) * 0.8
		out[i] = (low * 0.8 + noise * 0.35 + thump) * env * 0.55
	return _to_wav(out)


## Viento lejano en bucle para el ambiente de la calle.
static func ambient() -> AudioStreamWAV:
	return _cached("ambient", func(): return _synth_ambient())


static func _synth_ambient() -> AudioStreamWAV:
	var seconds := 4.0
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var low := 0.0
	var low2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.025)
		low2 = lerpf(low2, low, 0.08)
		var swell := 0.55 + 0.25 * sin(t * TAU * 0.25) + 0.2 * sin(t * TAU * 0.5 + 1.3)
		out[i] = (low * 1.4 + low2 * 2.2) * swell * 0.38
	# Bucle sin chasquido ni pulso: el tramo final se funde con el inicio (crossfade),
	# de modo que el nivel no cae a cero en cada vuelta.
	var fade := int(RATE * 0.35)
	for i in fade:
		var k := float(i) / fade
		out[n - fade + i] = out[n - fade + i] * (1.0 - k) + out[i] * k
	return _to_wav(out, true)


# ---------------------------------------------------------------------------
# Etapa 17: audio de supervivencia (pasos por material y capas ambientales)
# ---------------------------------------------------------------------------

## [duración, decaimiento, Hz del golpe, filtro paso bajo, mezcla de ruido, timbre metálico]
const STEP_CONFIG: Dictionary = {
	"concrete": [0.14, 42.0, 118.0, 0.16, 0.28, 0.0],
	"dirt": [0.16, 34.0, 92.0, 0.20, 0.38, 0.0],
	"grass": [0.18, 28.0, 80.0, 0.30, 0.50, 0.0],
	"metal": [0.20, 30.0, 185.0, 0.06, 0.22, 1.0],
	"wood": [0.15, 38.0, 138.0, 0.10, 0.30, 0.35],
	"water": [0.22, 22.0, 70.0, 0.35, 0.70, 0.0],
}


## Paso según el material del suelo (hormigón, tierra, hierba, metal, madera, agua).
static func footstep_material(kind: String = "dirt") -> AudioStreamWAV:
	return _cached("step_" + kind, func(): return _synth_step_material(kind))


static func _synth_step_material(kind: String) -> AudioStreamWAV:
	var c: Array = STEP_CONFIG.get(kind, STEP_CONFIG["dirt"])
	var duration := float(c[0])
	var decay := float(c[1])
	var thump_hz := float(c[2])
	var filter := float(c[3])
	var noise_mix := float(c[4])
	var ring := float(c[5])
	var n := int(RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991 + kind.hash()
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * decay)
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, filter)
		var thump := sin(t * TAU * thump_hz) * exp(-t * decay * 1.2) * 0.8
		var s := (low * (1.0 - noise_mix) * 1.5 + noise * noise_mix + thump) * env
		if ring > 0.0:
			s += (sin(t * TAU * 3200.0) * exp(-t * 18.0) * 0.25 + sin(t * TAU * 2100.0) * exp(-t * 12.0) * 0.15) * ring
		if kind == "water":
			s += noise * exp(-t * 12.0) * 0.25
		out[i] = s * 0.55
	return _to_wav(out)


## Capas ambientales en bucle: viento, lluvia, bosque, ciudad, interior.
## "thunder" es un golpe único de trueno.
static func ambient_layer(kind: String = "wind") -> AudioStreamWAV:
	return _cached("amb_" + kind, func(): return _synth_ambient_kind(kind))


static func _synth_ambient_kind(kind: String) -> AudioStreamWAV:
	if kind == "wind":
		return ambient()
	var is_thunder := kind == "thunder"
	var seconds := 5.0 if is_thunder else 4.0
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337 + kind.hash()
	var low := 0.0
	var low2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match kind:
			"rain":
				low = lerpf(low, noise, 0.55)
				s = (low * 0.55 + noise * 0.12) * (0.85 + 0.15 * sin(t * TAU * 0.7))
				if rng.randf() < 0.004:
					s += noise * 0.6
			"forest":
				low = lerpf(low, noise, 0.03)
				s = low * 1.6
				# Trinos de pájaro: picos senoidales cortos en instantes fijos.
				var chirp_phase := fposmod(t + 0.7, 1.3)
				if chirp_phase < 0.06:
					s += sin(t * TAU * (3200.0 + 400.0 * sin(t * 30.0))) * (1.0 - chirp_phase / 0.06) * 0.22
			"urban":
				low = lerpf(low, noise, 0.02)
				low2 = lerpf(low2, low, 0.05)
				s = sin(t * TAU * 50.0) * 0.06 + sin(t * TAU * 120.0) * 0.03 + low2 * 1.2
				if fposmod(t, 2.7) < 0.05:
					s += sin(t * TAU * 900.0) * 0.05
			"interior":
				low = lerpf(low, noise, 0.01)
				s = low * 0.8 + sin(t * TAU * 42.0) * 0.03
				if fposmod(t, 3.1) < 0.06:
					s += sin(t * TAU * 320.0) * exp(-fposmod(t, 3.1) * 30.0) * 0.18
			"thunder":
				var rumble := sin(t * TAU * 38.0 + sin(t * 3.0) * 2.0) * 0.25
				low = lerpf(low, noise, 0.04)
				var env := sin(clampf(t / seconds, 0.0, 1.0) * PI)
				s = (rumble + low * 1.4) * env
			_:
				s = low
		out[i] = clampf(s * 0.38, -1.0, 1.0)
	if not is_thunder:
		# Crossfade del final con el inicio para un bucle sin chasquido.
		var fade := int(RATE * 0.35)
		for i in fade:
			var k := float(i) / fade
			out[n - fade + i] = out[n - fade + i] * (1.0 - k) + out[i] * k
	return _to_wav(out, not is_thunder)
