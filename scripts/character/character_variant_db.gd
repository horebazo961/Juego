class_name CharacterVariantDB
extends RefCounted
## Catálogo de variantes de personaje producidas con Blender en la Etapa 18.
##
## Cada entrada apunta a un GLB VERIFICADO (mismo esqueleto de 13 huesos y los 7
## clips del modelo base) y guarda la escala medida para una altura objetivo de
## 1,75 m. Añadir un personaje es añadir una entrada: la lógica de supervivencia
## (IA, necesidades, inventario, reglas) no cambia.
##
## Los GLB están en assets/characters/ y sus fuentes .blend en
## assets/characters/source/ (ignoradas por Godot con .gdignore).

const TARGET_HEIGHT := 1.75

const PLAYER := {
	"id": "player", "path": "res://assets/characters/player/player.glb",
	"scale": 17.3, "family": "jugador",
}

## Supervivientes civiles y militares. `npc_variant(i)` los reparte sin repetir
## entre los nueve NPC de la partida.
const NPC_VARIANTS: Array = [
	{"id": "urban", "path": "res://assets/characters/survivors/urban.glb", "scale": 17.3, "family": "civil"},
	{"id": "explorer", "path": "res://assets/characters/survivors/explorer.glb", "scale": 17.4, "family": "civil"},
	{"id": "medic", "path": "res://assets/characters/survivors/medic.glb", "scale": 17.2, "family": "civil"},
	{"id": "mechanic", "path": "res://assets/characters/survivors/mechanic.glb", "scale": 16.2, "family": "civil"},
	{"id": "hunter", "path": "res://assets/characters/survivors/hunter.glb", "scale": 16.6, "family": "civil"},
	{"id": "trader", "path": "res://assets/characters/survivors/trader.glb", "scale": 16.5, "family": "civil"},
	{"id": "rural", "path": "res://assets/characters/survivors/rural.glb", "scale": 15.3, "family": "civil"},
	{"id": "soldier", "path": "res://assets/characters/military/soldier.glb", "scale": 17.5, "family": "militar"},
	{"id": "security", "path": "res://assets/characters/military/security.glb", "scale": 17.3, "family": "militar"},
	{"id": "scout", "path": "res://assets/characters/military/scout.glb", "scale": 17.7, "family": "militar"},
	{"id": "facility", "path": "res://assets/characters/military/facility.glb", "scale": 17.7, "family": "militar"},
]

## Arquetipo de mutante (SurvivalConfig.MUTANT_ARCHETYPES) → modelo.
const MUTANTS := {
	"stalker": {"id": "deteriorated", "path": "res://assets/characters/mutants/deteriorated.glb", "scale": 14.6},
	"runner": {"id": "agile", "path": "res://assets/characters/mutants/agile.glb", "scale": 13.7},
	"brute": {"id": "heavy", "path": "res://assets/characters/mutants/heavy.glb", "scale": 13.4},
}

## Modelo base verificado: se usa si una variante no existe.
const FALLBACK := {"id": "base", "path": "res://assets/models/characters/Rifleman.glb", "scale": 13.0}


static func npc_variant(index: int) -> Dictionary:
	if NPC_VARIANTS.is_empty():
		return FALLBACK.duplicate()
	return (NPC_VARIANTS[posmod(index, NPC_VARIANTS.size())] as Dictionary).duplicate()


static func by_id(id: String) -> Dictionary:
	if id == String(PLAYER.id):
		return PLAYER.duplicate()
	for v in NPC_VARIANTS:
		if String(v.id) == id:
			return (v as Dictionary).duplicate()
	for key in MUTANTS.keys():
		if String(MUTANTS[key].id) == id:
			return (MUTANTS[key] as Dictionary).duplicate()
	return FALLBACK.duplicate()


static func mutant_for(archetype: String) -> Dictionary:
	if MUTANTS.has(archetype):
		return (MUTANTS[archetype] as Dictionary).duplicate()
	return (MUTANTS["stalker"] as Dictionary).duplicate()


## Todas las rutas configuradas (para validar que ninguna esté rota).
static func all_paths() -> Array:
	var out: Array = [String(PLAYER.path)]
	for v in NPC_VARIANTS:
		out.append(String(v.path))
	for key in MUTANTS.keys():
		out.append(String(MUTANTS[key].path))
	return out


## Comprueba que cada ruta exista. Devuelve la lista de rutas rotas.
static func broken_paths() -> Array:
	var broken: Array = []
	for path in all_paths():
		if not ResourceLoader.exists(String(path)):
			broken.append(String(path))
	return broken


static func count() -> int:
	return 1 + NPC_VARIANTS.size() + MUTANTS.size()
