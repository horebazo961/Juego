class_name CharacterModelDB
extends RefCounted
## Registro de modelos humanoides y equipo por facción y clase (Etapa 14).
## Solo guarda rutas VERIFICADAS: si un modelo no existe, la ruta queda vacía y
## el personaje usa el fallback procedural. Nunca apunta a un archivo inexistente.

## Gobkit Free Character Pack Vol. 4 (CC0 1.0). Documentado en
## assets/models/characters/README.md. Escala 13 = el GLB está en cm y el juego en m.
const AXIS_RIFLEMAN := {
	"path": "res://assets/models/characters/Rifleman.glb",
	"scale": 13.0,
	"yaw_offset": PI,
}

## Clave "facción_clase". Las clases sin modelo propio heredan el de la facción
## (la malla es la misma; cambian uniforme/equipo en el futuro, no hoy).
const MODELS: Dictionary = {
	"axis_rifleman": AXIS_RIFLEMAN,
	"axis_assault": AXIS_RIFLEMAN,
	"axis_machine_gunner": AXIS_RIFLEMAN,
	"axis_marksman": AXIS_RIFLEMAN,
	"axis_grenadier": AXIS_RIFLEMAN,
	# ALLIED sin modelo verificado: fallback procedural (documentado y probado).
	"allied_rifleman": {"path": "", "scale": 1.0, "yaw_offset": 0.0},
	"allied_assault": {"path": "", "scale": 1.0, "yaw_offset": 0.0},
	"allied_machine_gunner": {"path": "", "scale": 1.0, "yaw_offset": 0.0},
	"allied_marksman": {"path": "", "scale": 1.0, "yaw_offset": 0.0},
	"allied_grenadier": {"path": "", "scale": 1.0, "yaw_offset": 0.0},
}

## Equipamiento visual del arma por clase (el modelo 3D del arma del enemigo).
## Longitudes en metros: el adaptador las convierte a unidades del modelo.
const WEAPON_PROFILES: Dictionary = {
	"rifleman": {"length": 0.95, "barrel": 0.55, "scope": false, "mag": true, "bipod": false, "stock": true},
	"assault": {"length": 0.72, "barrel": 0.32, "scope": false, "mag": true, "bipod": false, "stock": false},
	"machine_gunner": {"length": 1.05, "barrel": 0.62, "scope": false, "mag": true, "bipod": true, "stock": true},
	"marksman": {"length": 1.10, "barrel": 0.66, "scope": true, "mag": false, "bipod": false, "stock": true},
	"grenadier": {"length": 0.88, "barrel": 0.50, "scope": false, "mag": true, "bipod": false, "stock": true},
}


static func faction_key(faction: int) -> String:
	return "axis" if faction == HumanoidRig.Faction.AXIS else "allied"


## Entrada de modelo de una facción y clase. Siempre devuelve un diccionario válido.
static func get_entry(faction: int, class_id: String = "rifleman") -> Dictionary:
	var key := "%s_%s" % [faction_key(faction), class_id]
	if MODELS.has(key):
		return (MODELS[key] as Dictionary).duplicate()
	var base := "%s_rifleman" % faction_key(faction)
	if MODELS.has(base):
		return (MODELS[base] as Dictionary).duplicate()
	return {"path": "", "scale": 1.0, "yaw_offset": 0.0}


static func has_model(faction: int, class_id: String = "rifleman") -> bool:
	var path := String(get_entry(faction, class_id).path)
	return path != "" and ResourceLoader.exists(path)


static func get_weapon_profile(class_id: String) -> Dictionary:
	return (WEAPON_PROFILES.get(class_id, WEAPON_PROFILES["rifleman"]) as Dictionary).duplicate()


## Rutas configuradas (para comprobar que ninguna esté rota).
static func configured_paths() -> Array:
	var out: Array = []
	for key in MODELS.keys():
		var path := String(MODELS[key].path)
		if path != "" and not out.has(path):
			out.append(path)
	return out
