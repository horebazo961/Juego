class_name SurvivalWorldGenerator
extends RefCounted
## Generador procedural del mundo de supervivencia (Etapa 16).
##
## Reutiliza la geometría sectorial ya existente (los 10 sectores de SectorConfig)
## y genera a su alrededor el CONTENIDO de cada partida: recursos, peligros,
## territorios mutantes y posiciones iniciales. Todo se deriva de una SEMILLA
## guardada, de modo que la misma semilla produce exactamente el mismo mundo.
##
## No conoce nodos de escena: produce un diccionario (layout) que el resto del
## juego consume. La validación física (suelo, paredes, accesibilidad) se hace
## cuando el mundo está construido, con validate_positions().

var seed := 0
var rng := RandomNumberGenerator.new()
var layout: Dictionary = {}
## Sectores reutilizados, en orden estable (fuente de verdad del mapa).
var sector_ids: Array = []

## Tablas de loot contextuales por punto de interés: un hospital no suelta
## munición de fusil y una armería no suelta agua. Cada POI usa solo su tabla.
const POI_TABLES: Dictionary = {
	"hospital": {"label": "Hospital", "pool": ["bandage", "antibiotics", "painkillers", "radiation_pills", "disinfectant", "splint", "cloth_scrap", "water_bottle"]},
	"pharmacy": {"label": "Farmacia", "pool": ["bandage", "painkillers", "radiation_pills", "antibiotics", "water_bottle"]},
	"houses": {"label": "Viviendas", "pool": ["canned_food", "water_bottle", "cloth_scrap", "backpack", "boots", "rain_coat", "soda", "wood_scrap"]},
	"shop": {"label": "Tienda saqueada", "pool": ["canned_food", "soda", "water_bottle", "lockpick", "backpack", "duct_tape"]},
	"gas_station": {"label": "Gasolinera", "pool": ["fuel_can", "soda", "canned_food", "water_bottle", "scrap_metal", "multitool", "duct_tape"]},
	"checkpoint": {"label": "Puesto de control", "pool": ["rifle_survival", "ammo_rifle", "helmet", "armor_plate", "knife", "bandage"]},
	"vehicles": {"label": "Vehículos abandonados", "pool": ["fuel_can", "scrap_metal", "spring", "duct_tape", "water_bottle"]},
	"camp": {"label": "Campamento", "pool": ["dried_meat", "dirty_water", "rope", "wood_scrap", "knife", "bandage"]},
	"spring": {"label": "Manantial", "pool": ["dirty_water", "water_bottle", "chem"]},
	"lair": {"label": "Guarida", "pool": ["knife", "dried_meat", "radiation_pills", "gas_mask"]},
	"armory": {"label": "Armería", "pool": ["rifle_survival", "shotgun_survival", "ammo_rifle", "shells", "armor_plate", "helmet", "repair_kit"]},
	"barracks": {"label": "Barracones", "pool": ["pistol_survival", "ammo_9mm", "bandage", "canned_food", "water_bottle", "boots"]},
	"depot": {"label": "Depósito militar", "pool": ["fuel_can", "scrap_metal", "electronics", "spring", "armor_plate"]},
	"warehouse": {"label": "Almacén", "pool": ["scrap_metal", "wood_scrap", "duct_tape", "spring", "electronics", "multitool", "backpack"]},
	"workshop": {"label": "Taller", "pool": ["repair_kit", "multitool", "scrap_metal", "bolt_polished", "grip_tape", "stock_wood"]},
	"generator": {"label": "Generador", "pool": ["fuel_can", "electronics", "scrap_metal", "duct_tape"]},
	"command_post": {"label": "Puesto de mando", "pool": ["radio", "map_fragment", "note", "rifle_survival", "ammo_rifle", "scope_old"]},
	"tower": {"label": "Torre de vigilancia", "pool": ["scope_old", "ammo_rifle", "map_fragment", "flashlight"]},
	"crater": {"label": "Cráter radiactivo", "pool": ["radiation_pills", "gas_mask", "hazmat_vest", "scope_old", "electronics"]},
	"lab": {"label": "Laboratorio improvisado", "pool": ["radiation_pills", "antibiotics", "chem", "electronics", "note"]},
}

## POIs que tiene cada tipo de zona (contexto del entorno).
const ZONE_POIS: Dictionary = {
	"urban": ["houses", "shop", "gas_station"],
	"medical": ["hospital", "pharmacy", "houses"],
	"road": ["gas_station", "checkpoint", "vehicles"],
	"forest": ["camp", "spring", "lair"],
	"military": ["armory", "barracks", "depot"],
	"warehouse": ["warehouse", "workshop", "generator"],
	"high_risk": ["command_post", "tower"],
	"contaminated": ["crater", "lab"],
}


