class_name WeatherSystem
extends RefCounted
## Clima dinámico del modo supervivencia (Etapa 16).
## No es solo visual: cada estado aporta multiplicador de visibilidad (percepción
## de la IA), delta de temperatura y densidad de niebla. Con semilla, reproducible.

const STATES: Dictionary = {
	"clear": {"name": "Despejado", "weight": 3.0, "visibility": 1.0, "temperature": 2.0, "fog": 0.004, "rain": 0.0},
	"cloudy": {"name": "Nublado", "weight": 2.5, "visibility": 0.9, "temperature": 0.0, "fog": 0.006, "rain": 0.0},
	"rain": {"name": "Lluvia", "weight": 2.0, "visibility": 0.7, "temperature": -3.0, "fog": 0.010, "rain": 0.7},
	"fog": {"name": "Niebla", "weight": 1.6, "visibility": 0.45, "temperature": -1.0, "fog": 0.020, "rain": 0.0},
	"storm": {"name": "Tormenta", "weight": 0.8, "visibility": 0.5, "temperature": -5.0, "fog": 0.014, "rain": 1.0},
}

var rng := RandomNumberGenerator.new()
var state := "clear"
var intensity := 1.0
var time_left := 120.0
var history: Array = []


func setup(seed_value: int) -> void:
	rng.seed = seed_value
	state = _weighted_state()
	intensity = rng.randf_range(0.4, 1.0)
	time_left = rng.randf_range(80.0, 180.0)
	history = [{"state": state, "at": 0.0}]


func _weighted_state() -> String:
	var total := 0.0
	for key in STATES.keys():
		total += float(STATES[key].weight)
	var pick := rng.randf() * total
	for key in STATES.keys():
		pick -= float(STATES[key].weight)
		if pick <= 0.0:
			return String(key)
	return "clear"


## Avanza el clima: al agotarse el tiempo cambia de estado con transición suave.
func tick(delta: float) -> void:
	time_left -= delta
	if time_left > 0.0:
		return
	state = _weighted_state()
	intensity = rng.randf_range(0.4, 1.0)
	time_left = rng.randf_range(80.0, 180.0)
	history.append({"state": state, "at": time_left})
	if history.size() > 20:
		history.pop_front()


func data() -> Dictionary:
	return STATES.get(state, STATES["clear"])


func state_name() -> String:
	return String(data().name)


## Multiplicador de distancia de percepción (niebla/lluvia reducen).
func visibility_multiplier() -> float:
	return lerpf(1.0, float(data().visibility), clampf(intensity, 0.0, 1.0))


func temperature_delta() -> float:
	return float(data().temperature) * clampf(intensity, 0.0, 1.0)


func fog_density() -> float:
	return float(data().fog)


func rain_amount() -> float:
	return float(data().rain) * clampf(intensity, 0.0, 1.0)


func is_raining() -> bool:
	return rain_amount() > 0.1


func to_state() -> Dictionary:
	return {"state": state, "intensity": intensity, "time_left": time_left}


func from_state(s: Dictionary) -> void:
	state = String(s.get("state", state))
	intensity = float(s.get("intensity", intensity))
	time_left = float(s.get("time_left", time_left))
