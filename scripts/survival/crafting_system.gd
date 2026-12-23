class_name CraftingSystem
extends RefCounted
## Fabricación modular (Etapa 16).
##
## Las recetas son DATOS: entradas, salida, cantidad, herramienta necesaria y
## tiempo. Para ampliar el catálogo solo se añade una entrada a RECIPES. Las
## herramientas no se consumen y el inventario se valida antes de fabricar.

const RECIPES: Dictionary = {
	"bandage": {"name": "Vendaje", "inputs": {"cloth_scrap": 2}, "output": "bandage", "qty": 1, "tool": "craft", "time": 1.5},
	"purified_water": {"name": "Agua purificada", "inputs": {"dirty_water": 1, "chem": 1}, "output": "water_bottle", "qty": 1, "tool": "water", "time": 2.0},
	"torch": {"name": "Antorcha", "inputs": {"wood_scrap": 1, "cloth_scrap": 1}, "output": "flare", "qty": 1, "tool": "craft", "time": 1.0},
	"repair_kit": {"name": "Kit de reparación", "inputs": {"scrap_metal": 2, "cloth_scrap": 1}, "output": "repair_kit", "qty": 1, "tool": "craft", "time": 3.0},
	"magazine_ext": {"name": "Cargador extendido", "inputs": {"scrap_metal": 2, "spring": 1}, "output": "magazine_ext", "qty": 1, "tool": "craft", "time": 3.0},
	"antibiotics": {"name": "Antibióticos", "inputs": {"chem": 2, "cloth_scrap": 1}, "output": "antibiotics", "qty": 1, "tool": "craft", "time": 2.5},
	"armor_patch": {"name": "Parche balístico", "inputs": {"scrap_metal": 1, "cloth_scrap": 2}, "output": "armor_plate", "qty": 1, "tool": "craft", "time": 2.5},
	"scope_clean": {"name": "Visor reparado", "inputs": {"electronics": 2, "scrap_metal": 1}, "output": "scope_old", "qty": 1, "tool": "craft", "time": 3.0},
}


static func recipe_ids() -> Array:
	return RECIPES.keys()


static func get_recipe(recipe_id: String) -> Dictionary:
	return RECIPES.get(recipe_id, {})


## ¿Hay entradas y herramienta? Devuelve {ok, reason, missing}.
static func can_craft(recipe_id: String, inv: InventoryComponent) -> Dictionary:
	var recipe := get_recipe(recipe_id)
	if recipe.is_empty() or inv == null:
		return {"ok": false, "reason": "receta desconocida", "missing": {}}
	var missing: Dictionary = {}
	for item_id in (recipe.inputs as Dictionary).keys():
		var need := int(recipe.inputs[item_id])
		var have := inv.count(String(item_id))
		if have < need:
			missing[item_id] = need - have
	if not missing.is_empty():
		return {"ok": false, "reason": "faltan materiales", "missing": missing}
	var tool := String(recipe.get("tool", ""))
	if tool != "" and not _has_tool(inv, tool):
		return {"ok": false, "reason": "falta herramienta: %s" % tool, "missing": {}}
	return {"ok": true, "reason": "", "missing": {}}


static func _has_tool(inv: InventoryComponent, tag: String) -> bool:
	for id in inv.slots.keys():
		if String(SurvivalItemDB.get_item(String(id)).get("tool_tag", "")) == tag:
			return true
	return false


## Fabrica si es posible. Devuelve {ok, output, qty, reason}.
func craft(recipe_id: String, inv: InventoryComponent) -> Dictionary:
	var check := can_craft(recipe_id, inv)
	if not bool(check.ok):
		return {"ok": false, "output": "", "qty": 0, "reason": String(check.reason)}
	var recipe := get_recipe(recipe_id)
	for item_id in (recipe.inputs as Dictionary).keys():
		inv.remove(String(item_id), int(recipe.inputs[item_id]))
	var output := String(recipe.output)
	var qty := int(recipe.get("qty", 1))
	var added := inv.add(output, qty, "fabricado")
	return {"ok": added > 0, "output": output, "qty": added,
		"reason": "" if added > 0 else "inventario lleno"}
