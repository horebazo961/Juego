class_name InventoryComponent
extends RefCounted
## Inventario con peso limitado del modo de supervivencia (Etapa 16).
##
## Cada ranura guarda: cantidad, durabilidad, modificaciones aplicadas y el
## ORIGEN de cada unidad ({"mapa": n, "superviviente:<id>": m}). El origen permite
## auditar la puntuación: los recursos del mapa y los arrebatados a otros
## supervivientes no se mezclan nunca en la contabilidad.
##
## Lo usan el jugador y los NPC (mismo sistema común). No conoce nodos ni escena.

var max_weight := 24.0
## item_id -> {"qty": int, "durability": float, "mods": Array, "origins": Dictionary}
var slots: Dictionary = {}
## Arma equipada (id de objeto) y munición cargada por arma.
var equipped_weapon := ""
var loaded_ammo: Dictionary = {}
var capacity_bonus := 0.0
## Dueño lógico del inventario (id del superviviente), para el origen auditado.
var owner_id := ""


func _init(capacity: float = 24.0) -> void:
	max_weight = capacity


func effective_capacity() -> float:
	return max_weight + capacity_bonus


func used_weight() -> float:
	var total := 0.0
	for id in slots.keys():
		total += SurvivalItemDB.weight_of(String(id)) * int(slots[id].qty)
	return total


func free_weight() -> float:
	return maxf(0.0, effective_capacity() - used_weight())


func is_full() -> bool:
	return free_weight() <= 0.001


func has(id: String) -> bool:
	return slots.has(id) and int(slots[id].qty) > 0


func count(id: String) -> int:
	return int(slots[id].qty) if slots.has(id) else 0


func ids() -> Array:
	return slots.keys()


## Cuántas unidades de `id` caben sin superar el límite de peso.
func can_add(id: String, qty: int = 1) -> int:
	if qty <= 0 or not SurvivalItemDB.has_item(id):
		return 0
	var w := SurvivalItemDB.weight_of(id)
	if w <= 0.0:
		return qty
	var room := int(floor(free_weight() / w))
	return clampi(room, 0, qty)


## Añade unidades y registra su origen. Devuelve cuántas entraron realmente.
func add(id: String, qty: int = 1, origin: String = "mapa", durability: float = -1.0) -> int:
	var added := can_add(id, qty)
	if added <= 0:
		return 0
	if not slots.has(id):
		var base_dur := durability
		if base_dur < 0.0:
			var stats: Dictionary = SurvivalItemDB.get_item(id).get("stats", {})
			base_dur = float(stats.get("durability", 100.0))
		slots[id] = {"qty": 0, "durability": base_dur, "mods": [], "origins": {}}
	var slot: Dictionary = slots[id]
	slot.qty = int(slot.qty) + added
	slot.origins[origin] = int(slot.origins.get(origin, 0)) + added
	if durability >= 0.0:
		slot.durability = durability
	return added


## Quita unidades (devuelve cuántas salieron) y ajusta los orígenes.
func remove(id: String, qty: int = 1) -> int:
	if not has(id):
		return 0
	var slot: Dictionary = slots[id]
	var removed: int = mini(qty, int(slot.qty))
	slot.qty = int(slot.qty) - removed
	var origins: Dictionary = slot.origins
	var left := removed
	for origin in origins.keys():
		if left <= 0:
			break
		var take: int = mini(left, int(origins[origin]))
		origins[origin] = int(origins[origin]) - take
		left -= take
		if int(origins[origin]) <= 0:
			origins.erase(origin)
	if int(slot.qty) <= 0:
		slots.erase(id)
		if equipped_weapon == id:
			equipped_weapon = ""
	return removed


## Transfiere a otro inventario. El receptor registra el origen como
## "superviviente:<from_id>" (nunca como recurso del mapa).
func transfer_to(other: InventoryComponent, id: String, qty: int, from_id: String = "") -> int:
	if other == null or not has(id):
		return 0
	var moved := mini(qty, count(id))
	# Respeta la capacidad del receptor.
	moved = mini(moved, other.can_add(id, moved))
	if moved <= 0:
		return 0
	var durability := float(slots[id].durability)
	var mods: Array = (slots[id].mods as Array).duplicate()
	remove(id, moved)
	var source := from_id if from_id != "" else owner_id
	var origin := "superviviente:%s" % source if source != "" else "transferencia"
	var added := other.add(id, moved, origin, durability)
	if added > 0 and not mods.is_empty():
		other.slots[id].mods = mods
	return added


