class_name EnvironmentManager
extends Node
## Entorno dinámico del modo supervivencia (Etapa 16): ciclo día/noche,
## temperatura, zonas contaminadas y clima. Afecta al juego (necesidades,
## percepción, radiación), no solo a la imagen.
##
## Se engancha al entorno que ya construye SectorManager (sol + WorldEnvironment)
## sin duplicarlo: busca esos nodos y los modifica.

var time_of_day := 9.0
var day_length := SurvivalConfig.DAY_LENGTH
var elapsed := 0.0
var weather: WeatherSystem
## Zonas contaminadas: [{sector, center, radius, level}].
var contaminated_zones: Array = []
var sun: DirectionalLight3D
var world_environment: WorldEnvironment
var _base_fog := 0.004
var _update_accum := 0.0


func setup(seed_value: int) -> void:
	weather = WeatherSystem.new()
	weather.setup(seed_value)
	time_of_day = 7.0 + float(seed_value % 11)  # amanecer variable por semilla
	elapsed = 0.0


## Engancha sol y entorno de SectorManager (si existen) para actualizarlos.
func bind_environment(environment_root: Node) -> void:
	sun = _find_of_type(environment_root, "DirectionalLight3D") as DirectionalLight3D
	world_environment = _find_of_type(environment_root, "WorldEnvironment") as WorldEnvironment
	if world_environment != null and world_environment.environment != null:
		_base_fog = world_environment.environment.fog_density
	_apply_visuals()


func _find_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found := _find_of_type(child, type_name)
		if found != null:
			return found
	return null


func tick(delta: float) -> void:
	elapsed += delta
	time_of_day = fposmod(time_of_day + delta / day_length * 24.0, 24.0)
	weather.tick(delta)
	_update_accum += delta
	if _update_accum >= 0.25:
		_update_accum = 0.0
		_apply_visuals()


func _apply_visuals() -> void:
	var light := SurvivalConfig.daylight_at(time_of_day)
	if sun != null:
		# El sol recorre el cielo con la hora; de noche queda bajo y tenue.
		var hour_angle := (time_of_day / 24.0) * TAU - PI * 0.5
		sun.rotation_degrees = Vector3(-rad_to_deg(hour_angle) - 10.0, -42.0, 0.0)
		sun.light_energy = lerpf(0.04, 1.02, light)
		var warm := 1.0 - clampf(absf(time_of_day - 13.0) / 8.0, 0.0, 1.0)
		sun.light_color = Color(1.0, lerpf(0.72, 0.91, warm), lerpf(0.6, 0.8, warm))
	if world_environment != null and world_environment.environment != null:
		var env := world_environment.environment
		env.fog_density = _base_fog + weather.fog_density()
		var night := 1.0 - light
		env.fog_light_color = Color(0.72, 0.70, 0.64).lerp(Color(0.10, 0.12, 0.18), night)
		env.ambient_light_energy = lerpf(0.18, 0.52, light)


func hour() -> float:
	return time_of_day


func is_night() -> bool:
	return time_of_day < 6.0 or time_of_day > 20.0


func period_name() -> String:
	if time_of_day < 6.0:
		return "Noche"
	if time_of_day < 9.0:
		return "Amanecer"
	if time_of_day < 18.0:
		return "Día"
	if time_of_day < 21.0:
		return "Atardecer"
	return "Noche"


## Temperatura (°C) en una posición: base + luz del día + clima.
func temperature_at(_pos: Vector3 = Vector3.ZERO) -> float:
	var light := SurvivalConfig.daylight_at(time_of_day)
	return 12.0 + light * 12.0 + weather.temperature_delta()


## Tasa de radiación por segundo en una posición (0 fuera de zonas contaminadas).
func radiation_at(pos: Vector3) -> float:
	var total := 0.0
	for zone in contaminated_zones:
		var center: Vector3 = zone.center
		var radius := float(zone.radius)
		var d := Vector2(pos.x - center.x, pos.z - center.z).length()
		if d >= radius:
			continue
		var falloff := 1.0 - d / radius * 0.6
		total += float(zone.level) * falloff
	return total


func is_contaminated(pos: Vector3) -> bool:
	return radiation_at(pos) > 0.01


## Multiplicador de percepción por clima y luz (la noche también limita).
func visibility_multiplier() -> float:
	var light := SurvivalConfig.daylight_at(time_of_day)
	var night_factor := lerpf(0.55, 1.0, light)
	return weather.visibility_multiplier() * night_factor


func add_contaminated_zone(sector_id: String, center: Vector3, radius: float, level: float) -> void:
	contaminated_zones.append({"sector": sector_id, "center": center, "radius": radius, "level": level})


func summary() -> String:
	return "%s · %.1f h · %s · %.0f °C" % [period_name(), time_of_day, weather.state_name(), temperature_at()]


func to_state() -> Dictionary:
	return {"time": time_of_day, "elapsed": elapsed, "weather": weather.to_state(), "zones": contaminated_zones.duplicate(true)}


func from_state(s: Dictionary) -> void:
	time_of_day = float(s.get("time", time_of_day))
	elapsed = float(s.get("elapsed", elapsed))
	weather.from_state(s.get("weather", {}))
	contaminated_zones = (s.get("zones", []) as Array).duplicate(true)
