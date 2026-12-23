class_name LootRegistry
extends Node3D
## Registro de recursos del mundo de supervivencia (Etapa 16).
##
## Crea los objetos recogibles de un sector SOLO cuando su geometría está
## construida y activa (carga progresiva), y los libera al descargarse. Valida
## cada punto contra el mundo real antes de instanciar: nunca aparecen objetos
## dentro de muros, bajo el suelo ni en sitios inaccesibles.
##
## Los NPC buscan aquí lo que han visto (distancia + línea de visión); no reciben
## posiciones globales de recursos que no hayan podido observar.

var ctx
var generator: SurvivalWorldGenerator
var layout: Dictionary
## sector_id -> Array[SurvivalPickup]
var spawned: Dictionary = {}
var discarded := 0
var collected := 0


func setup(context, gen: SurvivalWorldGenerator, lay: Dictionary) -> void:
	ctx = context
	generator = gen
	layout = lay


## Instancia los objetos de un sector (idempotente y validado).
func ensure_sector(sector_id: String) -> void:
	if spawned.has(sector_id):
		return
	if not is_inside_tree():
		return
	var nodes: Array = []
	var space := get_world_3d().direct_space_state
	for entry in layout.get("loot", []):
		if String(entry.sector) != sector_id:
			continue
		var pos := generator.validate_point(space, entry.pos as Vector3)
		if pos == Vector3.INF:
			discarded += 1
			continue
		var pickup := SurvivalPickup.new()
		pickup.position = pos
		add_child(pickup)
		pickup.setup(String(entry.item), int(entry.qty), "mapa", sector_id)
		nodes.append(pickup)
	spawned[sector_id] = nodes


func despawn_sector(sector_id: String) -> void:
	if not spawned.has(sector_id):
		return
	for node in spawned[sector_id]:
		if is_instance_valid(node):
			(node as Node).queue_free()
	spawned.erase(sector_id)


## Mantiene sincronizados los sectores construidos y activos.
func update_for(built_ids: Array, active_ids: Array) -> void:
	for id in active_ids:
		if built_ids.has(id):
			ensure_sector(String(id))
	for id in spawned.keys():
		if not active_ids.has(id):
			despawn_sector(String(id))


func active_count() -> int:
	var n := 0
	for id in spawned.keys():
		n += (spawned[id] as Array).size()
	return n


## Recogible disponible más cercano con línea de visión (para NPC y jugador).
func nearest(pos: Vector3, radius: float, require_los: bool = true, exclude: Array = []) -> SurvivalPickup:
	var best: SurvivalPickup = null
	var best_d := radius
	for id in spawned.keys():
		for node in spawned[id]:
			# Comprobar la validez ANTES de convertir: un recogible ya liberado
			# (recogido en el mismo frame) no debe castearse.
			if not is_instance_valid(node):
				continue
			var pickup := node as SurvivalPickup
			if pickup == null or not pickup.available or exclude.has(pickup):
				continue
			var d := pos.distance_to(pickup.global_position)
			if d > best_d:
				continue
			if require_los and not _has_los(pos, pickup.global_position):
				continue
			best_d = d
			best = pickup
	return best


## Todos los recogibles disponibles alrededor (con LOS opcional).
func loot_near(pos: Vector3, radius: float, require_los: bool = true) -> Array:
	var out: Array = []
	for id in spawned.keys():
		for node in spawned[id]:
			if not is_instance_valid(node):
				continue
			var pickup := node as SurvivalPickup
			if pickup == null or not pickup.available:
				continue
			if pos.distance_to(pickup.global_position) > radius:
				continue
			if require_los and not _has_los(pos, pickup.global_position):
				continue
			out.append(pickup)
	return out


func _has_los(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.4, 0), to + Vector3(0, 0.6, 0))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Recoge un objeto y registra el evento de puntuación (origen del mapa).
func collect(pickup: SurvivalPickup, inv: InventoryComponent, actor_id: String) -> bool:
	if pickup == null or not is_instance_valid(pickup):
		return false
	var item := pickup.item_id
	var units := pickup.qty
	if not pickup.collect_by(inv, actor_id):
		return false
	collected += units
	if ctx != null and ctx.scoring != null:
		ctx.scoring.record(actor_id, "loot_map", {"item": item, "units": units, "sector": pickup.sector_id})
	return true


## Suelta un objeto al mundo como recogible REAL (Etapa 19). No entra en
## `spawned` porque no pertenece a ningún sector: vive hasta que se recoge o se
## libera el mundo al terminar la partida.
func drop_item(item_id: String, pos: Vector3, qty_in: int = 1) -> SurvivalPickup:
	if not is_inside_tree() or not SurvivalItemDB.has_item(item_id):
		return null
	var pickup := SurvivalPickup.new()
	pickup.position = pos
	add_child(pickup)
	pickup.setup(item_id, qty_in, "soltado", "")
	return pickup


## Cuántos objetos sueltos hay ahora mismo en el mundo.
func dropped_count() -> int:
	var n := 0
	for child in get_children():
		if child is SurvivalPickup and String((child as SurvivalPickup).origin) == "soltado":
			n += 1
	return n
