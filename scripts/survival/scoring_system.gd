class_name ScoringSystem
extends RefCounted
## Puntuación auditables de la partida (Etapa 16).
##
## Todo punto nace de un EVENTO registrado con su actor, tipo, detalle y origen.
## Los pesos están centralizados en SurvivalConfig.SCORE_WEIGHTS. Los recursos
## encontrados en el mapa y los arrebatados a otros supervivientes se contabilizan
## por separado, y una transferencia entre inventarios no genera puntos por sí
## misma (solo el robo/combate registrado una vez): no hay duplicaciones ni
## transferencias circulares que inflen la puntuación.

var events: Array = []
var weights: Dictionary = {}


func _init() -> void:
	weights = SurvivalConfig.SCORE_WEIGHTS.duplicate()


## Registra un evento puntuable. `detail` describe cómo se obtuvo.
func record(actor_id: String, kind: String, detail: Dictionary = {}) -> Dictionary:
	var base := float(weights.get(kind, 0.0))
	var amount := float(detail.get("amount", 1.0))
	# La supervivencia se acumula por minuto completo.
	if kind == "survive_minute":
		amount = float(detail.get("minutes", 1))
	var points := base * amount
	var event := {
		"actor": actor_id, "kind": kind, "points": points,
		"detail": detail.duplicate(), "time": float(detail.get("time", 0.0)),
	}
	events.append(event)
	return event


## Puntos totales de un superviviente.
## ¿Ya existe un evento de ese tipo entre dos supervivientes? Evita puntuar
## intercambios circulares entre la misma pareja.
func pair_event_exists(a: String, b: String, kind: String) -> bool:
	for e in events:
		if String(e.kind) != kind:
			continue
		var actor := String(e.actor)
		var other := String(e.detail.get("with", e.detail.get("victim", "")))
		if (actor == a and other == b) or (actor == b and other == a):
			return true
	return false


func total_for(actor_id: String) -> float:
	var total := 0.0
	for e in events:
		if String(e.actor) == actor_id:
			total += float(e.points)
	return total


## Desglose por tipo de evento (auditoría).
func breakdown_for(actor_id: String) -> Dictionary:
	var out: Dictionary = {}
	for e in events:
		if String(e.actor) != actor_id:
			continue
		var kind := String(e.kind)
		out[kind] = float(out.get(kind, 0.0)) + float(e.points)
	return out


## Recursos obtenidos del mapa frente a los obtenidos de otros supervivientes.
func origins_for(actor_id: String) -> Dictionary:
	var map_units := 0
	var survivor_units := 0
	for e in events:
		if String(e.actor) != actor_id:
			continue
		var units := int(e.detail.get("units", 0))
		if String(e.kind) == "loot_map":
			map_units += units
		elif String(e.kind) in ["loot_survivor", "rob"]:
			survivor_units += units
	return {"mapa": map_units, "supervivientes": survivor_units}


## Clasificación ordenada (mayor puntuación primero; empate → más tiempo vivo).
func rank(survivors: Array) -> Array:
	var rows: Array = []
	for s in survivors:
		var data: SurvivorData = s
		var total := total_for(data.id)
		data.score = total
		rows.append({
			"id": data.id, "name": data.name, "score": total,
			"alive": data.is_alive(), "survived": data.survived_seconds,
			"breakdown": breakdown_for(data.id), "origins": origins_for(data.id),
		})
	rows.sort_custom(func(a, b):
		if is_equal_approx(float(a.score), float(b.score)):
			return float(a.survived) > float(b.survived)
		return float(a.score) > float(b.score))
	for i in range(rows.size()):
		rows[i]["position"] = i + 1
	return rows


func winner(survivors: Array) -> Dictionary:
	var rows := rank(survivors)
	return rows[0] if not rows.is_empty() else {}


## Registro legible de la auditoría de un superviviente.
func audit_lines(actor_id: String) -> Array:
	var lines: Array = []
	for e in events:
		if String(e.actor) != actor_id:
			continue
		lines.append("%s: %+.1f (%s)" % [e.kind, float(e.points), str(e.detail)])
	return lines


func to_state() -> Dictionary:
	return {"events": events.duplicate(true), "weights": weights.duplicate()}


func from_state(state: Dictionary) -> void:
	events = (state.get("events", []) as Array).duplicate(true)
	weights = (state.get("weights", weights) as Dictionary).duplicate()
