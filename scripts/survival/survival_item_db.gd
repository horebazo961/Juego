class_name SurvivalItemDB
extends RefCounted
## Catálogo de objetos del modo de supervivencia (Etapa 16).
## 12 categorías, con peso, apilado, descripción, efectos y (para armas y
## componentes) etiquetas, ranuras y estadísticas. InventoryComponent,
## CraftingSystem, WeaponModSystem, WorldGenerator y el HUD leen de aquí.

enum Category {
	FOOD, WATER, MEDS, MEDICAL, WEAPON, AMMO, PROTECTION,
	TOOLS, CRAFTING, ARTIFACTS, SURVIVAL, INFO,
}

const CATEGORY_NAMES: Dictionary = {
	Category.FOOD: "Comida", Category.WATER: "Agua", Category.MEDS: "Medicamentos",
	Category.MEDICAL: "Material médico", Category.WEAPON: "Armas", Category.AMMO: "Munición",
	Category.PROTECTION: "Protección", Category.TOOLS: "Herramientas",
	Category.CRAFTING: "Materiales", Category.ARTIFACTS: "Artefactos",
	Category.SURVIVAL: "Supervivencia", Category.INFO: "Información",
}

const ITEMS: Dictionary = {
	# --- Comida ---
	"canned_food": {"name": "Lata de conserva", "cat": Category.FOOD, "weight": 0.4, "stack": 5,
		"desc": "Comida en buen estado.", "effects": {"nutrition": 32.0, "hydration": 4.0}},
	"dried_meat": {"name": "Carne seca", "cat": Category.FOOD, "weight": 0.2, "stack": 8,
		"desc": "Proteína duradera.", "effects": {"nutrition": 24.0, "hydration": -6.0}},
	"energy_bar": {"name": "Barrita energética", "cat": Category.FOOD, "weight": 0.1, "stack": 10,
		"desc": "Rápida, algo seca.", "effects": {"nutrition": 14.0, "energy": 8.0, "hydration": -3.0}},
	"rotten_food": {"name": "Comida podrida", "cat": Category.FOOD, "weight": 0.4, "stack": 5,
		"desc": "Riesgo de infección.", "effects": {"nutrition": 18.0, "infection": 12.0, "stress": 4.0}},
	# --- Agua ---
	"water_bottle": {"name": "Botella de agua", "cat": Category.WATER, "weight": 0.6, "stack": 4,
		"desc": "Agua limpia.", "effects": {"hydration": 38.0}},
	"dirty_water": {"name": "Agua estancada", "cat": Category.WATER, "weight": 0.6, "stack": 4,
		"desc": "Puede enfermar.", "effects": {"hydration": 30.0, "infection": 9.0}},
	"soda": {"name": "Refresco rancio", "cat": Category.WATER, "weight": 0.45, "stack": 6,
		"desc": "Hidrata algo y da energía.", "effects": {"hydration": 16.0, "energy": 6.0}},
	# --- Medicamentos ---
	"bandage": {"name": "Vendaje", "cat": Category.MEDS, "weight": 0.1, "stack": 10,
		"desc": "Detiene hemorragias.", "effects": {"bleeding": -45.0, "health": 6.0}},
	"antibiotics": {"name": "Antibióticos", "cat": Category.MEDS, "weight": 0.1, "stack": 6,
		"desc": "Combate infecciones.", "effects": {"infection": -40.0, "health": 4.0}},
	"painkillers": {"name": "Analgésicos", "cat": Category.MEDS, "weight": 0.1, "stack": 8,
		"desc": "Reduce el dolor y el estrés.", "effects": {"stress": -18.0, "fear": -10.0, "health": 2.0}},
	"radiation_pills": {"name": "Pastillas antiradiación", "cat": Category.MEDS, "weight": 0.1, "stack": 6,
		"desc": "Elimina radiación acumulada.", "effects": {"radiation": -35.0}},
	"stimulant": {"name": "Estimulante", "cat": Category.MEDS, "weight": 0.1, "stack": 4,
		"desc": "Quita el cansancio a cambio de salud.", "effects": {"energy": 40.0, "sleep": 20.0, "health": -4.0}},
	# --- Material médico ---
	"cloth_scrap": {"name": "Trapo limpio", "cat": Category.MEDICAL, "weight": 0.05, "stack": 20,
		"desc": "Material para vendajes.", "effects": {}},
	"disinfectant": {"name": "Desinfectante", "cat": Category.MEDICAL, "weight": 0.2, "stack": 5,
		"desc": "Reduce infección.", "effects": {"infection": -15.0}},
	"splint": {"name": "Férula", "cat": Category.MEDICAL, "weight": 0.3, "stack": 3,
		"desc": "Recupera movilidad tras una caída.", "effects": {"health": 12.0, "stress": -5.0}},
	# --- Armas ---
	"pistol_survival": {"name": "Pistola oxidada", "cat": Category.WEAPON, "weight": 1.1, "stack": 1,
		"desc": "Arma corta fiable a corta distancia.",
		"stats": {"accuracy": 0.55, "recoil": 0.35, "stability": 0.5, "durability": 70.0,
			"reload": 1.4, "weight": 1.1, "capacity": 8, "reliability": 0.85, "damage": 18},
		"tags": ["pistol"]},
	"rifle_survival": {"name": "Fusil de supervivencia", "cat": Category.WEAPON, "weight": 3.4, "stack": 1,
		"desc": "Fusil semiautomático de largo alcance.",
		"stats": {"accuracy": 0.72, "recoil": 0.6, "stability": 0.42, "durability": 85.0,
			"reload": 2.2, "weight": 3.4, "capacity": 5, "reliability": 0.8, "damage": 45},
		"tags": ["rifle"]},
	"shotgun_survival": {"name": "Escopeta recortada", "cat": Category.WEAPON, "weight": 3.0, "stack": 1,
		"desc": "Devastadora de cerca.", "stats": {"accuracy": 0.35, "recoil": 0.9, "stability": 0.3,
			"durability": 60.0, "reload": 2.8, "weight": 3.0, "capacity": 2, "reliability": 0.75, "damage": 70},
		"tags": ["shotgun"]},
	"knife": {"name": "Cuchillo de caza", "cat": Category.WEAPON, "weight": 0.4, "stack": 1,
		"desc": "Cuerpo a cuerpo silencioso.", "stats": {"damage": 22, "accuracy": 0.9, "recoil": 0.0,
			"stability": 0.9, "durability": 55.0, "reload": 0.0, "weight": 0.4, "capacity": 0, "reliability": 1.0},
		"tags": ["melee"]},
	# --- Munición ---
	"ammo_9mm": {"name": "Munición 9 mm", "cat": Category.AMMO, "weight": 0.01, "stack": 60,
		"desc": "Para pistola.", "ammo_for": "pistol_survival", "amount": 8},
	"ammo_rifle": {"name": "Munición de fusil", "cat": Category.AMMO, "weight": 0.02, "stack": 40,
		"desc": "Para fusil.", "ammo_for": "rifle_survival", "amount": 5},
	"shells": {"name": "Cartuchos", "cat": Category.AMMO, "weight": 0.03, "stack": 30,
		"desc": "Para escopeta.", "ammo_for": "shotgun_survival", "amount": 2},
	# --- Protección ---
	"gas_mask": {"name": "Máscara de gas", "cat": Category.PROTECTION, "weight": 0.7, "stack": 1,
		"desc": "Reduce radiación e infección.", "protection": {"radiation": 0.45, "infection": 0.3}},
	"hazmat_vest": {"name": "Traje antirradiación", "cat": Category.PROTECTION, "weight": 2.2, "stack": 1,
		"desc": "Protección alta, pesada.", "protection": {"radiation": 0.75, "cold": 0.4}},
	"armor_plate": {"name": "Placa balística", "cat": Category.PROTECTION, "weight": 2.5, "stack": 1,
		"desc": "Reduce daño de bala.", "protection": {"damage": 0.35}},
	"helmet": {"name": "Casco militar", "cat": Category.PROTECTION, "weight": 1.2, "stack": 1,
		"desc": "Reduce daño en la cabeza.", "protection": {"damage": 0.2}},
	# --- Herramientas ---
	"multitool": {"name": "Multiherramienta", "cat": Category.TOOLS, "weight": 0.5, "stack": 1,
		"desc": "Permite fabricar y reparar.", "tool_tag": "craft"},
	"flashlight": {"name": "Linterna", "cat": Category.TOOLS, "weight": 0.4, "stack": 1,
		"desc": "Mejora la visión nocturna.", "tool_tag": "light"},
	"water_filter": {"name": "Filtro de agua", "cat": Category.TOOLS, "weight": 0.8, "stack": 1,
		"desc": "Purifica agua sucia.", "tool_tag": "water"},
	"repair_kit": {"name": "Kit de reparación", "cat": Category.TOOLS, "weight": 0.9, "stack": 2,
		"desc": "Repara armas.", "tool_tag": "repair", "charge": 3},
	# --- Materiales ---
	"scrap_metal": {"name": "Chatarra metálica", "cat": Category.CRAFTING, "weight": 0.3, "stack": 30,
		"desc": "Material básico.", "effects": {}},
	"wood_scrap": {"name": "Madera rota", "cat": Category.CRAFTING, "weight": 0.2, "stack": 30,
		"desc": "Material básico.", "effects": {}},
	"chem": {"name": "Químicos", "cat": Category.CRAFTING, "weight": 0.15, "stack": 20,
		"desc": "Para purificar y fabricar.", "effects": {}},
	"electronics": {"name": "Electrónica", "cat": Category.CRAFTING, "weight": 0.1, "stack": 20,
		"desc": "Para visores y radios.", "effects": {}},
	"spring": {"name": "Muelle", "cat": Category.CRAFTING, "weight": 0.05, "stack": 20,
		"desc": "Para cargadores.", "effects": {}},
	"fuel_can": {"name": "Bidón de combustible", "cat": Category.CRAFTING, "weight": 2.0, "stack": 3,
		"desc": "Combustible para generadores e incendios.", "effects": {}},
	"duct_tape": {"name": "Cinta americana", "cat": Category.CRAFTING, "weight": 0.1, "stack": 20,
		"desc": "Repara equipo y fija piezas.", "effects": {}},
	"rain_coat": {"name": "Chubasquero", "cat": Category.PROTECTION, "weight": 0.8, "stack": 1,
		"desc": "Protege del frío y la lluvia.", "protection": {"cold": 0.35}},
	"boots": {"name": "Botas de campo", "cat": Category.PROTECTION, "weight": 1.0, "stack": 1,
		"desc": "Mejoran la movilidad en terreno difícil.", "protection": {"damage": 0.08}},
	# --- Artefactos / componentes ---
	"grip_tape": {"name": "Empuñadura de cinta", "cat": Category.ARTIFACTS, "weight": 0.1, "stack": 3,
		"desc": "Mejora la estabilidad.", "slot": "grip", "compat": ["rifle", "pistol", "shotgun"],
		"stats": {"stability": 0.12, "recoil": -0.08}},
	"stock_wood": {"name": "Culata de madera", "cat": Category.ARTIFACTS, "weight": 0.5, "stack": 2,
		"desc": "Mejora la precisión.", "slot": "stock", "compat": ["rifle", "shotgun"],
		"stats": {"accuracy": 0.10, "recoil": -0.10, "weight": 0.5}},
	"magazine_ext": {"name": "Cargador extendido", "cat": Category.ARTIFACTS, "weight": 0.2, "stack": 2,
		"desc": "Aumenta la capacidad.", "slot": "magazine", "compat": ["rifle", "pistol"],
		"stats": {"capacity": 4, "reload": 0.15}},
	"scope_old": {"name": "Visor desgastado", "cat": Category.ARTIFACTS, "weight": 0.3, "stack": 2,
		"desc": "Mejora la puntería a distancia.", "slot": "scope", "compat": ["rifle"],
		"stats": {"accuracy": 0.18, "stability": -0.04}},
	"bolt_polished": {"name": "Cerrojo pulido", "cat": Category.ARTIFACTS, "weight": 0.1, "stack": 2,
		"desc": "Recarga más rápida.", "slot": "mechanical", "compat": ["rifle", "pistol"],
		"stats": {"reload": -0.2, "reliability": 0.06}},
	"repair_parts": {"name": "Piezas de reparación", "cat": Category.ARTIFACTS, "weight": 0.2, "stack": 6,
		"desc": "Restaura durabilidad.", "slot": "repair", "compat": ["rifle", "pistol", "shotgun"],
		"stats": {"durability": 15.0}},
	# --- Supervivencia ---
	"backpack": {"name": "Mochila vieja", "cat": Category.SURVIVAL, "weight": 0.6, "stack": 1,
		"desc": "Aumenta la capacidad de carga.", "capacity_bonus": 6.0},
	"rope": {"name": "Cuerda", "cat": Category.SURVIVAL, "weight": 0.5, "stack": 3,
		"desc": "Útil para fabricar y descender.", "effects": {}},
	"flare": {"name": "Bengala", "cat": Category.SURVIVAL, "weight": 0.2, "stack": 4,
		"desc": "Ilumina y espanta mutantes.", "effects": {"fear": -10.0}},
	"lockpick": {"name": "Ganzúa", "cat": Category.SURVIVAL, "weight": 0.1, "stack": 3,
		"desc": "Abre contenedores cerrados.", "tool_tag": "lock"},
	# --- Información ---
	"map_fragment": {"name": "Fragmento de mapa", "cat": Category.INFO, "weight": 0.05, "stack": 10,
		"desc": "Revela puntos de interés cercanos.", "effects": {}},
	"radio": {"name": "Radio averiada", "cat": Category.INFO, "weight": 0.8, "stack": 1,
		"desc": "Se puede reparar para escuchar señales.", "effects": {}},
	"note": {"name": "Nota manuscrita", "cat": Category.INFO, "weight": 0.02, "stack": 10,
		"desc": "Pistas sobre otros supervivientes.", "effects": {}},
}


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func has_item(id: String) -> bool:
	return ITEMS.has(id)


