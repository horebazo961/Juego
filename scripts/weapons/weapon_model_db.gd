class_name WeaponModelDB
extends RefCounted
## Catálogo de representaciones visuales de armas (Etapa 19).
##
## Separa la LÓGICA del arma (SurvivalItemDB + WeaponModSystem + disparo) de su
## REPRESENTACIÓN (GLB, mano, accesorios visuales). Cambiar el modelo de un arma
## es cambiar una entrada de este diccionario: el sistema de disparo no se toca.
##
## `path` vacío = representación procedural (el arma existe en la lógica pero
## aún no tiene modelo propio). Solo se listan modelos VERIFICADOS.

const MODELS: Dictionary = {
	## Primera arma completa de validación (producida con Blender en la Etapa 19).
	"rifle_survival": {
		"path": "res://assets/weapons/survivor_rifle.glb",
		"scale": 1.0, "grip_offset": Vector3(0.0, 0.0, 0.0),
	},
}

const DEFAULT: Dictionary = {"path": "", "scale": 1.0, "grip_offset": Vector3.ZERO}


## Modelo de un objeto de arma. Acepta el id del objeto o una etiqueta ("rifle").
static func for_item(item_id: String) -> Dictionary:
	if MODELS.has(item_id):
		return (MODELS[item_id] as Dictionary).duplicate()
	var item := SurvivalItemDB.get_item(item_id)
	var tags: Array = item.get("tags", [])
	for key in MODELS.keys():
		if tags.has(String(key)):
			return (MODELS[key] as Dictionary).duplicate()
	return DEFAULT.duplicate()


static func has_model(item_id: String) -> bool:
	return String(for_item(item_id).path) != ""


## Valida que todos los modelos listados existan (evita rutas rotas).
static func broken_paths() -> Array:
	var broken: Array = []
	for key in MODELS.keys():
		var path := String(MODELS[key].path)
		if path != "" and not ResourceLoader.exists(path):
			broken.append(path)
	return broken
