class_name LootManager
extends Node
## Distribución de suministros por los sectores cargados (Etapa 11).
## - Un objeto como máximo por punto de aparición (clave "sector:índice").
## - Probabilidad configurable, sin superposiciones y nunca delante del jugador.
## - Límite máximo de objetos activos y liberación de los sectores descargados.
## - La reaparición temporal la gestiona cada Pickup con su respawn_time.

signal item_spawned(pickup)
signal item_removed(pickup)

const MAX_ACTIVE := 14
const REFRESH_INTERVAL := 2.5
const SPAWN_CHANCE := 0.55
const MIN_PLAYER_DISTANCE := 10.0
const MIN_SEPARATION := 2.0

var host: Node3D
var sector_manager: SectorManager
var player: Node3D
var rng := RandomNumberGenerator.new()
## "sector:índice" -> Pickup
var active: Dictionary = {}
var enabled := true
var _timer := 0.0


func setup(host_node: Node3D, sectors: SectorManager, target: Node3D) -> void:
	host = host_node
	sector_manager = sectors
	player = target
	rng.seed = 1944


func _process(delta: float) -> void:
	if not enabled or host == null or sector_manager == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_INTERVAL
		refresh()


## Pasa por los puntos de los sectores activos y crea los objetos que faltan.
func refresh() -> void:
	_free_orphans()
	if player == null or not is_instance_valid(player):
		return
	for sid_v in sector_manager.active_ids():
		var sid := String(sid_v)
		var points := sector_manager.get_loot_points(sid)
		var cfg := SectorConfig.get_sector(sid)
		var kind := int(cfg.get("kind", -1))
		for i in range(points.size()):
			var key := "%s:%d" % [sid, i]
			if active.has(key):
				continue
			if active.size() >= MAX_ACTIVE:
				return
			var pos: Vector3 = points[i]
			if pos.distance_to(player.global_position) < MIN_PLAYER_DISTANCE:
				continue
			if _too_close(pos):
				continue
			if rng.randf() > SPAWN_CHANCE:
				continue
			spawn_item(pos, key, kind)


## Crea un objeto en `pos`. `key` lo identifica dentro del mapa de activos.
## Devuelve null si se alcanzó el tope o si se solaparía con otro objeto.
func spawn_item(pos: Vector3, key: String, sector_kind: int = -1) -> Pickup:
	if active.size() >= MAX_ACTIVE:
		return null
	if _too_close(pos):
		return null
	var p := Pickup.new()
	p.setup(ItemDB.roll(rng, sector_kind))
	p.position = pos
	host.add_child(p)
	p.tree_exited.connect(func(): active.erase(key))
	active[key] = p
	item_spawned.emit(p)
	return p


func _too_close(pos: Vector3) -> bool:
	for p in active.values():
		if is_instance_valid(p) and (p as Node3D).global_position.distance_to(pos) < MIN_SEPARATION:
			return true
	return false


func _free_orphans() -> void:
	for key in active.keys():
		var p = active[key]
		var sid := String(key).split(":")[0]
		if not is_instance_valid(p):
			active.erase(key)
			continue
		if not sector_manager.is_built(sid):
			(p as Node).queue_free()
			active.erase(key)
			item_removed.emit(p)


func active_count() -> int:
	return active.size()


func clear_all() -> void:
	for p in active.values():
		if is_instance_valid(p):
			(p as Node).queue_free()
	active.clear()
