class_name MeleeCombat
extends RefCounted
## Combate cuerpo a cuerpo sin armas (Etapa 20).
##
## Componente PURO y reutilizable por el jugador y los NPC: no conoce nodos ni
## escena. Un ataque tiene alcance efectivo, tiempo de ejecución, ventana de
## impacto, daño, coste de stamina y aturdimiento; el impacto se resuelve
## comprobando la DISTANCIA real al objetivo (nunca daño instantáneo a ciegas).
##
## Acciones: golpe rápido, golpe fuerte, bloqueo, esquiva y recuperación de
## stamina. El bloqueo reduce el daño y cuesta stamina; la esquiva anula el
## golpe si queda stamina. Recibir un golpe puede aturdir e interrumpir.

enum Attack { QUICK, HEAVY }

## Configuración por ataque (segundos, metros, unidades de stamina/daño).
const ATTACKS: Dictionary = {
	Attack.QUICK: {
		"name": "Golpe rápido", "range": 1.9, "duration": 0.38, "impact_at": 0.45,
		"damage": 7.0, "stamina": 6.0, "stun": 0.25, "cooldown": 0.05,
	},
	Attack.HEAVY: {
		"name": "Golpe fuerte", "range": 2.2, "duration": 0.72, "impact_at": 0.55,
		"damage": 16.0, "stamina": 16.0, "stun": 0.8, "cooldown": 0.25,
	},
}

const MAX_STAMINA := 100.0
const STAMINA_REGEN := 9.0
const REGEN_DELAY := 0.8
const BLOCK_COST := 4.0
const DODGE_COST := 10.0
const BLOCK_REDUCTION := 0.65

var stamina := MAX_STAMINA
## Tiempo de aturdimiento restante (no puede actuar).
var stunned := 0.0
var blocking := false
## Ataque en curso: -1 = ninguno.
var _attack := -1
var _elapsed := 0.0
var _impact_done := false
var _target_id := ""
var _cooldown := 0.0
var _since_action := REGEN_DELAY
## Contadores auditables.
var attacks_started := 0
var hits_landed := 0
var hits_blocked := 0
var hits_dodged := 0


func is_busy() -> bool:
	return _attack >= 0


func is_stunned() -> bool:
	return stunned > 0.0


func can_start(kind: int) -> Dictionary:
	if stunned > 0.0:
		return {"ok": false, "reason": "aturdido"}
	if _attack >= 0:
		return {"ok": false, "reason": "atacando"}
	if _cooldown > 0.0:
		return {"ok": false, "reason": "recuperando"}
	var cost := float(ATTACKS[kind].stamina)
	if stamina < cost:
		return {"ok": false, "reason": "sin stamina"}
	return {"ok": true, "reason": ""}


## Inicia un ataque contra `target_id` (la distancia se comprueba al impactar).
func start(kind: int, target_id: String = "") -> bool:
	var check := can_start(kind)
	if not bool(check.ok):
		return false
	_attack = kind
	_elapsed = 0.0
	_impact_done = false
	_target_id = target_id
	stamina = maxf(0.0, stamina - float(ATTACKS[kind].stamina))
	attacks_started += 1
	_since_action = 0.0
	return true


