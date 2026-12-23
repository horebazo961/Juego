class_name WeaponModSystem
extends RefCounted
## Modificación de armas con componentes compatibles (Etapa 16).
##
## Cada arma es un artefacto con etiquetas (rifle, pistol, shotgun...) y una
## ranura por tipo de componente. Un componente solo encaja si su ranura existe
## y su lista `compat` incluye alguna etiqueta del arma: nada de combinaciones
## arbitrarias. Cada modificación cambia atributos verificables (precisión,
## retroceso, estabilidad, durabilidad, recarga, peso, capacidad, fiabilidad).

const SLOTS: Array = ["grip", "stock", "magazine", "scope", "mechanical", "repair", "protection"]

## weapon_id -> {slot: component_id}
var applied: Dictionary = {}


func can_apply(weapon_id: String, component_id: String) -> Dictionary:
	var weapon := SurvivalItemDB.get_item(weapon_id)
	var comp := SurvivalItemDB.get_item(component_id)
	if weapon.is_empty():
		return {"ok": false, "reason": "arma desconocida"}
	if comp.is_empty():
		return {"ok": false, "reason": "componente desconocido"}
	var slot := String(comp.get("slot", ""))
	if slot == "" or not SLOTS.has(slot):
		return {"ok": false, "reason": "el componente no tiene ranura válida"}
	var tags: Array = weapon.get("tags", [])
	var compat: Array = comp.get("compat", [])
	var compatible := false
	for tag in tags:
		if compat.has(tag):
			compatible = true
			break
	if not compatible:
		return {"ok": false, "reason": "incompatible con %s" % weapon_id}
	return {"ok": true, "reason": "", "slot": slot}


## Aplica (o sustituye) un componente. Devuelve {ok, reason, slot, replaced, stats}.
func apply(weapon_id: String, component_id: String, inv: InventoryComponent = null) -> Dictionary:
	var check := can_apply(weapon_id, component_id)
	if not bool(check.ok):
		return {"ok": false, "reason": String(check.reason), "slot": "", "replaced": "", "stats": {}}
	if inv != null:
		if not inv.has(component_id):
			return {"ok": false, "reason": "no tienes el componente", "slot": "", "replaced": "", "stats": {}}
		inv.remove(component_id, 1)
	var slot := String(check.slot)
	if not applied.has(weapon_id):
		applied[weapon_id] = {}
	var replaced := String(applied[weapon_id].get(slot, ""))
	applied[weapon_id][slot] = component_id
	return {"ok": true, "reason": "", "slot": slot, "replaced": replaced,
		"stats": stats_for(weapon_id)}


## Retira un componente de una ranura y lo devuelve al inventario.
func remove_mod(weapon_id: String, slot: String, inv: InventoryComponent = null) -> String:
	if not applied.has(weapon_id):
		return ""
	var comp := String(applied[weapon_id].get(slot, ""))
	if comp == "":
		return ""
	applied[weapon_id].erase(slot)
	if inv != null:
		inv.add(comp, 1, "desmontado")
	return comp


func mods_of(weapon_id: String) -> Dictionary:
	return (applied.get(weapon_id, {}) as Dictionary).duplicate()


## Estadísticas base del arma con los deltas de todos sus componentes.
func stats_for(weapon_id: String) -> Dictionary:
	var base: Dictionary = SurvivalItemDB.get_item(weapon_id).get("stats", {}).duplicate()
	for slot in mods_of(weapon_id).keys():
		var comp := SurvivalItemDB.get_item(String(applied[weapon_id][slot]))
		var deltas: Dictionary = comp.get("stats", {})
		for key in deltas.keys():
			if String(key) == "durability":
				base[key] = clampf(float(base.get(key, 100.0)) + float(deltas[key]), 0.0, 120.0)
			elif base.has(String(key)):
				base[key] = float(base[key]) + float(deltas[key])
			else:
				base[key] = float(deltas[key])
	# Valores normalizados donde tiene sentido.
	base["accuracy"] = clampf(float(base.get("accuracy", 0.5)), 0.0, 1.0)
	base["reliability"] = clampf(float(base.get("reliability", 0.8)), 0.1, 1.0)
	base["recoil"] = maxf(0.0, float(base.get("recoil", 0.5)))
	base["stability"] = clampf(float(base.get("stability", 0.5)), 0.0, 1.0)
	base["capacity"] = maxi(0, int(base.get("capacity", 0)))
	return base


func describe(weapon_id: String) -> String:
	var parts: Array = []
	var mods := mods_of(weapon_id)
	for slot in SLOTS:
		if mods.has(slot):
			parts.append("%s: %s" % [slot, SurvivalItemDB.display_name(String(mods[slot]))])
	return ", ".join(parts) if not parts.is_empty() else "sin modificaciones"


func to_state() -> Dictionary:
	return applied.duplicate(true)


func from_state(state: Dictionary) -> void:
	applied = state.duplicate(true)
