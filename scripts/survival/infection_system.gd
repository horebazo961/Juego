class_name InfectionSystem
extends RefCounted
## Infección transmisible por mordidas, con cadena de contagio (Etapa 19).
##
## Componente INDEPENDIENTE del controlador del personaje: no conoce nodos,
## escenas ni IA. Guada por agente (jugador o NPC) un registro con la etapa,
## el origen y la CADENA de contagio, y un registro global de propagación que
## permite responder "¿quién infectó a quién?".
##
## Flujo: mutante → mordida → posible infección → incubación → síntomas →
## transformación → nuevo mutante (que hereda la cadena y puede infectar más).
##
## La probabilidad y las duraciones son configurables y el RNG es determinista
## con semilla, para que las pruebas sean reproducibles. Cada transformación se
## emite UNA sola vez por (cadena, víctima): sin puntuaciones duplicadas.

enum Stage { HEALTHY, EXPOSED, INFECTED, SYMPTOMATIC, TRANSFORMING, MUTANT }

const STAGE_NAMES: Array = ["SANO", "EXPUESTO", "INFECTADO", "SINTOMÁTICO", "TRANSFORMANDO", "MUTANTE"]

## Configuración por defecto (segundos y probabilidad 0..1).
const DEFAULT_CONFIG := {
	"infection_chance": 0.35,   # probabilidad por mordida
	"exposure": 8.0,            # EXPOSED -> INFECTED (si no se trata)
	"incubation": 90.0,         # INFECTED -> SYMPTOMATIC
	"symptomatic": 60.0,        # SYMPTOMATIC -> TRANSFORMING
	"transforming": 20.0,       # TRANSFORMING -> MUTANT (irreversible)
}

var config: Dictionary = {}
## agent_id -> {stage, timer, source, chain, generation, bites, treatments}
var records: Dictionary = {}
## Registro de propagación: [{victim, source, chain, generation, time, event}]
var propagation: Array = []
## Tiempo de simulación acumulado (segundos).
var time := 0.0
## Transformaciones ya emitidas: "chain|victim" -> true (evita duplicados).
var _emitted: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _init(seed_value: int = 1) -> void:
	config = DEFAULT_CONFIG.duplicate()
	rng.seed = seed_value


# ---------------------------------------------------------------------------
# Registro de agentes
# ---------------------------------------------------------------------------

## Alta de un agente. `chain` vacío crea una cadena nueva para él.
func register(agent_id: String, chain: String = "", generation: int = 0, stage: int = Stage.HEALTHY) -> Dictionary:
	if records.has(agent_id):
		return records[agent_id]
	var rec := {
		"stage": stage, "timer": 0.0, "source": "", "chain": chain if chain != "" else "cadena:%s" % agent_id,
		"generation": generation, "bites": 0, "treatments": 0,
	}
	records[agent_id] = rec
	return rec


## Registra un mutante ya transformado (hereda la cadena de su origen).
func register_mutant(mutant_id: String, chain: String, generation: int = 1) -> void:
	register(mutant_id, chain, generation, Stage.MUTANT)


func has(agent_id: String) -> bool:
	return records.has(agent_id)


func record_of(agent_id: String) -> Dictionary:
	if not records.has(agent_id):
		register(agent_id)
	return records[agent_id]


func stage_of(agent_id: String) -> int:
	return int(record_of(agent_id).stage)


func stage_name(agent_id: String) -> String:
	return STAGE_NAMES[stage_of(agent_id)]


func chain_of(agent_id: String) -> String:
	return String(record_of(agent_id).chain)


func generation_of(agent_id: String) -> int:
	return int(record_of(agent_id).generation)


func is_infected(agent_id: String) -> bool:
	return stage_of(agent_id) >= Stage.EXPOSED and stage_of(agent_id) <= Stage.TRANSFORMING


func is_mutant(agent_id: String) -> bool:
	return stage_of(agent_id) == Stage.MUTANT


# ---------------------------------------------------------------------------
# Mordidas y propagación
# ---------------------------------------------------------------------------

## Mordida de `biter_id` a `victim_id`. Devuelve
## {infected, victim, source, chain, generation, roll, chance}.
## Un agente ya infectado (o mutante) no vuelve a infectarse: solo se registra
## la mordida para las estadísticas.
func bite(biter_id: String, victim_id: String) -> Dictionary:
	var biter := record_of(biter_id)
	var victim := record_of(victim_id)
	biter.bites = int(biter.bites) + 1
	var chance := float(config.infection_chance)
	var roll := rng.randf()
	var already := int(victim.stage) != Stage.HEALTHY
	var infected := (not already) and roll < chance and biter_id != victim_id
	var chain := String(victim.chain)
	var generation := int(victim.generation)
	if infected:
		chain = String(biter.chain)
		generation = int(biter.generation) + 1
		victim.stage = Stage.EXPOSED
		victim.timer = 0.0
		victim.source = biter_id
		victim.chain = chain
		victim.generation = generation
		propagation.append({
			"victim": victim_id, "source": biter_id, "chain": chain,
			"generation": generation, "time": time, "event": "infeccion",
		})
	return {
		"infected": infected, "victim": victim_id, "source": biter_id,
		"chain": chain, "generation": generation, "roll": roll, "chance": chance,
	}


