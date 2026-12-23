class_name ItemDB
extends RefCounted
## Catálogo de objetos recogibles (Etapa 11). Única fuente de verdad de sus
## datos: tipo, cantidad, efecto, color del modelo, tiempo de reaparición y peso.
## Pickup, LootManager y el jugador leen de aquí; nada de valores mágicos sueltos.

enum Kind { HEALTH, AMMO, GRENADE, SUPPLY, UPGRADE }

const ITEMS: Dictionary = {
	"medkit_small": {
		"name": "Botiquín pequeño", "kind": Kind.HEALTH, "amount": 25,
		"color": Color(0.82, 0.20, 0.18), "respawn": 45.0, "weight": 3.0,
	},
	"medkit_large": {
		"name": "Botiquín grande", "kind": Kind.HEALTH, "amount": 60,
		"color": Color(0.95, 0.32, 0.26), "respawn": 70.0, "weight": 1.0,
	},
	"ammo_rifle": {
		"name": "Munición de fusil", "kind": Kind.AMMO, "weapon": "kar98k", "amount": 15,
		"color": Color(0.85, 0.72, 0.40), "respawn": 30.0, "weight": 3.0,
	},
	"ammo_garand": {
		"name": "Munición de Garand", "kind": Kind.AMMO, "weapon": "garand", "amount": 16,
		"color": Color(0.80, 0.66, 0.34), "respawn": 30.0, "weight": 2.0,
	},
	"ammo_smg": {
		"name": "Munición de subfusil", "kind": Kind.AMMO, "weapon": "mp40", "amount": 32,
		"color": Color(0.72, 0.62, 0.38), "respawn": 30.0, "weight": 2.0,
	},
	"ammo_pistol": {
		"name": "Munición de pistola", "kind": Kind.AMMO, "weapon": "pistol", "amount": 14,
		"color": Color(0.78, 0.68, 0.44), "respawn": 30.0, "weight": 1.5,
	},
	"grenades": {
		"name": "Granadas", "kind": Kind.GRENADE, "amount": 2,
		"color": Color(0.42, 0.50, 0.28), "respawn": 55.0, "weight": 1.2,
	},
	"supply_crate": {
		"name": "Caja de suministros", "kind": Kind.SUPPLY, "amount": 1,
		"color": Color(0.55, 0.42, 0.26), "respawn": 90.0, "weight": 0.8,
	},
	"upgrade_recoil": {
		"name": "Mejora: amortiguador", "kind": Kind.UPGRADE, "upgrade": "recoil",
		"color": Color(0.35, 0.55, 0.72), "respawn": 0.0, "weight": 0.4,
	},
	"upgrade_mag": {
		"name": "Mejora: cargador ampliado", "kind": Kind.UPGRADE, "upgrade": "mag",
		"color": Color(0.40, 0.62, 0.60), "respawn": 0.0, "weight": 0.35,
	},
	"upgrade_accuracy": {
		"name": "Mejora: cañón preciso", "kind": Kind.UPGRADE, "upgrade": "accuracy",
		"color": Color(0.52, 0.52, 0.75), "respawn": 0.0, "weight": 0.35,
	},
	"upgrade_reload": {
		"name": "Mejora: recarga rápida", "kind": Kind.UPGRADE, "upgrade": "reload",
		"color": Color(0.58, 0.62, 0.42), "respawn": 0.0, "weight": 0.3,
	},
}

## Reparto ligeramente sesgado por tipo de sector: los puestos de suministro
## dan más munición y cajas; las trincheras y bases, granadas y mejoras.
const SECTOR_BIAS: Dictionary = {
	SectorConfig.Kind.SUPPLY: {"ammo_smg": 2.0, "supply_crate": 3.0, "grenades": 1.6},
	SectorConfig.Kind.ENEMY_BASE: {"grenades": 2.0, "upgrade_mag": 2.0, "upgrade_recoil": 1.8},
	SectorConfig.Kind.TRENCHES: {"medkit_small": 1.8, "grenades": 1.8},
	SectorConfig.Kind.FOREST: {"ammo_rifle": 1.7, "medkit_small": 1.4},
	SectorConfig.Kind.INDUSTRIAL: {"upgrade_accuracy": 2.0, "upgrade_reload": 2.0},
	SectorConfig.Kind.OBSERVATION: {"ammo_rifle": 1.8, "upgrade_accuracy": 1.6},
}


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func has_item(id: String) -> bool:
	return ITEMS.has(id)


static func ids() -> Array:
	return ITEMS.keys()


static func by_kind(kind: int) -> Array:
	var out: Array = []
	for id in ITEMS.keys():
		if int(ITEMS[id].kind) == kind:
			out.append(id)
	return out


## Elige un objeto por peso, con el sesgo opcional de un tipo de sector.
static func roll(rng: RandomNumberGenerator, sector_kind: int = -1) -> String:
	var bias: Dictionary = SECTOR_BIAS.get(sector_kind, {})
	var total := 0.0
	for id in ITEMS.keys():
		total += float(ITEMS[id].weight) * float(bias.get(id, 1.0))
	var pick := rng.randf() * total
	for id in ITEMS.keys():
		pick -= float(ITEMS[id].weight) * float(bias.get(id, 1.0))
		if pick <= 0.0:
			return String(id)
	return String(ITEMS.keys()[0])