## Avanza el ataque. Devuelve {impact, attack, target_id, distance_checked} en
## el instante de impacto (una sola vez por ataque).
func tick(delta: float) -> Dictionary:
	stunned = maxf(0.0, stunned - delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	_since_action += delta
	var out := {"impact": false, "attack": -1, "target_id": ""}
	if _attack < 0:
		_regen(delta)
		return out
	_elapsed += delta
	var cfg: Dictionary = ATTACKS[_attack]
	if not _impact_done and _elapsed >= float(cfg.duration) * float(cfg.impact_at):
		_impact_done = true
		out = {"impact": true, "attack": _attack, "target_id": _target_id}
	if _elapsed >= float(cfg.duration):
		_cooldown = float(cfg.cooldown)
		_attack = -1
		_target_id = ""
	return out


## Resuelve un impacto contra un objetivo a `distance` metros.
## Devuelve {hit, blocked, dodged, damage, stun, reason}.
func resolve_hit(distance: float, target_blocking: bool = false, target_dodging: bool = false) -> Dictionary:
	var kind := _attack if _attack >= 0 else Attack.QUICK
	var cfg: Dictionary = ATTACKS[kind]
	var out := {"hit": false, "blocked": false, "dodged": false,
		"damage": 0.0, "stun": 0.0, "reason": ""}
	if distance > float(cfg.range):
		out.reason = "fuera de alcance"
		return out
	if target_dodging:
		out.dodged = true
		out.reason = "esquivado"
		hits_dodged += 1
		return out
	var damage := float(cfg.damage)
	if target_blocking:
		damage *= (1.0 - BLOCK_REDUCTION)
		out.blocked = true
		hits_blocked += 1
	out.hit = true
	out.damage = damage
	out.stun = float(cfg.stun) * (0.4 if target_blocking else 1.0)
	hits_landed += 1
	return out


## Activa o desactiva el bloqueo (cuesta stamina al activarse con éxito).
func try_block(on: bool) -> bool:
	if on and not blocking:
		if stunned > 0.0 or stamina < BLOCK_COST:
			return false
		stamina = maxf(0.0, stamina - BLOCK_COST)
		_since_action = 0.0
	blocking = on
	return true


## Esquiva: anula el próximo golpe si queda stamina y no está aturdido.
func try_dodge() -> bool:
	if stunned > 0.0 or _attack >= 0 or stamina < DODGE_COST:
		return false
	stamina = maxf(0.0, stamina - DODGE_COST)
	_since_action = 0.0
	return true


## Recibe un golpe: aplica aturdimiento e interrumpe el ataque en curso.
func take_hit(damage: float, stun: float) -> Dictionary:
	stunned = maxf(stunned, stun)
	if _attack >= 0:
		_attack = -1
		_impact_done = false
		_target_id = ""
	return {"stunned": stunned, "damage": damage}


## Resolución inmediata para la IA, que ya tiene su propio enfriamiento de
## ataque: comprueba alcance real, consume stamina y devuelve el resultado.
func instant_strike(kind: int, target_id: String, distance: float, target_blocking: bool = false) -> Dictionary:
	var check := can_start(kind)
	if not bool(check.ok):
		return {"hit": false, "blocked": false, "dodged": false, "damage": 0.0, "stun": 0.0,
			"reason": String(check.reason)}
	_attack = kind
	_impact_done = true
	_target_id = target_id
	var res := resolve_hit(distance, target_blocking, false)
	_attack = -1
	_impact_done = false
	_target_id = ""
	stamina = maxf(0.0, stamina - float(ATTACKS[kind].stamina))
	_since_action = 0.0
	attacks_started += 1
	return res


func _regen(delta: float) -> void:
	if _since_action < REGEN_DELAY:
		return
	stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * delta)


func describe() -> String:
	return "stamina %.0f · %s%s" % [
		stamina,
		"aturdido %.1fs" % stunned if stunned > 0.0 else "listo",
		" · bloqueando" if blocking else "",
	]


func to_state() -> Dictionary:
	return {
		"stamina": stamina, "stunned": stunned, "blocking": blocking,
		"attacks": attacks_started, "hits": hits_landed,
		"blocked": hits_blocked, "dodged": hits_dodged,
	}


func from_state(state: Dictionary) -> void:
	stamina = float(state.get("stamina", MAX_STAMINA))
	stunned = float(state.get("stunned", 0.0))
	blocking = bool(state.get("blocking", false))
	attacks_started = int(state.get("attacks", 0))
	hits_landed = int(state.get("hits", 0))
	hits_blocked = int(state.get("blocked", 0))
	hits_dodged = int(state.get("dodged", 0))
