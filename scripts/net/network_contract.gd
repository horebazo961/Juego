class_name NetworkContract
extends RefCounted
## Contrato de red para la futura arquitectura multijugador (Etapa 19).
##
## Esto NO implementa multijugador: define las INTERFACES y la política de
## autoridad para que las implementaciones locales puedan sustituirse por una
## réplica sincronizada sin reescribir la lógica de juego.
##
## Modelo: servidor autoritativo (estilo DayZ). El cliente solo predice
## movimiento y envía COMANDOS; el servidor decide y emite EVENTOS/SNAPSHOTS.
## Nada de lo marcado como autoritativo puede confiarse al cliente.

enum Authority { SERVER, CLIENT_PREDICTED, LOCAL_ONLY }

enum Message { COMMAND, EVENT, SNAPSHOT, ACK }

## Estados que SOLO decide el servidor (el cliente nunca los fija).
const AUTHORITATIVE_STATES: Array = [
	"inventory", "loot", "damage", "ammo", "infection",
	"transformation", "npc_state",
]

## Estados que el cliente puede predecir y corregir con el servidor.
const PREDICTED_STATES: Array = ["position", "animation"]

## Canal de cada tipo de mensaje.
const CHANNELS: Dictionary = {
	"inventory": "reliable", "loot": "reliable", "damage": "reliable",
	"ammo": "reliable", "infection": "reliable", "transformation": "reliable",
	"npc_state": "reliable", "position": "unreliable_ordered", "animation": "unreliable",
}


static func authority_for(state: String) -> int:
	if AUTHORITATIVE_STATES.has(state):
		return Authority.SERVER
	if PREDICTED_STATES.has(state):
		return Authority.CLIENT_PREDICTED
	return Authority.LOCAL_ONLY


static func channel_for(state: String) -> String:
	return String(CHANNELS.get(state, "reliable"))


## Sobre (envelope) estándar de un mensaje. Todo mensaje lleva su tick de
## simulación y un id de actor, para poder ordenarse y auditarse.
static func envelope(kind: int, state: String, actor_id: String, tick: int, payload: Dictionary) -> Dictionary:
	return {
		"kind": kind, "state": state, "actor": actor_id, "tick": tick,
		"payload": payload.duplicate(true), "authority": authority_for(state),
	}


## Valida un sobre y la autoridad de quien lo envía. Devuelve {ok, reason}.
## `sender_is_server` lo decide la capa de red real (aquí es un parámetro).
static func validate(msg: Dictionary, sender_is_server: bool) -> Dictionary:
	for key in ["kind", "state", "actor", "tick", "payload"]:
		if not msg.has(key):
			return {"ok": false, "reason": "falta %s" % key}
	var state := String(msg.state)
	if authority_for(state) == Authority.SERVER and not sender_is_server:
		return {"ok": false, "reason": "el cliente no puede modificar %s" % state}
	if int(msg.tick) < 0:
		return {"ok": false, "reason": "tick inválido"}
	return {"ok": true, "reason": ""}


## Documento legible del reparto de responsabilidades (para el informe).
static func describe() -> Array:
	var out: Array = []
	for state in AUTHORITATIVE_STATES:
		out.append("%s → SERVIDOR (%s)" % [state, channel_for(state)])
	for state in PREDICTED_STATES:
		out.append("%s → CLIENTE PREDICE (%s)" % [state, channel_for(state)])
	return out
