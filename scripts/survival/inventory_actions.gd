class_name InventoryActions
extends RefCounted
## Acciones contextuales del inventario (Etapa 19).
##
## Modelo PURO (sin nodos): decide qué se puede hacer con cada objeto y ejecuta
## la acción sobre el InventoryComponent. El HUD solo dibuja los botones que
## este modelo devuelve, así que la lógica es la misma para el jugador, los NPC
## y una futura réplica en red (el servidor validaría la misma función).
##
## Acciones: usar/consumir, equipar, desequipar, recargar, colocar un módulo,
## soltar y consultar estadísticas. No crea objetos de la nada: soltar devuelve
## el objeto al mundo mediante el callback del contexto.

## Catálogo de acciones: id, etiqueta y por qué está (in)habilitada.
static func actions_for(item_id: String, inv: InventoryComponent) -> Array:
	var out: Array = []
	if inv == null or not inv.has(item_id):
		return out
	var item := SurvivalItemDB.get_item(item_id)
	var cat := int(item.get("cat", -1))
	var effects: Dictionary = item.get("effects", {})
	var stats: Dictionary = item.get("stats", {})
	if not effects.is_empty():
		out.append({"id": "usar", "label": "Usar", "enabled": true, "reason": ""})
	if cat == SurvivalItemDB.Category.WEAPON:
		if String(inv.equipped_weapon) == item_id:
			out.append({"id": "desequipar", "label": "Desequipar", "enabled": true, "reason": ""})
			var ammo := inv.ammo_for(item_id)
			var loaded := int(inv.loaded_ammo.get(item_id, 0))
			var capacity := int(stats.get("capacity", 0))
			out.append({"id": "recargar", "label": "Recargar", "enabled": ammo > 0 and loaded < capacity,
				"reason": "" if ammo > 0 else "sin munición"})
		else:
			out.append({"id": "equipar", "label": "Equipar", "enabled": true, "reason": ""})
	if String(item.get("slot", "")) != "":
		var has_weapon := String(inv.equipped_weapon) != ""
		out.append({"id": "modificar", "label": "Instalar módulo", "enabled": has_weapon, "reason": "" if has_weapon else "sin arma equipada"})
	out.append({"id": "soltar", "label": "Soltar", "enabled": true, "reason": ""})
	out.append({"id": "info", "label": "Info", "enabled": true, "reason": ""})
	return out


## Ejecuta una acción. `ctx` puede llevar {needs, weapon_mods, crafting,
## on_drop: Callable, on_notice: Callable}. Devuelve
## {ok, message, effects, stats}.
static func perform(action: String, item_id: String, inv: InventoryComponent, ctx: Dictionary = {}) -> Dictionary:
	var result := {"ok": false, "message": "", "effects": {}, "stats": {}}
	if inv == null or not inv.has(item_id):
		result.message = "No tienes ese objeto."
		return result
	var item := SurvivalItemDB.get_item(item_id)
	match action:
		"usar":
			var effects := inv.consume(item_id)
			if effects.is_empty():
				result.message = "No se puede consumir."
				return result
			if ctx.get("needs") != null:
				(ctx.needs as SurvivalNeeds).apply_effects(effects)
			# Si la medicina reduce la infección, también trata la etapa de la
			# infección transmisible (mordidas), no solo la barra numérica.
			if ctx.get("infection") != null and String(ctx.get("agent_id", "")) != "" \
					and float(effects.get("infection", 0.0)) < 0.0:
				(ctx.infection as InfectionSystem).treat(
					String(ctx.agent_id), clampf(-float(effects.infection) / 40.0, 0.05, 1.0))
			result.ok = true
			result.effects = effects
			result.message = "Usado: %s" % SurvivalItemDB.display_name(item_id)
		"equipar":
			result.ok = inv.equip(item_id)
			result.message = "Equipado: %s" % SurvivalItemDB.display_name(item_id) if result.ok else "No es un arma."
		"desequipar":
			inv.unequip()
			result.ok = true
			result.message = "Arma guardada."
		"recargar":
			var loaded := inv.load_weapon()
			result.ok = loaded > 0
			result.message = "Cargadas %d balas." % loaded if loaded > 0 else "No hay munición compatible."
		"modificar":
			if ctx.get("weapon_mods") != null and String(inv.equipped_weapon) != "":
				var mod := (ctx.weapon_mods as WeaponModSystem).apply(inv.equipped_weapon, item_id, inv)
				result.ok = bool(mod.ok)
				result.message = "Módulo instalado." if result.ok else String(mod.reason)
			else:
				result.message = "Equipa un arma primero."
		"soltar":
			var dropped_count := inv.remove(item_id, 1)
			if dropped_count > 0:
				result.ok = true
				result.message = "Soltado: %s" % SurvivalItemDB.display_name(item_id)
				var on_drop: Callable = ctx.get("on_drop", Callable())
				if on_drop.is_valid():
					on_drop.call(item_id)
		"info":
			result.ok = true
			result.stats = (item.get("stats", {}) as Dictionary).duplicate()
			result.message = "%s · %s" % [SurvivalItemDB.display_name(item_id), String(item.get("desc", ""))]
	if ctx.get("on_notice", null) is Callable and result.message != "":
		(ctx.on_notice as Callable).call(result.message)
	return result