func generate(seed_value: int = -1) -> Dictionary:
	seed = seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system()) ^ randi()
	rng.seed = seed
	layout = {
		"seed": seed,
		"zones": {},
		"survivor_spawns": [],
		"mutant_territories": [],
		"contamination": [],
		"loot": [],
		"start_hour": rng.randf_range(7.0, 17.0),
		"weather_seed": seed + 17,
	}
	sector_ids = []
	for cfg in SectorConfig.all():
		sector_ids.append(String(cfg.id))
	for cfg in SectorConfig.all():
		_generate_zone(cfg)
	_generate_survivor_spawns()
	_generate_mutant_territories()
	return layout


func _generate_zone(cfg: Dictionary) -> void:
	var id := String(cfg.id)
	var center: Vector3 = cfg.center
	var meta := SurvivalConfig.zone_of(id)
	var kind := int(cfg.kind)
	var zone := {
		"id": id,
		"name": String(meta.label),
		"type": String(meta.type),
		"kind": kind,
		"center": center,
		"radius": SectorConfig.SIZE * 0.5,
		"contamination": float(meta.contamination),
		"mutant_density": int(meta.mutant_density),
		"loot_points": [],
		"loot_pool": _loot_pool_for(zone_type_of(String(meta.type))),
	}
	# Puntos de interés con loot contextual: cada edificio usa su propia tabla.
	var pois := _generate_pois(center, String(meta.type))
	zone["pois"] = pois
	for poi in pois:
		var poi_count := 4 + rng.randi_range(0, 3)
		var pool: Array = POI_TABLES[String(poi.type)].pool
		for i in range(poi_count):
			var angle := rng.randf() * TAU
			var radius := sqrt(rng.randf()) * float(poi.radius)
			var pos: Vector3 = (poi.center as Vector3) + Vector3(cos(angle) * radius, 0.05, sin(angle) * radius)
			zone.loot_points.append(pos)
			var item := _weighted_pick(pool)
			layout.loot.append({"sector": id, "pos": pos, "item": item, "qty": _qty_for(item), "poi": String(poi.type)})
	# Recursos sueltos en la calle (contexto general de la zona).
	for i in range(3 + int(meta.mutant_density)):
		var angle := rng.randf() * TAU
		var radius := sqrt(rng.randf()) * (SectorConfig.SIZE * 0.35)
		var pos := center + Vector3(cos(angle) * radius, 0.05, sin(angle) * radius)
		zone.loot_points.append(pos)
		var item := _weighted_pick(zone.loot_pool)
		layout.loot.append({"sector": id, "pos": pos, "item": item, "qty": _qty_for(item), "poi": "calle"})
	# Contaminación ambiental.
	if zone.contamination >= 0.3:
		var cont := {
			"sector": id,
			"center": center,
			"radius": 18.0 + zone.contamination * 14.0,
			"level": zone.contamination * 0.55,
		}
		layout.contamination.append(cont)
		zone["contamination_zone"] = cont
	layout.zones[id] = zone


static func zone_type_of(type_name: String) -> String:
	return type_name


## Coloca los POIs de un sector según su tipo, con separación razonable.
func _generate_pois(center: Vector3, zone_type: String) -> Array:
	var types: Array = ZONE_POIS.get(zone_type, ["houses", "shop"])
	var out: Array = []
	for i in range(types.size()):
		var poi_type := String(types[i])
		var placed := false
		for attempt in range(12):
			var angle := rng.randf() * TAU
			var radius := rng.randf_range(9.0, 21.0)
			var pos := center + Vector3(cos(angle) * radius, 0.05, sin(angle) * radius)
			var ok := true
			for existing in out:
				if (existing.center as Vector3).distance_to(pos) < 9.0:
					ok = false
					break
			if ok:
				out.append({"type": poi_type, "label": String(POI_TABLES[poi_type].label),
					"center": pos, "radius": rng.randf_range(5.5, 9.0)})
				placed = true
				break
		if not placed:
			out.append({"type": poi_type, "label": String(POI_TABLES[poi_type].label),
				"center": center + Vector3(rng.randf_range(-18, 18), 0.05, rng.randf_range(-18, 18)),
				"radius": 6.0})
	return out