static func ids() -> Array:
	return ITEMS.keys()


static func by_category(cat: int) -> Array:
	var out: Array = []
	for id in ITEMS.keys():
		if int(ITEMS[id].cat) == cat:
			out.append(id)
	return out


static func category_name(cat: int) -> String:
	return String(CATEGORY_NAMES.get(cat, "Varios"))


static func display_name(id: String) -> String:
	return String(ITEMS.get(id, {}).get("name", id))


static func weight_of(id: String) -> float:
	return float(ITEMS.get(id, {}).get("weight", 0.0))


static func stack_of(id: String) -> int:
	return int(ITEMS.get(id, {}).get("stack", 1))


## Objetos consumibles (tienen efectos y no son componentes).
static func consumables() -> Array:
	var out: Array = []
	for id in ITEMS.keys():
		var it: Dictionary = ITEMS[id]
		if it.has("effects") and not it.effects.is_empty() and not it.has("slot"):
			out.append(id)
	return out


## Componentes de modificación compatibles con una ranura.
static func components_for_slot(slot: String) -> Array:
	var out: Array = []
	for id in ITEMS.keys():
		if String(ITEMS[id].get("slot", "")) == slot:
			out.append(id)
	return out


## Elige por peso un objeto de un conjunto de ids (sesgado por categoría opcional).
static func roll(rng: RandomNumberGenerator, pool: Array, weights: Dictionary = {}) -> String:
	if pool.is_empty():
		return ""
	var total := 0.0
	for id in pool:
		total += float(weights.get(id, 1.0))
	var pick := rng.randf() * total
	for id in pool:
		pick -= float(weights.get(id, 1.0))
		if pick <= 0.0:
			return String(id)
	return String(pool[0])
