class_name Inventory
extends RefCounted
## Inventario del jugador (Etapa 11): mejoras de arma y botiquines guardados.
## Las granadas viven en WeaponSystem (es quien las lanza), con su propio tope.
## Los límites se respetan siempre: nada de inventario infinito.

const MAX_MEDKITS := 3

var medkits := 0
var upgrades := WeaponStats.new()


func add_medkit(n: int = 1) -> int:
	var before := medkits
	medkits = mini(MAX_MEDKITS, medkits + n)
	return medkits - before


func use_medkit() -> bool:
	if medkits <= 0:
		return false
	medkits -= 1
	return true


## Registra una mejora en el inventario (la capa de estadísticas del arma se
## actualiza en WeaponSystem cuando el jugador aplica la mejora).
func add_upgrade(upgrade_id: String) -> bool:
	return upgrades.add(upgrade_id)


func has_upgrade(upgrade_id: String) -> bool:
	return upgrades.level(upgrade_id) > 0


func summary() -> String:
	return "Botiquines %d/%d | Mejoras: %s" % [medkits, MAX_MEDKITS, upgrades.describe()]
