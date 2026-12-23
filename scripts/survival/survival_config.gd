class_name SurvivalConfig
extends RefCounted
## Constantes y reglas del modo de supervivencia postapocalíptica (Etapa 16).
## Única fuente de verdad de duraciones, radios de simulación, pesos de puntuación
## y metadatos por sector. Los sistemas leen de aquí; nada de valores mágicos sueltos.

const MODE_NAME := "SUPERVIVENCIA POSTAPOCALÍPTICA"
const DURATIONS_MIN: Array = [30, 45, 60]
const DEFAULT_DURATION_MIN := 45
const SURVIVOR_COUNT := 10
const NPC_COUNT := 9

## Simulación jerárquica por distancia al jugador (metros).
const NEAR_RADIUS := 45.0
const MID_RADIUS := 100.0
const FAR_RADIUS := 180.0
const DECISION_INTERVAL_NEAR := 0.5
const DECISION_INTERVAL_MID := 1.5
const DECISION_INTERVAL_FAR := 5.0
## Actualización de necesidades fuera de la zona activa (Hz).
const FAR_TICK_INTERVAL := 1.0

## Duración de un día completo del ciclo día/noche (segundos reales).
const DAY_LENGTH := 600.0
## Fase final cuando quedan dos o menos y se agota el tiempo.
const FINAL_PHASE_SECONDS := 60.0

## Puntuación centralizada y configurable.
const SCORE_WEIGHTS: Dictionary = {
	"survive_minute": 10.0,
	"loot_map": 2.0,
	"loot_survivor": 6.0,
	"rob": 12.0,
	"combat_win": 18.0,
	"kill": 35.0,
	"explore": 5.0,
	"craft": 4.0,
	"trade": 2.0,
}

## Tipos de zona por sector del mundo reutilizado (Etapa 10).
## label: nombre postapocalíptico; contamination 0..1; mutant_density: mutantes por zona.
const ZONES: Dictionary = {
	"pueblo": {"label": "ASENTAMIENTO SAQUEADO", "type": "urban", "contamination": 0.15, "mutant_density": 1},
	"residencial": {"label": "HOSPITAL DE CAMPAÑA", "type": "medical", "contamination": 0.10, "mutant_density": 1},
	"carretera": {"label": "CARRETERA DE SUMINISTRO", "type": "road", "contamination": 0.20, "mutant_density": 1},
	"bosque": {"label": "BOSQUE CORROMPIDO", "type": "forest", "contamination": 0.35, "mutant_density": 2},
	"trincheras": {"label": "ZONA MILITAR CONTAMINADA", "type": "military", "contamination": 0.55, "mutant_density": 2},
	"suministros": {"label": "ALMACÉN DE SUMINISTROS", "type": "warehouse", "contamination": 0.25, "mutant_density": 1},
	"base_enemiga": {"label": "BASE MILITAR SAQUEADA", "type": "military", "contamination": 0.40, "mutant_density": 2},
	"industrial": {"label": "COMPLEJO INDUSTRIAL", "type": "warehouse", "contamination": 0.45, "mutant_density": 2},
	"observacion": {"label": "PUESTO DE VIGILANCIA", "type": "high_risk", "contamination": 0.30, "mutant_density": 1},
	"campo_abierto": {"label": "CRÁTER RADIACTIVO", "type": "contaminated", "contamination": 0.85, "mutant_density": 3},
}

## Nombres de los supervivientes (se combinan nombre + apellido con la semilla).
const FIRST_NAMES: Array = ["Mara", "Iker", "Nadia", "Bruno", "Sofía", "Damián", "Lena", "Óscar", "Vera", "Teo", "Alba", "Ramiro", "Iris", "Hugo", "Clara", "Mateo", "Noa", "Samuel", "Elena", "Fabián"]
const LAST_NAMES: Array = ["Vega", "Ríos", "Soler", "Núñez", "Castro", "Ferrer", "Moral", "Luna", "Soto", "Paz", "Duran", "Iglesias", "Marín", "Prats", "Coleiro", "Serrano"]

## Nombres de los arquetipos mutantes y sus parámetros base.
const MUTANT_ARCHETYPES: Dictionary = {
	"stalker": {
		"name": "Acechador", "health": 70, "speed": 2.6, "damage": 9, "attack_range": 2.2,
		"detect_range": 22.0, "fov_deg": 110.0, "aggression": 0.55, "scale": 1.08,
		"color": Color(0.35, 0.55, 0.30), "group": 0.4,
	},
	"runner": {
		"name": "Corredor", "health": 45, "speed": 5.2, "damage": 6, "attack_range": 1.9,
		"detect_range": 26.0, "fov_deg": 140.0, "aggression": 0.9, "scale": 0.95,
		"color": Color(0.62, 0.42, 0.25), "group": 0.6,
	},
	"brute": {
		"name": "Bruto", "health": 180, "speed": 2.0, "damage": 20, "attack_range": 2.8,
		"detect_range": 18.0, "fov_deg": 90.0, "aggression": 0.75, "scale": 1.35,
		"color": Color(0.42, 0.35, 0.48), "group": 0.8,
	},
}


static func zone_of(sector_id: String) -> Dictionary:
	return ZONES.get(sector_id, {"label": sector_id.to_upper(), "type": "urban", "contamination": 0.2, "mutant_density": 1})


static func is_valid_duration(minutes: int) -> bool:
	return DURATIONS_MIN.has(minutes)


## Hora del día (0..24) → factor de luz aproximado (0 de noche, 1 de día).
static func daylight_at(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h < 5.0 or h > 21.0:
		return 0.05
	var t := clampf((h - 5.0) / 16.0, 0.0, 1.0)
	return clampf(sin(t * PI) * 1.15, 0.05, 1.0)
