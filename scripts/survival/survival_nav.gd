class_name SurvivalNav
extends RefCounted
## Navegación de grano grueso sobre el grafo de sectores (Etapa 16).
##
## No hay navmesh: el mapa ya está dividido en sectores enlazados. Para ir de un
## punto a otro se calcula el camino BFS de sectores y se usan como waypoints los
## puntos medios de cada enlace (el borde común entre dos sectores), que es zona
## transitable. El NPC luego avanza con física real y desatasco local.

var sector_ids: Array = []


func _init() -> void:
	for cfg in SectorConfig.all():
		sector_ids.append(String(cfg.id))


func sector_at(pos: Vector3) -> String:
	var best := ""
	var best_d := INF
	for cfg in SectorConfig.all():
		var d := pos.distance_to(cfg.center as Vector3)
		if d < best_d:
			best_d = d
			best = String(cfg.id)
	return best


## Camino de sectores (incluye origen y destino).
func path_sectors(from_id: String, to_id: String) -> Array:
	if from_id == to_id or not SectorConfig.has_sector(from_id) or not SectorConfig.has_sector(to_id):
		return [from_id]
	var parent := {from_id: ""}
	var queue: Array = [from_id]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		if cur == to_id:
			break
		for other in sector_ids:
			if parent.has(String(other)):
				continue
			if SectorConfig.are_linked(cur, String(other)):
				parent[String(other)] = cur
				queue.append(String(other))
	if not parent.has(to_id):
		return [from_id, to_id]
	var path: Array = []
	var node := to_id
	while node != "":
		path.push_front(node)
		node = String(parent.get(node, ""))
	return path


## Lista de posiciones a seguir desde `from_pos` hasta `to_pos`.
func waypoints(from_pos: Vector3, to_pos: Vector3) -> Array:
	var a := sector_at(from_pos)
	var b := sector_at(to_pos)
	if a == b:
		return [to_pos]
	var path := path_sectors(a, b)
	var points: Array = []
	for i in range(1, path.size()):
		var prev_center := SectorConfig.center_of(String(path[i - 1]))
		var next_center := SectorConfig.center_of(String(path[i]))
		# Punto medio del enlace = borde común entre ambos sectores.
		points.append(prev_center.lerp(next_center, 0.5) + Vector3(0, 0.05, 0))
		if i < path.size() - 1:
			points.append(next_center + Vector3(0, 0.05, 0))
	points.append(to_pos)
	return points
