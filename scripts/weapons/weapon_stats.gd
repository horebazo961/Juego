class_name WeaponStats
extends RefCounted
## Capa de estadísticas de armas (Etapa 11).
## Las mejoras NO modifican las constantes globales de WeaponSystem: se acumulan
## aquí con niveles acotados y WeaponSystem consulta los multiplicadores.
## Cada mejora tiene un máximo, así nunca hay mejoras infinitas.

const UPGRADES: Dictionary = {
	"recoil": {"name": "Amortiguador", "max": 3, "recoil_mult": 0.86},
	"mag": {"name": "Cargador ampliado", "max": 2, "mag_bonus": 2},
	"accuracy": {"name": "Cañón preciso", "max": 3, "spread_mult": 0.86},
	"reload": {"name": "Recarga rápida", "max": 2, "reload_mult": 0.84},
}

## Nivel alcanzado por mejora: id -> int.
var levels: Dictionary = {}


func level(upgrade_id: String) -> int:
	return int(levels.get(upgrade_id, 0))


func max_level(upgrade_id: String) -> int:
	return int(UPGRADES.get(upgrade_id, {}).get("max", 0))


func is_maxed(upgrade_id: String) -> bool:
	return level(upgrade_id) >= max_level(upgrade_id)


## Sube un nivel si no está al máximo. Devuelve true si se aplicó.
func add(upgrade_id: String) -> bool:
	if not UPGRADES.has(upgrade_id):
		return false
	if is_maxed(upgrade_id):
		return false
	levels[upgrade_id] = level(upgrade_id) + 1
	return true


func _mult(upgrade_id: String, key: String) -> float:
	var data: Dictionary = UPGRADES.get(upgrade_id, {})
	return pow(float(data.get(key, 1.0)), float(level(upgrade_id)))


func recoil_multiplier() -> float:
	return _mult("recoil", "recoil_mult")


func spread_multiplier() -> float:
	return _mult("accuracy", "spread_mult")


func reload_multiplier() -> float:
	return _mult("reload", "reload_mult")


## Bonus de cargador; la granada (sin cargador) nunca se ve afectada.
func mag_bonus(weapon_id: String) -> int:
	if weapon_id == "grenade":
		return 0
	return int(UPGRADES["mag"].mag_bonus) * level("mag")


func total_levels() -> int:
	var n := 0
	for id in levels.keys():
		n += int(levels[id])
	return n


func describe() -> String:
	var parts: Array = []
	for id in UPGRADES.keys():
		var lv := level(id)
		if lv > 0:
			parts.append("%s %d/%d" % [String(UPGRADES[id].name), lv, int(UPGRADES[id].max)])
	return ", ".join(parts)
