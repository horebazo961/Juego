class_name RelationshipSystem
extends RefCounted
## Relaciones dinámicas entre supervivientes (Etapa 16).
##
## Cada par tiene un registro propio y simétrico en la clave de almacenamiento,
## pero los valores se interpretan de forma dirigida: la confianza de A hacia B
## no tiene por qué ser la de B hacia A. Se guardan ambos sentidos.
##
## Campos por sentido (A→B): trust, hostility, debt, fear, reputation,
## attacks (agresiones de B a A), trades y un historial breve.
##
## Etapa 19: cada sentido tiene además un ESTADO explícito derivado
## (NEUTRAL, ALLIED, SUSPICIOUS, HOSTILE, BETRAYED) y un registro de CAUSAS:
## todo cambio de relación pasa por adjust_with_reason() y queda justificado.
## Los estados se derivan de los valores, no se asignan al azar.

enum RelationState { NEUTRAL, ALLIED, SUSPICIOUS, HOSTILE, BETRAYED }

const STATE_NAMES: Array = ["NEUTRAL", "ALIADO", "SOSPECHOSO", "HOSTIL", "TRAICIONADO"]

var records: Dictionary = {}


static func pair_key(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


func _defaults() -> Dictionary:
	return {"trust": 0.2, "hostility": 0.0, "debt": 0.0, "fear": 0.0, "reputation": 0.0, "attacks": 0, "trades": 0, "history": [], "reasons": [], "betrayed": false}


## Registro del par con los dos sentidos ("ab" = a hacia b, "ba" = b hacia a).
func get_record(a: String, b: String) -> Dictionary:
	var key := pair_key(a, b)
	if not records.has(key):
		records[key] = {"ab": _defaults(), "ba": _defaults()}
	return records[key]


## Sentido concreto: cómo ve `from_id` a `to_id`.
func directed(from_id: String, to_id: String) -> Dictionary:
	var rec := get_record(from_id, to_id)
	return rec["ab"] if from_id < to_id else rec["ba"]


func _other_side(from_id: String, to_id: String) -> Dictionary:
	var rec := get_record(from_id, to_id)
	return rec["ba"] if from_id < to_id else rec["ab"]


## Ajusta los valores de `from_id` hacia `to_id` (y opcionalmente el otro sentido).
func adjust(from_id: String, to_id: String, changes: Dictionary, mutual: bool = false) -> void:
	var side := directed(from_id, to_id)
	for key in changes.keys():
		if side.has(String(key)):
			side[String(key)] = clampf(float(side[key]) + float(changes[key]), -1.0, 1.0) if String(key) != "attacks" and String(key) != "trades" else maxi(0, int(side[key]) + int(changes[key]))
	if mutual:
		var back := _other_side(from_id, to_id)
		for key in changes.keys():
			if back.has(String(key)):
				back[String(key)] = clampf(float(back[key]) + float(changes[key]) * 0.5, -1.0, 1.0) if String(key) != "attacks" and String(key) != "trades" else maxi(0, int(back[key]) + int(changes[key]))


func record_trade(a: String, b: String) -> void:
	adjust(a, b, {"trust": 0.08, "trades": 1, "debt": 0.0}, true)
	_push_history(a, b, "intercambio")


func record_attack(attacker: String, victim: String) -> void:
	# La víctima recuerda haber sido agredida; el agresor no se autoabsuelve.
	adjust(victim, attacker, {"hostility": 0.35, "trust": -0.3, "fear": 0.25, "attacks": 1})
	adjust(attacker, victim, {"hostility": 0.1})
	_push_history(attacker, victim, "agresión")


func record_help(helper: String, helped: String) -> void:
	adjust(helped, helper, {"trust": 0.15, "debt": 0.2})
	_push_history(helper, helped, "ayuda")


func record_betrayal(betrayer: String, victim: String) -> void:
	adjust(victim, betrayer, {"trust": -0.4, "hostility": 0.3}, false)
	directed(victim, betrayer).betrayed = true
	# El motivo se registra en la visión de la VÍCTIMA sobre el traidor.
	_push_reason(victim, betrayer, "traición")
	_push_history(betrayer, victim, "traición")


## Cambio de relación CON causa registrada. `reason` es obligatoria: no hay
## cambios de relación sin un motivo evaluable (necesidad, robo, ayuda, ataque).
func adjust_with_reason(from_id: String, to_id: String, changes: Dictionary, reason: String, mutual: bool = false) -> void:
	adjust(from_id, to_id, changes, mutual)
	_push_reason(from_id, to_id, reason)
	if changes.has("hostility") and float(changes.hostility) > 0.0:
		_push_history(from_id, to_id, reason)


func _push_reason(from_id: String, to_id: String, reason: String) -> void:
	var side := directed(from_id, to_id)
	var reasons: Array = side.reasons
	reasons.append({"reason": reason, "trust": float(side.trust), "hostility": float(side.hostility)})
	if reasons.size() > 12:
		reasons.pop_front()


## Causas registradas de cómo ve `from_id` a `to_id`.
func reason_log(from_id: String, to_id: String) -> Array:
	return (directed(from_id, to_id).reasons as Array).duplicate(true)


## Estado explícito derivado de los valores y del historial de traición.
func state_of(from_id: String, to_id: String) -> int:
	var side := directed(from_id, to_id)
	if bool(side.get("betrayed", false)):
		return RelationState.BETRAYED
	if float(side.hostility) > 0.5 and float(side.trust) <= 0.0:
		return RelationState.HOSTILE
	if float(side.trust) > 0.55 and float(side.hostility) < 0.2:
		return RelationState.ALLIED
	if float(side.trust) < 0.15 or float(side.fear) > 0.35:
		return RelationState.SUSPICIOUS
	return RelationState.NEUTRAL


func state_name(from_id: String, to_id: String) -> String:
	return STATE_NAMES[state_of(from_id, to_id)]


func _push_history(a: String, b: String, text: String) -> void:
	var rec := get_record(a, b)
	for side in ["ab", "ba"]:
		var hist: Array = rec[side].history
		hist.append(text)
		if hist.size() > 8:
			hist.pop_front()


## Descripción legible de la relación A→B (HUD y depuración).
func describe(a: String, b: String) -> String:
	var side := directed(a, b)
	return "conf %.2f · host %.2f · miedo %.2f · deuda %.2f" % [side.trust, side.hostility, side.fear, side.debt]


func is_hostile(a: String, b: String) -> bool:
	var side := directed(a, b)
	return float(side.hostility) > 0.5 and float(side.trust) < 0.0


func is_friendly(a: String, b: String) -> bool:
	var side := directed(a, b)
	return float(side.trust) > 0.55 and float(side.hostility) < 0.2


func to_state() -> Dictionary:
	return records.duplicate(true)


func from_state(state: Dictionary) -> void:
	records = state.duplicate(true)
