class_name SectorConfig
extends RefCounted
## Definición de los sectores del mundo (Etapa 10).
## Un sector es una parcela de SIZE x SIZE metros con un tipo de escenario.
## Los centros están separados exactamente para que las parcelas se toquen
## borde con borde: el jugador camina de un sector a otro por los bordes
## abiertos (no hay paredes invisibles entre sectores).
##
## Este archivo es la única fuente de verdad del mapa: SectorManager,
## SpawnManager, LootManager y MissionManager leen de aquí.

enum Kind { VILLAGE, RESIDENTIAL, ROAD, FOREST, TRENCHES, SUPPLY, ENEMY_BASE, INDUSTRIAL, OBSERVATION, OPEN_FIELD }

const SIZE := 60.0

## id, nombre visible, tipo, centro, enlaces (se interpretan en ambos sentidos).
const SECTORS: Array = [
	{"id": "pueblo", "name": "PUEBLO DESTRUIDO", "kind": Kind.VILLAGE, "center": Vector3(0, 0, 0), "links": ["residencial"]},
	{"id": "residencial", "name": "ZONA RESIDENCIAL", "kind": Kind.RESIDENTIAL, "center": Vector3(0, 0, -65), "links": ["pueblo", "carretera"]},
	{"id": "carretera", "name": "CARRETERA MILITAR", "kind": Kind.ROAD, "center": Vector3(0, 0, -125), "links": ["residencial", "bosque"]},
	{"id": "bosque", "name": "BOSQUE", "kind": Kind.FOREST, "center": Vector3(0, 0, -185), "links": ["carretera", "trincheras", "suministros"]},
	{"id": "trincheras", "name": "TRINCHERAS", "kind": Kind.TRENCHES, "center": Vector3(0, 0, -245), "links": ["bosque", "base_enemiga", "industrial"]},
	{"id": "suministros", "name": "PUESTO DE SUMINISTROS", "kind": Kind.SUPPLY, "center": Vector3(60, 0, -185), "links": ["bosque"]},
	{"id": "base_enemiga", "name": "BASE MILITAR ENEMIGA", "kind": Kind.ENEMY_BASE, "center": Vector3(60, 0, -245), "links": ["trincheras"]},
	{"id": "industrial", "name": "ZONA INDUSTRIAL", "kind": Kind.INDUSTRIAL, "center": Vector3(0, 0, -305), "links": ["trincheras", "observacion", "campo_abierto"]},
	{"id": "observacion", "name": "PUESTO DE OBSERVACIÓN", "kind": Kind.OBSERVATION, "center": Vector3(60, 0, -305), "links": ["industrial"]},
	{"id": "campo_abierto", "name": "CAMPO DE BATALLA ABIERTO", "kind": Kind.OPEN_FIELD, "center": Vector3(0, 0, -365), "links": ["industrial"]},
]

const KIND_NAMES: Dictionary = {
	Kind.VILLAGE: "Pueblo", Kind.RESIDENTIAL: "Residencial", Kind.ROAD: "Carretera",
	Kind.FOREST: "Bosque", Kind.TRENCHES: "Trincheras", Kind.SUPPLY: "Suministros",
	Kind.ENEMY_BASE: "Base enemiga", Kind.INDUSTRIAL: "Industrial",
	Kind.OBSERVATION: "Observación", Kind.OPEN_FIELD: "Campo abierto",
}


static func all() -> Array:
	return SECTORS


static func count() -> int:
	return SECTORS.size()


static func get_sector(id: String) -> Dictionary:
	for s in SECTORS:
		if String(s.id) == id:
			return s
	return {}


static func has_sector(id: String) -> bool:
	return not get_sector(id).is_empty()


static func index_of(id: String) -> int:
	for i in range(SECTORS.size()):
		if String(SECTORS[i].id) == id:
			return i
	return -1


static func first_id() -> String:
	return String(SECTORS[0].id)


static func center_of(id: String) -> Vector3:
	var s := get_sector(id)
	return s.get("center", Vector3.ZERO) as Vector3


static func name_of(id: String) -> String:
	var s := get_sector(id)
	return String(s.get("name", id))


static func kind_name(kind: int) -> String:
	return String(KIND_NAMES.get(kind, "Desconocido"))


## Relación bidireccional: a enlaza con b si cualquiera de los dos lo declara.
static func are_linked(a: String, b: String) -> bool:
	var sa := get_sector(a)
	var sb := get_sector(b)
	if sa.is_empty() or sb.is_empty():
		return false
	return (sa.links as Array).has(b) or (sb.links as Array).has(a)


## Comprueba que todos los enlaces apuntan a sectores existentes y son recíprocos
## en la práctica (cada sector alcanza todo el mapa). Devuelve la lista de errores.
static func validate() -> Array:
	var errors: Array = []
	var ids: Array = []
	for s in SECTORS:
		ids.append(String(s.id))
	if ids.size() != 10:
		errors.append("se esperaban 10 sectores y hay %d" % ids.size())
	for s in SECTORS:
		for target in s.links:
			if not ids.has(String(target)):
				errors.append("%s enlaza con %s, que no existe" % [s.id, target])
	# Conectividad: BFS desde el primero debe alcanzar todos.
	var reachable := {first_id(): true}
	var queue: Array = [first_id()]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for s in SECTORS:
			if String(s.id) == cur:
				for target in s.links:
					if not reachable.has(String(target)):
						reachable[String(target)] = true
						queue.append(String(target))
				break
	# Enlaces declarados solo en un sentido también cuentan como bidireccionales.
	for s in SECTORS:
		for target in s.links:
			if reachable.has(String(target)):
				reachable[String(s.id)] = true
	for id in ids:
		if not reachable.has(id):
			errors.append("sector inalcanzable: %s" % id)
	return errors