## Ta bla de loot de un POI concreto (para pruebas e interfaz).
static func poi_pool(poi_type: String) -> Array:
	return (POI_TABLES.get(poi_type, {"pool": []}) as Dictionary).pool


static func poi_label(poi_type: String) -> String:
	return String(POI_TABLES.get(poi_type, {"label": poi_type})["label"])


func _loot_pool_for(zone_type: String) -> Array:
	var c := SurvivalItemDB.Category
	match zone_type:
		"medical":
			return SurvivalItemDB.by_category(c.MEDS) + SurvivalItemDB.by_category(c.MEDICAL) + ["water_bottle", "cloth_scrap"]
		"military":
			return SurvivalItemDB.by_category(c.WEAPON) + SurvivalItemDB.by_category(c.AMMO) + SurvivalItemDB.by_category(c.PROTECTION) + ["bandage"]
		"warehouse":
			return SurvivalItemDB.by_category(c.CRAFTING) + SurvivalItemDB.by_category(c.ARTIFACTS) + SurvivalItemDB.by_category(c.TOOLS)
		"forest":
			return ["dried_meat", "water_bottle", "dirty_water", "wood_scrap", "cloth_scrap", "knife"]
		"contaminated":
			return SurvivalItemDB.by_category(c.ARTIFACTS) + ["radiation_pills", "gas_mask", "hazmat_vest", "dirty_water"]
		"high_risk":
			return SurvivalItemDB.by_category(c.WEAPON) + SurvivalItemDB.by_category(c.AMMO) + SurvivalItemDB.by_category(c.ARTIFACTS)
		"road":
			return SurvivalItemDB.by_category(c.FOOD) + SurvivalItemDB.by_category(c.WATER) + ["scrap_metal", "bandage"]
		_:
			return SurvivalItemDB.by_category(c.FOOD) + SurvivalItemDB.by_category(c.WATER) + SurvivalItemDB.by_category(c.SURVIVAL) + SurvivalItemDB.by_category(c.MEDICAL)


## Peso relativo por categoría (Etapa 20): las armas y la munición son raras,
## la comida, el agua y los materiales son comunes. Da una curva de escasez
## tipo DayZ sin tocar las tablas contextuales de cada POI.
const LOOT_WEIGHTS: Dictionary = {
	0: 1.00,  # FOOD
	1: 1.00,  # WATER
	2: 0.90,  # MEDS
	3: 0.90,  # MEDICAL
	4: 0.35,  # WEAPON
	5: 0.60,  # AMMO
	6: 0.70,  # PROTECTION
	7: 0.70,  # TOOLS
	8: 1.00,  # CRAFTING
	9: 0.50,  # ARTIFACTS
}


## Elige un objeto del pool con pesos por categoría (armas raras).
func _weighted_pick(pool: Array) -> String:
	if pool.is_empty():
		return ""
	var total := 0.0
	for id in pool:
		total += _loot_weight(String(id))
	var roll := rng.randf() * total
	for id in pool:
		roll -= _loot_weight(String(id))
		if roll <= 0.0:
			return String(id)
	return String(pool[pool.size() - 1])


func _loot_weight(id: String) -> float:
	var cat := int(SurvivalItemDB.get_item(id).get("cat", -1))
	return float(LOOT_WEIGHTS.get(cat, 1.0))


func _qty_for(item_id: String) -> int:
	var it := SurvivalItemDB.get_item(item_id)
	var stack := int(it.get("stack", 1))
	if stack <= 1:
		return 1
	return rng.randi_range(1, mini(stack, 4))


func _generate_survivor_spawns() -> void:
	# El jugador empieza en una de las tres primeras zonas, sobre la calle del
	# sector (no entre edificios), y los NPC se reparten por todo el mapa con
	# separación mínima. Las posiciones se validan contra el mundo al instanciar.
	var spawns: Array = []
	var player_sector := String(sector_ids[rng.randi() % mini(3, sector_ids.size())])
	var player_center := SectorConfig.center_of(player_sector)
	spawns.append(player_center + Vector3(rng.randf_range(-3.0, 3.0), 0.05, rng.randf_range(-16.0, 16.0)))
	var sectors := SectorConfig.all()
	var tries := 0
	while spawns.size() < SurvivalConfig.SURVIVOR_COUNT and tries < 400:
		tries += 1
		var cfg: Dictionary = sectors[rng.randi() % sectors.size()]
		var center: Vector3 = cfg.center
		var pos := center + Vector3(rng.randf_range(-4.0, 4.0), 0.05, rng.randf_range(-20.0, 20.0))
		var ok := true
		for s in spawns:
			if (s as Vector3).distance_to(pos) < 16.0:
				ok = false
				break
		if ok:
			spawns.append(pos)
	layout.survivor_spawns = spawns


