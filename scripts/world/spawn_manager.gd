class_name SpawnManager
extends RefCounted
## Crea enemigos en los puntos de aparición de un sector y lleva la cuenta de vivos.
## Es un objeto auxiliar (RefCounted): los enemigos se añaden al nodo anfitrión del
## mundo para conservar la estructura de escena existente (main.tscn los ve como
## hijos directos del mundo, igual que antes de la Etapa 10).

signal enemy_spawned(enemy)
signal enemy_eliminated(enemy)
signal wave_cleared

const ENEMY_SCRIPT := "res://scripts/enemy.gd"

var host: Node3D
var sector_manager: SectorManager
var player: Node3D
var squad = null
var enemies: Array = []
var last_wave_size := 0


func setup(host_node: Node3D, sectors: SectorManager, target_player: Node3D, squad_coordinator = null) -> void:
	host = host_node
	sector_manager = sectors
	player = target_player
	squad = squad_coordinator


## Aparición de una oleada en un sector. Devuelve los enemigos creados.
func spawn_wave(sector_id: String, count: int, class_ids: Array = []) -> Array:
	var created: Array = []
	if host == null or sector_manager == null:
		return created
	var points := sector_manager.get_spawn_points(sector_id)
	if points.is_empty():
		return created
	var enemy_script: GDScript = load(ENEMY_SCRIPT)
	for i in range(count):
		var e: CharacterBody3D = enemy_script.new()
		var base: Vector3 = points[i % points.size()]
		# Separación en espiral para que no se solapen en el mismo punto.
		var angle := float(i) * 2.399
		var radius := 1.2 + 0.7 * float(i / maxi(points.size(), 1))
		e.position = base + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		e.player = player
		if not class_ids.is_empty() and e.has_method("set_enemy_class"):
			e.set_enemy_class(String(class_ids[i % class_ids.size()]))
		if squad != null and e.has_method("attach_squad"):
			e.attach_squad(squad)
		e.eliminated.connect(_on_enemy_eliminated.bind(e))
		host.add_child(e)
		enemies.append(e)
		created.append(e)
		enemy_spawned.emit(e)
	last_wave_size = created.size()
	return created


func _on_enemy_eliminated(e: Node) -> void:
	enemies.erase(e)
	enemy_eliminated.emit(e)
	if alive_count() == 0:
		wave_cleared.emit()


func alive_count() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and int(e.health) > 0:
			n += 1
	return n


func clear_all() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