## Robo: igual que transferir, pero el origen queda asociado a la víctima.
func steal_from(other: InventoryComponent, id: String, qty: int, _thief_id: String) -> int:
	return transfer_to(other, id, qty, owner_id)


## Consume una unidad si existe y devuelve sus efectos (para SurvivalNeeds).
func consume(id: String) -> Dictionary:
	if not has(id):
		return {}
	var item := SurvivalItemDB.get_item(id)
	var effects: Dictionary = (item.get("effects", {}) as Dictionary).duplicate()
	remove(id, 1)
	return effects


func equip(id: String) -> bool:
	if not has(id):
		return false
	var item := SurvivalItemDB.get_item(id)
	if int(item.get("cat", -1)) != SurvivalItemDB.Category.WEAPON:
		return false
	equipped_weapon = id
	return true


func unequip() -> void:
	equipped_weapon = ""


func equipped_weapon_stats() -> Dictionary:
	if equipped_weapon == "" or not has(equipped_weapon):
		return {}
	return SurvivalItemDB.get_item(equipped_weapon).get("stats", {})


## Munición disponible para un arma (sumando objetos de munición compatibles).
func ammo_for(weapon_id: String) -> int:
	var total := 0
	for id in slots.keys():
		var it := SurvivalItemDB.get_item(String(id))
		if String(it.get("ammo_for", "")) == weapon_id:
			total += int(it.get("amount", 1)) * count(String(id))
	return total + int(loaded_ammo.get(weapon_id, 0))


## Carga el arma equipada consumiendo objetos de munición.
func load_weapon() -> int:
	if equipped_weapon == "":
		return 0
	var capacity := int(equipped_weapon_stats().get("capacity", 0))
	if capacity <= 0:
		return 0
	var current := int(loaded_ammo.get(equipped_weapon, 0))
	var need := capacity - current
	if need <= 0:
		return 0
	var loaded := 0
	for id in slots.keys():
		if loaded >= need:
			break
		var it := SurvivalItemDB.get_item(String(id))
		if String(it.get("ammo_for", "")) != equipped_weapon:
			continue
		var per: int = int(it.get("amount", 1))
		while loaded < need and has(String(id)):
			remove(String(id), 1)
			var take: int = mini(per, need - loaded)
			loaded += take
	loaded_ammo[equipped_weapon] = current + loaded
	return loaded


## Gasta una bala cargada. Devuelve false si no queda.
func use_round() -> bool:
	if equipped_weapon == "":
		return false
	var current := int(loaded_ammo.get(equipped_weapon, 0))
	if current <= 0:
		return false
	loaded_ammo[equipped_weapon] = current - 1
	return true


func apply_capacity_bonus(kg: float) -> void:
	capacity_bonus += kg


func summary() -> String:
	var parts: Array = []
	for id in slots.keys():
		parts.append("%s x%d" % [SurvivalItemDB.display_name(String(id)), count(String(id))])
	return "%.1f/%.1f kg · %s" % [used_weight(), effective_capacity(), ", ".join(parts) if not parts.is_empty() else "vacío"]


## Estado serializable (para guardado y futura sincronización multijugador).
func to_state() -> Dictionary:
	return {
		"slots": slots.duplicate(true),
		"equipped": equipped_weapon,
		"loaded": loaded_ammo.duplicate(),
		"capacity_bonus": capacity_bonus,
	}


func from_state(state: Dictionary) -> void:
	slots = (state.get("slots", {}) as Dictionary).duplicate(true)
	equipped_weapon = String(state.get("equipped", ""))
	loaded_ammo = (state.get("loaded", {}) as Dictionary).duplicate()
	capacity_bonus = float(state.get("capacity_bonus", 0.0))
