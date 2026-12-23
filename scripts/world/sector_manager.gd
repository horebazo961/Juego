class_name SectorManager
extends Node3D
## Carga perezosa de los sectores del mundo y activación por distancia (Etapa 10).
##
## - Construye un sector solo cuando el jugador se acerca (BUILD_RADIUS).
## - Lo muestra/oculta y descarga los lejanos (KEEP_RADIUS) para no gastar RAM.
## - Las colisiones quedan activas mientras el sector está cargado: se desactivan
##   solo al descargarlo, así no hay caídas al cruzar de un sector a otro.
## - El entorno (cielo, sol, niebla) y los límites exteriores existen una sola vez.

signal current_sector_changed(id: String, display_name: String)
signal sector_built(id: String)
signal sector_unloaded(id: String)

const BUILD_RADIUS := 95.0
const KEEP_RADIUS := 150.0

var player: Node3D
## Observadores adicionales (NPCs cercanos del modo supervivencia): sus sectores
## también se construyen/mantienen, sin cambiar el sector "actual" del jugador.
var observers: Array = []
## id -> {"cfg": Dictionary, "level": LevelBuilder, "active": bool}
var sectors: Dictionary = {}
var current_sector := ""
var environment_root: Node3D


func setup(p: Node3D) -> void:
	player = p
	environment_root = Node3D.new()
	environment_root.name = "Entorno"
	add_child(environment_root)
	var env_builder := LevelBuilder.new()
	env_builder.name = "EntornoGlobal"
	environment_root.add_child(env_builder)
	env_builder.build_environment()
	_build_world_bounds()


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	update_sectors(player.global_position)


## Punto de entrada único: construye cercanos, activa/desactiva y descarga lejanos.
func update_sectors(pos: Vector3) -> void:
	var points: Array = [pos]
	for o in observers:
		if is_instance_valid(o) and (o as Node).is_inside_tree():
			points.append((o as Node3D).global_position)
	for cfg in SectorConfig.all():
		var id := String(cfg.id)
		var d := INF
		for p in points:
			d = minf(d, (p as Vector3).distance_to(cfg.center as Vector3))
		if d <= BUILD_RADIUS:
			ensure_built(id)
		if not sectors.has(id):
			continue
		if d > KEEP_RADIUS:
			unload(id)
		else:
			_set_active(id, d <= KEEP_RADIUS)
	_update_current_sector(pos)


func add_observer(node: Node3D) -> void:
	if node != null and not observers.has(node):
		observers.append(node)


func remove_observer(node: Node3D) -> void:
	observers.erase(node)


func _update_current_sector(pos: Vector3) -> void:
	var best := ""
	var best_d := INF
	for cfg in SectorConfig.all():
		var dd := pos.distance_to(cfg.center as Vector3)
		if dd < best_d:
			best_d = dd
			best = String(cfg.id)
	if best != current_sector:
		current_sector = best
		current_sector_changed.emit(best, SectorConfig.name_of(best))


func ensure_built(id: String) -> void:
	if sectors.has(id):
		return
	var cfg := SectorConfig.get_sector(id)
	if cfg.is_empty():
		return
	var level := LevelBuilder.new()
	level.name = "Sector_" + id
	level.position = cfg.center
	add_child(level)
	level.build_kind(int(cfg.kind))
	sectors[id] = {"cfg": cfg, "level": level, "active": false}
	sector_built.emit(id)


func _set_active(id: String, on: bool) -> void:
	var sec: Dictionary = sectors[id]
	if bool(sec.get("active", false)) == on:
		return
	sec.active = on
	var level: LevelBuilder = sec.level
	level.visible = on


func unload(id: String) -> void:
	if not sectors.has(id):
		return
	var sec: Dictionary = sectors[id]
	var level: LevelBuilder = sec.level
	level.set_collision_enabled(false)
	level.queue_free()
	sectors.erase(id)
	sector_unloaded.emit(id)


func is_built(id: String) -> bool:
	return sectors.has(id)


func is_active(id: String) -> bool:
	return sectors.has(id) and bool(sectors[id].get("active", false))


func get_level(id: String) -> LevelBuilder:
	if not sectors.has(id):
		return null
	return sectors[id].level


func built_ids() -> Array:
	return sectors.keys()


func active_ids() -> Array:
	var out: Array = []
	for id in sectors.keys():
		if bool(sectors[id].get("active", false)):
			out.append(id)
	return out


## Puntos de aparición en coordenadas globales (local del sector + centro).
func get_spawn_points(id: String) -> Array:
	var level := get_level(id)
	if level == null:
		return []
	var center := SectorConfig.center_of(id)
	var out: Array = []
	for p in level.get_spawn_points():
		out.append(center + (p as Vector3))
	return out


## Puntos de suministros en coordenadas globales.
func get_loot_points(id: String) -> Array:
	var level := get_level(id)
	if level == null:
		return []
	var center := SectorConfig.center_of(id)
	var out: Array = []
	for p in level.get_loot_points():
		out.append(center + (p as Vector3))
	return out


## Entrada recomendada de un sector (borde sur, mirando hacia el centro).
func get_entrance(id: String) -> Vector3:
	return SectorConfig.center_of(id) + Vector3(0, 0.05, 24.0)


func _build_world_bounds() -> void:
	# Límites exteriores del mapa completo: x [-35, 90], z [-395, 35] aprox.
	var body := StaticBody3D.new()
	body.name = "LimitesDelMundo"
	add_child(body)
	var walls := [
		[Vector3(-37.0, 10.0, -180.0), Vector3(1.0, 20.0, 460.0)],
		[Vector3(92.0, 10.0, -180.0), Vector3(1.0, 20.0, 460.0)],
		[Vector3(27.5, 10.0, 37.0), Vector3(131.0, 20.0, 1.0)],
		[Vector3(27.5, 10.0, -397.0), Vector3(131.0, 20.0, 1.0)],
	]
	for w in walls:
		var shape := BoxShape3D.new()
		shape.size = w[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = w[0]
		body.add_child(cs)
