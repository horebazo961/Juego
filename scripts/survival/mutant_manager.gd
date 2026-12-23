class_name MutantManager
extends Node3D
## Población mutante del mundo de supervivencia (Etapa 16).
##
## Los territorios vienen del WorldGenerator (uno por zona, con arquetipo y
## jerarquía). Este gestor instancia mutantes SOLO en territorios cercanos al
## jugador y hasta un máximo simultáneo, los descarga a distancia y los
## reaparece tras un enfriamiento. Así el mundo entero tiene ecología mutante
## sin pagar el coste de todos a la vez.

const MAX_ACTIVE := 8
const SPAWN_RADIUS := 130.0
const DESPAWN_RADIUS := 175.0
## Nunca se materializa un mutante encima del jugador.
const MIN_SPAWN_DISTANCE := 28.0
const RESPAWN_SECONDS := 45.0

var ctx
var territories: Array = []
var active: Array = []
## territorio (índice) -> segundos restantes de enfriamiento
var cooldowns: Dictionary = {}
var spawned_total := 0
var _spawn_cd := 0.0


func setup(context, layout: Dictionary) -> void:
	ctx = context
	territories = layout.get("mutant_territories", [])
	cooldowns.clear()
	for i in range(territories.size()):
		cooldowns[i] = 0.0


func update(delta: float, focus_pos: Vector3) -> void:
	# Descarga de los lejanos.
	for m in active.duplicate():
		if not is_instance_valid(m) or (m as MutantEntity).is_dead():
			active.erase(m)
			continue
		if (m as Node3D).global_position.distance_to(focus_pos) > DESPAWN_RADIUS:
			active.erase(m)
			var idx := int((m as Node).get_meta("territory", -1))
			if idx >= 0:
				cooldowns[idx] = RESPAWN_SECONDS * 0.5
			(m as Node).queue_free()
	# Enfriamientos.
	for key in cooldowns.keys():
		cooldowns[key] = maxf(0.0, float(cooldowns[key]) - delta)
	# Aparición en territorios cercanos.
	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	_spawn_cd = 1.5
	if active.size() >= MAX_ACTIVE:
		return
	var candidates: Array = []
	for i in range(territories.size()):
		if float(cooldowns.get(i, 0.0)) > 0.0:
			continue
		var t: Dictionary = territories[i]
		var center: Vector3 = t.center
		var d := center.distance_to(focus_pos)
		if d > SPAWN_RADIUS or d < MIN_SPAWN_DISTANCE:
			continue
		candidates.append({"index": i, "dist": d})
	candidates.sort_custom(func(a, b): return float(a.dist) < float(b.dist))
	if candidates.is_empty():
		return
	var pick: Dictionary = candidates[0]
	var t: Dictionary = territories[int(pick.index)]
	var ground := _ground(center_of(t))
	if ground == Vector3.INF:
		cooldowns[int(pick.index)] = 5.0
		return
	var m := spawn_at(ground, String(t.archetype), center_of(t), float(t.radius), int(t.hierarchy))
	cooldowns[int(pick.index)] = RESPAWN_SECONDS


func center_of(t: Dictionary) -> Vector3:
	return t.center as Vector3


func _ground(pos: Vector3) -> Vector3:
	if not is_inside_tree():
		return pos
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 6, 0), pos + Vector3(0, -6, 0))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return Vector3.INF
	return hit.position + Vector3(0, 0.1, 0)


## Instancia un mutante. Para pruebas puede llamarse directamente.
func spawn_at(pos: Vector3, archetype: String, home: Vector3 = Vector3.ZERO, radius: float = 20.0, hierarchy: int = 0) -> MutantEntity:
	var m := MutantEntity.new()
	m.name = "Mutante_%s_%d" % [archetype, spawned_total]
	add_child(m)
	m.setup(archetype, pos, radius, hierarchy, ctx)
	if home != Vector3.ZERO:
		m.home = home
	active.append(m)
	spawned_total += 1
	return m


func active_mutants() -> Array:
	var out: Array = []
	for m in active:
		if is_instance_valid(m) and not (m as MutantEntity).is_dead():
			out.append(m)
	return out


func nearest(pos: Vector3, radius: float) -> MutantEntity:
	var best: MutantEntity = null
	var best_d := radius
	for m in active_mutants():
		var d := pos.distance_to((m as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = m
	return best


func mutants_near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for m in active_mutants():
		if pos.distance_to((m as Node3D).global_position) <= radius:
			out.append(m)
	return out


## Un ruido (disparo, granada) atrae a los mutantes cercanos.
func hear_noise(pos: Vector3, radius: float = 35.0) -> void:
	for m in mutants_near(pos, radius):
		var e := m as MutantEntity
		e._last_known = pos
		e._memory = maxf(e._memory, 4.0)


## Difunde un objetivo entre el grupo cercano (comportamiento gregario).
func share_target(source: MutantEntity, target_pos: Vector3) -> void:
	for m in mutants_near(source.global_position, 25.0):
		var e := m as MutantEntity
		if not e.context_has_target():
			e._last_known = target_pos
			e._memory = maxf(e._memory, 3.0)


func on_mutant_died(entity: MutantEntity) -> void:
	var idx := int(entity.get_meta("territory", -1))
	if idx >= 0:
		cooldowns[idx] = RESPAWN_SECONDS
	active.erase(entity)


func count_active() -> int:
	return active_mutants().size()


func despawn_all() -> void:
	for m in active:
		if is_instance_valid(m):
			(m as Node).queue_free()
	active.clear()
