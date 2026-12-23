class_name AcousticEventSystem
extends Node
## Sistema acústico compartido por el audio y la IA (Etapa 17).
##
## Todo sonido relevante del mundo se publica como un EVENTO con tipo, posición,
## intensidad, radio, tiempo, fuente y características acústicas. Los NPC y los
## mutantes lo interpretan según su percepción: distancia, oclusión por muros,
## clima y capacidad auditiva. No es información perfecta: la posición percibida
## lleva incertidumbre proporcional a lo débil que llegue el sonido.
##
## Un disparo en la ciudad puede hacer que un NPC investigue, otro se esconda,
## otro huya y otro aproveche el ruido para saquear: cada uno decide con su
## personalidad y situación.

signal event_emitted(event: Dictionary)

const MAX_EVENTS := 32
const EVENT_MEMORY := 10.0

## Radio base (metros) de cada tipo de sonido con intensidad 1.
const RADII: Dictionary = {
	"gunshot": 55.0, "player_shot": 55.0, "explosion": 80.0, "grenade_throw": 18.0,
	"mutant_roar": 35.0, "melee": 14.0, "scream": 30.0, "reload": 8.0,
	"footstep": 6.0, "item": 5.0, "door": 12.0, "craft": 7.0,
}

var events: Array = []
var elapsed := 0.0
var ctx
## NPC registrados como oyentes.
var listeners: Array = []
var emitted_total := 0


func setup(context) -> void:
	ctx = context
	events = []
	listeners = []
	elapsed = 0.0
	emitted_total = 0


func register_listener(npc) -> void:
	if npc != null and not listeners.has(npc):
		listeners.append(npc)


func unregister_listener(npc) -> void:
	listeners.erase(npc)


func tick(delta: float) -> void:
	elapsed += delta
	while not events.is_empty() and float(events[0].time) < elapsed - EVENT_MEMORY:
		events.pop_front()


## Publica un sonido. Devuelve el evento (diccionario serializable).
func emit_event(kind: String, pos: Vector3, intensity: float = 1.0, source: String = "", acoustic: Dictionary = {}) -> Dictionary:
	var event := {
		"type": kind,
		"pos": pos,
		"intensity": clampf(intensity, 0.05, 2.0),
		"radius": float(RADII.get(kind, 10.0)) * clampf(intensity, 0.05, 2.0),
		"time": elapsed,
		"source": source,
		"acoustic": {
			"indoor": bool(acoustic.get("indoor", false)),
			"echo": bool(acoustic.get("echo", false)),
			"material": String(acoustic.get("material", "aire")),
		},
	}
	events.append(event)
	if events.size() > MAX_EVENTS:
		events.pop_front()
	emitted_total += 1
	event_emitted.emit(event)
	# La IA percibe el evento con sus límites.
	for npc in listeners:
		if is_instance_valid(npc):
			npc.perceive_sound(event)
	if ctx != null and ctx.mutants != null:
		ctx.mutants.hear_noise(pos, event.radius)
	return event


## Cuánto "suena" un evento para un oyente (0..1). Nunca es una posición exacta.
func audible_to(listener_pos: Vector3, event: Dictionary, hearing: float = 1.0, exclude_rid: RID = RID()) -> float:
	var radius := float(event.radius) * clampf(hearing, 0.2, 2.0)
	var d := listener_pos.distance_to(event.pos)
	if d > radius:
		return 0.0
	var value := (1.0 - d / maxf(radius, 0.01)) * float(event.intensity)
	if _occluded(listener_pos, event.pos, exclude_rid):
		value *= 0.45
	if ctx != null and ctx.environment != null and ctx.environment.weather != null and ctx.environment.weather.is_raining():
		value *= 0.85  # la lluvia enmascara
	if ctx != null and ctx.environment != null and ctx.environment.is_night():
		value *= 1.10  # de noche el sonido se oye más
	return clampf(value, 0.0, 1.0)


func _occluded(from: Vector3, to: Vector3, exclude_rid: RID) -> bool:
	var host := get_parent()
	if host is not Node3D or not (host as Node3D).is_inside_tree():
		return false
	var world := (host as Node3D).get_world_3d()
	if world == null:
		return false
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.4, 0), to + Vector3(0, 0.8, 0))
	if exclude_rid != RID():
		q.exclude = [exclude_rid]
	return not world.direct_space_state.intersect_ray(q).is_empty()


func recent(max_age: float = 3.0) -> Array:
	var out: Array = []
	for e in events:
		if elapsed - float(e.time) <= max_age:
			out.append(e)
	return out


func events_of_type(kind: String, max_age: float = 5.0) -> Array:
	var out: Array = []
	for e in recent(max_age):
		if String(e.type) == kind:
			out.append(e)
	return out


func to_state() -> Dictionary:
	return {"events": events.duplicate(true), "elapsed": elapsed}


func from_state(state: Dictionary) -> void:
	events = (state.get("events", []) as Array).duplicate(true)
	elapsed = float(state.get("elapsed", 0.0))
