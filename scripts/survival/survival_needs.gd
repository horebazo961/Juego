class_name SurvivalNeeds
extends RefCounted
## Necesidades y estado corporal de un superviviente (Etapa 16).
##
## Cada necesidad es un valor 0..100 que evoluciona con el tiempo, el entorno y
## las acciones. Las consecuencias son GRADUALES: ninguna necesidad a media
## carga mata al instante; la salud solo cae poco a poco cuando una necesidad
## lleva tiempo agotada. Los estados (hemorragia, infección, hipotermia...)
## derivan de umbrales explicables y se muestran en el HUD.

var hydration := 80.0
var nutrition := 80.0
var energy := 80.0
var sleep := 80.0
var warmth := 70.0
var health := 100.0
var bleeding := 0.0
var infection := 0.0
var radiation := 0.0
var stress := 10.0
var fear := 0.0
## Acumuladores para no morir por un solo tick grande.
var _cold_time := 0.0
var _starve_time := 0.0
var _thirst_time := 0.0
var dead := false


## Avanza un tick. `ctx` puede traer: temperature (°C), radiation_rate (por s),
## moving, sprinting, resting, sheltered, night, in_combat, protection {radiation, damage}.
func tick(delta: float, ctx: Dictionary = {}) -> void:
	if dead or delta <= 0.0:
		return
	var moving := bool(ctx.get("moving", false))
	var sprinting := bool(ctx.get("sprinting", false))
	var resting := bool(ctx.get("resting", false))
	var sheltered := bool(ctx.get("sheltered", false))
	var in_combat := bool(ctx.get("in_combat", false))
	var temperature := float(ctx.get("temperature", 18.0))
	var protection: Dictionary = ctx.get("protection", {})

	# --- Consumo de necesidades ---
	var activity := 1.0
	if sprinting:
		activity = 2.0
	elif moving:
		activity = 1.35
	hydration = maxf(0.0, hydration - 0.030 * activity * delta)
	nutrition = maxf(0.0, nutrition - 0.018 * activity * delta)
	if resting:
		energy = minf(100.0, energy + 0.22 * delta)
		sleep = minf(100.0, sleep + 0.18 * delta)
	else:
		energy = maxf(0.0, energy - 0.020 * activity * delta)
		sleep = maxf(0.0, sleep - 0.012 * delta)

	# --- Temperatura ---
	var comfort := 21.0
	if temperature < comfort:
		var cold := (comfort - temperature) * 0.0025 * delta
		if sheltered:
			cold *= 0.45
		warmth = maxf(0.0, warmth - cold)
	else:
		warmth = minf(100.0, warmth + 0.15 * delta)

	# --- Radiación ---
	var rad_rate := float(ctx.get("radiation_rate", 0.0))
	var rad_prot := float(protection.get("radiation", 0.0))
	radiation = clampf(radiation + rad_rate * (1.0 - rad_prot) * delta, 0.0, 100.0)

	# --- Heridas, hemorragias e infección ---
	if bleeding > 0.0:
		health -= bleeding * 0.012 * delta
		infection = minf(100.0, infection + bleeding * 0.004 * delta)
		bleeding = maxf(0.0, bleeding - 0.02 * delta)  # coagula lentamente
	infection = maxf(0.0, infection - 0.01 * delta)
	radiation = maxf(0.0, radiation - 0.005 * delta)

	# --- Salud por necesidades agotadas (gradual, con umbrales) ---
	_thirst_time = _thirst_time + delta if hydration <= 0.0 else maxf(0.0, _thirst_time - delta)
	_starve_time = _starve_time + delta if nutrition <= 0.0 else maxf(0.0, _starve_time - delta)
	_cold_time = _cold_time + delta if warmth <= 0.0 else maxf(0.0, _cold_time - delta)
	if hydration < 15.0:
		health -= (15.0 - hydration) * 0.0015 * delta
	if nutrition < 15.0:
		health -= (15.0 - nutrition) * 0.0010 * delta
	if _thirst_time > 20.0:
		health -= 0.05 * delta
	if _starve_time > 40.0:
		health -= 0.03 * delta
	if _cold_time > 25.0:
		health -= 0.04 * delta
	if infection > 30.0:
		health -= (infection - 30.0) * 0.004 * delta
	if radiation > 40.0:
		health -= (radiation - 40.0) * 0.005 * delta
	if sleep <= 0.0:
		health -= 0.01 * delta

	# --- Salud y estrés ---
	var well_fed := hydration > 35.0 and nutrition > 35.0 and bleeding <= 0.0 and infection < 20.0 and radiation < 30.0
	if well_fed:
		health = minf(100.0, health + (0.04 if resting else 0.015) * delta)
	var stress_target := 8.0
	if hydration < 25.0 or nutrition < 25.0:
		stress_target += 20.0
	if bleeding > 0.0:
		stress_target += 25.0
	if in_combat:
		stress_target += 30.0
	stress = lerpf(stress, minf(100.0, stress_target), clampf(delta * 0.2, 0.0, 1.0))
	fear = maxf(0.0, fear - 0.08 * delta)
	if in_combat:
		fear = minf(100.0, fear + 0.15 * delta)

	health = clampf(health, 0.0, 100.0)
	if health <= 0.0:
		dead = true