func _generate_mutant_territories() -> void:
	var archetypes := SurvivalConfig.MUTANT_ARCHETYPES.keys()
	for id in layout.zones.keys():
		var zone: Dictionary = layout.zones[id]
		var count := 1 + int(zone.mutant_density)
		for i in range(count):
			var center: Vector3 = zone.center + Vector3(rng.randf_range(-18, 18), 0.0, rng.randf_range(-18, 18))
			var archetype := String(archetypes[rng.randi() % archetypes.size()])
			# Sesgo ecológico: bosque → acechador/corredor; contaminado → bruto.
			if String(zone.type) == "forest":
				archetype = "stalker" if rng.randf() < 0.6 else "runner"
			elif String(zone.type) == "contaminated":
				archetype = "brute" if rng.randf() < 0.55 else "runner"
			elif String(zone.type) == "military":
				archetype = "runner" if rng.randf() < 0.5 else "stalker"
			layout.mutant_territories.append({
				"sector": id, "center": center, "radius": rng.randf_range(16.0, 26.0),
				"archetype": archetype, "hierarchy": rng.randi_range(0, 3),
			})


## Firma estable del layout: sirve para comprobar la reproducibilidad por semilla.
func signature() -> String:
	var parts: Array = ["seed=%d" % seed]
	var loot_keys: Array = []
	for l in layout.loot:
		loot_keys.append("%s|%s|%d|%d|%d" % [l.item, l.sector, int(l.pos.x), int(l.pos.y), int(l.pos.z)])
	loot_keys.sort()
	parts.append("loot=" + ",".join(loot_keys))
	var spawn_keys: Array = []
	for s in layout.survivor_spawns:
		spawn_keys.append("%d|%d" % [int(s.x), int(s.z)])
	parts.append("spawns=" + ",".join(spawn_keys))
	var terr_keys: Array = []
	for t in layout.mutant_territories:
		terr_keys.append("%s|%s|%d" % [t.archetype, t.sector, int(t.hierarchy)])
	terr_keys.sort()
	parts.append("mutants=" + ",".join(terr_keys))
	return ";".join(parts)


func zone_count() -> int:
	return layout.zones.size()


func total_loot() -> int:
	return layout.loot.size()


func total_territories() -> int:
	return layout.mutant_territories.size()


# ---------------------------------------------------------------------------
# Validación física
# ---------------------------------------------------------------------------

## Comprueba cada punto contra el mundo construido: debe haber suelo bajo él y
## espacio libre (cápsula de un superviviente) para no quedar dentro de muros,
## bajo el suelo ni en lugares inaccesibles.
## Devuelve {"loot": [válidos], "spawns": [válidos], "rejected": n}.
func validate_positions(space: PhysicsDirectSpaceState3D) -> Dictionary:
	var valid_loot: Array = []
	var rejected := 0
	for l in layout.loot:
		var p: Vector3 = l.pos
		var ground := _ground_point(space, p)
		if ground == Vector3.INF or not _has_space(space, ground + Vector3(0, 0.95, 0)):
			rejected += 1
			continue
		var entry: Dictionary = l.duplicate()
		entry.pos = ground + Vector3(0, 0.12, 0)
		valid_loot.append(entry)
	var valid_spawns: Array = []
	for s in layout.survivor_spawns:
		var ground := _ground_point(space, s)
		if ground == Vector3.INF or not _has_space(space, ground + Vector3(0, 1.0, 0)):
			rejected += 1
			continue
		valid_spawns.append(ground + Vector3(0, 0.1, 0))
	return {"loot": valid_loot, "spawns": valid_spawns, "rejected": rejected}


## Valida un punto suelto: suelo alcanzable y espacio libre. Devuelve la
## posición corregida sobre el suelo o Vector3.INF si no es válido.
func validate_point(space: PhysicsDirectSpaceState3D, p: Vector3) -> Vector3:
	var ground := _ground_point(space, p)
	# Cápsula centrada a 0,95 m: pies sobre el suelo y espacio para un superviviente.
	if ground == Vector3.INF or not _has_space(space, ground + Vector3(0, 0.95, 0)):
		return Vector3.INF
	return ground + Vector3(0, 0.12, 0)


func _ground_point(space: PhysicsDirectSpaceState3D, p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p + Vector3(0, -4.0, 0))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return Vector3.INF
	return hit.position


func _has_space(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()
