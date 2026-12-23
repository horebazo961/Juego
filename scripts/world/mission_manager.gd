class_name MissionManager
extends Node
## Progresión de la campaña (Etapa 10): cada misión se juega en un sector.
## No conoce el HUD ni el jugador: emite señales y world.gd las presenta.

signal mission_started(index: int, sector_id: String, total: int)
signal remaining_changed(remaining: int)
signal mission_complete(index: int)
signal campaign_complete

## sector, enemigos y clases enemigas (Etapa 12; vacío = rifleman por defecto).
const MISSIONS: Array = [
	{"sector": "pueblo", "enemies": 4, "classes": ["rifleman", "rifleman", "assault", "rifleman"]},
	{"sector": "residencial", "enemies": 5, "classes": ["rifleman", "assault", "rifleman", "machine_gunner", "rifleman"]},
	{"sector": "carretera", "enemies": 5, "classes": ["rifleman", "marksman", "assault", "rifleman", "grenadier"]},
	{"sector": "bosque", "enemies": 6, "classes": ["marksman", "rifleman", "assault", "rifleman", "machine_gunner", "rifleman"]},
	{"sector": "trincheras", "enemies": 6, "classes": ["machine_gunner", "rifleman", "grenadier", "assault", "rifleman", "marksman"]},
	{"sector": "suministros", "enemies": 4, "classes": ["rifleman", "assault", "grenadier", "machine_gunner"]},
	{"sector": "base_enemiga", "enemies": 8, "classes": ["machine_gunner", "rifleman", "marksman", "assault", "grenadier", "rifleman", "machine_gunner", "rifleman"]},
	{"sector": "industrial", "enemies": 7, "classes": ["assault", "rifleman", "grenadier", "marksman", "machine_gunner", "rifleman", "assault"]},
	{"sector": "observacion", "enemies": 5, "classes": ["marksman", "marksman", "rifleman", "assault", "machine_gunner"]},
	{"sector": "campo_abierto", "enemies": 10, "classes": ["rifleman", "machine_gunner", "marksman", "assault", "grenadier", "rifleman", "machine_gunner", "rifleman", "assault", "marksman"]},
]

var index := -1
var remaining := 0
var complete := false
var campaign_done := false
var spawn_manager: SpawnManager


func setup(spawner: SpawnManager) -> void:
	spawn_manager = spawner
	spawn_manager.enemy_eliminated.connect(_on_enemy_eliminated)


func count() -> int:
	return MISSIONS.size()


func start_mission(i: int) -> void:
	index = clampi(i, 0, MISSIONS.size() - 1)
	complete = false
	var data: Dictionary = MISSIONS[index]
	remaining = int(data.enemies)
	if spawn_manager != null:
		spawn_manager.clear_all()
		spawn_manager.spawn_wave(String(data.sector), remaining, data.get("classes", []))
	mission_started.emit(index, String(data.sector), remaining)


func current_sector() -> String:
	if index < 0 or index >= MISSIONS.size():
		return ""
	return String(MISSIONS[index].sector)


func _on_enemy_eliminated(_e: Node) -> void:
	if complete:
		return
	remaining = maxi(0, remaining - 1)
	remaining_changed.emit(remaining)
	if remaining > 0:
		return
	complete = true
	if index >= MISSIONS.size() - 1:
		campaign_done = true
		campaign_complete.emit()
	else:
		mission_complete.emit(index)