## Aplica efectos de un objeto consumido (claves = nombres de necesidad).
func apply_effects(effects: Dictionary) -> void:
	for key in effects.keys():
		var amount := float(effects[key])
		match String(key):
			"hydration": hydration = clampf(hydration + amount, 0.0, 100.0)
			"nutrition": nutrition = clampf(nutrition + amount, 0.0, 100.0)
			"energy": energy = clampf(energy + amount, 0.0, 100.0)
			"sleep": sleep = clampf(sleep + amount, 0.0, 100.0)
			"warmth": warmth = clampf(warmth + amount, 0.0, 100.0)
			"health": health = clampf(health + amount, 0.0, 100.0)
			"bleeding": bleeding = clampf(bleeding + amount, 0.0, 100.0)
			"infection": infection = clampf(infection + amount, 0.0, 100.0)
			"radiation": radiation = clampf(radiation + amount, 0.0, 100.0)
			"stress": stress = clampf(stress + amount, 0.0, 100.0)
			"fear": fear = clampf(fear + amount, 0.0, 100.0)


## Daño físico (balas, mutantes, caídas). Sin muerte instantánea por una
## necesidad, pero un impacto fuerte sí puede matar.
func apply_damage(amount: float, protection: float = 0.0) -> void:
	if amount <= 0.0 or dead:
		return
	health = clampf(health - amount * (1.0 - clampf(protection, 0.0, 0.9)), 0.0, 100.0)
	if amount > 8.0:
		bleeding = clampf(bleeding + amount * 0.35, 0.0, 100.0)
		stress = clampf(stress + amount * 0.5, 0.0, 100.0)
	if health <= 0.0:
		dead = true


func heal(amount: float) -> void:
	health = clampf(health + amount, 0.0, 100.0)


func is_dead() -> bool:
	return dead or health <= 0.0


## Etiquetas de estado legibles (HUD y decisiones de la IA).
func status_flags() -> Array:
	var out: Array = []
	if hydration < 25.0: out.append("Deshidratado")
	if nutrition < 25.0: out.append("Hambriento")
	if energy < 20.0: out.append("Agotado")
	if sleep < 20.0: out.append("Sin dormir")
	if warmth < 25.0: out.append("Hipotermia")
	if bleeding > 0.0: out.append("Hemorragia")
	if infection > 25.0: out.append("Infectado")
	if radiation > 30.0: out.append("Radiado")
	if stress > 60.0: out.append("Estrés alto")
	if fear > 60.0: out.append("Pánico")
	if health < 25.0: out.append("Crítico")
	return out


## Barras para el HUD: clave, etiqueta y valor.
func bars() -> Array:
	return [
		{"key": "health", "label": "SALUD", "value": health, "color": Color(0.85, 0.2, 0.18)},
		{"key": "hydration", "label": "AGUA", "value": hydration, "color": Color(0.25, 0.55, 0.85)},
		{"key": "nutrition", "label": "COMIDA", "value": nutrition, "color": Color(0.85, 0.65, 0.2)},
		{"key": "energy", "label": "ENERGÍA", "value": energy, "color": Color(0.35, 0.75, 0.4)},
		{"key": "sleep", "label": "SUEÑO", "value": sleep, "color": Color(0.55, 0.45, 0.8)},
		{"key": "warmth", "label": "TEMP.", "value": warmth, "color": Color(0.85, 0.45, 0.25)},
		{"key": "stress", "label": "MENTAL", "value": 100.0 - stress, "color": Color(0.7, 0.7, 0.75)},
	]


## Estado serializable (guardado / futura sincronización).
func to_state() -> Dictionary:
	return {
		"hydration": hydration, "nutrition": nutrition, "energy": energy, "sleep": sleep,
		"warmth": warmth, "health": health, "bleeding": bleeding, "infection": infection,
		"radiation": radiation, "stress": stress, "fear": fear, "dead": dead,
	}


func from_state(state: Dictionary) -> void:
	hydration = float(state.get("hydration", hydration))
	nutrition = float(state.get("nutrition", nutrition))
	energy = float(state.get("energy", energy))
	sleep = float(state.get("sleep", sleep))
	warmth = float(state.get("warmth", warmth))
	health = float(state.get("health", health))
	bleeding = float(state.get("bleeding", bleeding))
	infection = float(state.get("infection", infection))
	radiation = float(state.get("radiation", radiation))
	stress = float(state.get("stress", stress))
	fear = float(state.get("fear", fear))
	dead = bool(state.get("dead", dead))