## Tratamiento antes de la transformación. Devuelve true si curó la infección.
## En TRANSFORMING o MUTANT ya no hay vuelta atrás.
func treat(agent_id: String, strength: float = 1.0) -> bool:
	if not records.has(agent_id):
		return false
	var rec: Dictionary = records[agent_id]
	var stage := int(rec.stage)
	if stage == Stage.HEALTHY or stage == Stage.TRANSFORMING or stage == Stage.MUTANT:
		return false
	rec.treatments = int(rec.treatments) + 1
	if strength >= 1.0:
		rec.stage = Stage.HEALTHY
		rec.timer = 0.0
		rec.source = ""
		return true
	# Tratamiento parcial: retrasa la progresión.
	rec.timer = maxf(0.0, float(rec.timer) - float(config.get("incubation", 90.0)) * strength)
	return false


## Avanza la simulación. Devuelve la lista de transformaciones ocurridas
## [{agent, chain, generation, source, mutant_id, time}] (una por agente).
func tick(delta: float) -> Array:
	time += delta
	var transformations: Array = []
	for agent_id in records.keys():
		var rec: Dictionary = records[agent_id]
		var stage := int(rec.stage)
		if stage <= Stage.HEALTHY or stage == Stage.MUTANT:
			continue
		rec.timer = float(rec.timer) + delta
		var timer := float(rec.timer)
		if stage == Stage.EXPOSED and timer >= float(config.exposure):
			rec.stage = Stage.INFECTED
			rec.timer = 0.0
		elif stage == Stage.INFECTED and timer >= float(config.incubation):
			rec.stage = Stage.SYMPTOMATIC
			rec.timer = 0.0
		elif stage == Stage.SYMPTOMATIC and timer >= float(config.symptomatic):
			rec.stage = Stage.TRANSFORMING
			rec.timer = 0.0
		elif stage == Stage.TRANSFORMING and timer >= float(config.transforming):
			rec.stage = Stage.MUTANT
			rec.timer = 0.0
			var key := "%s|%s" % [rec.chain, agent_id]
			if not _emitted.has(key):
				_emitted[key] = true
				var mutant_id := "mutante_de_%s" % agent_id
				var event := {
					"agent": agent_id, "chain": String(rec.chain), "generation": int(rec.generation),
					"source": String(rec.source), "mutant_id": mutant_id, "time": time,
				}
				propagation.append({
					"victim": agent_id, "source": String(rec.source), "chain": String(rec.chain),
					"generation": int(rec.generation), "time": time, "event": "transformacion",
				})
				transformations.append(event)
	return transformations


# ---------------------------------------------------------------------------
# Consultas y estado
# ---------------------------------------------------------------------------

## Quién infectó a `agent` (cadena completa de origen, más reciente al final).
func lineage(agent_id: String) -> Array:
	var out: Array = []
	var current := agent_id
	var guard := 0
	while records.has(current) and guard < 64:
		var rec: Dictionary = records[current]
		out.push_front(current)
		current = String(rec.source)
		if current == "":
			break
		guard += 1
	return out


func counts() -> Dictionary:
	var out := {"sanos": 0, "expuestos": 0, "infectados": 0, "sintomaticos": 0, "transformando": 0, "mutantes": 0}
	for rec in records.values():
		match int(rec.stage):
			Stage.HEALTHY: out.sanos += 1
			Stage.EXPOSED: out.expuestos += 1
			Stage.INFECTED: out.infectados += 1
			Stage.SYMPTOMATIC: out.sintomaticos += 1
			Stage.TRANSFORMING: out.transformando += 1
			Stage.MUTANT: out.mutantes += 1
	return out


func to_state() -> Dictionary:
	return {
		"records": records.duplicate(true), "propagation": propagation.duplicate(true),
		"time": time, "emitted": _emitted.duplicate(), "config": config.duplicate(),
		"seed": rng.seed, "state": rng.state,
	}


func from_state(state: Dictionary) -> void:
	records = (state.get("records", {}) as Dictionary).duplicate(true)
	propagation = (state.get("propagation", []) as Array).duplicate(true)
	time = float(state.get("time", 0.0))
	_emitted = (state.get("emitted", {}) as Dictionary).duplicate()
	config = (state.get("config", DEFAULT_CONFIG) as Dictionary).duplicate()
	rng.seed = int(state.get("seed", 1))
	rng.state = int(state.get("state", 0))
