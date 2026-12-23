class_name SurvivorData
extends RefCounted
## Datos comunes de un superviviente (jugador o NPC) en la Etapa 16.
##
## No conoce la escena ni el modelo 3D: agrupa identidad, necesidades,
## inventario, personalidad DINÁMICA (tendencias que cambian con las
## experiencias), memoria de acontecimientos y objetivos. El agente visual
## (SurvivorNPC o el jugador FPS) es una referencia opcional en `agent`.

var id := ""
var name := ""
var age := 30
var is_player := false
var alive := true
var eliminated := false
## Necesidades corporales y estado físico.
var needs: SurvivalNeeds
## Inventario propio (nunca compartido entre supervivientes).
var inventory: InventoryComponent
## Combate cuerpo a cuerpo (stamina, bloqueo, aturdimiento) (Etapa 20).
var melee: MeleeCombat
## Tendencias de comportamiento 0..1; evolucionan con la partida.
var personality: Dictionary = {}
var base_personality: Dictionary = {}
## Memoria breve de acontecimientos vividos (para decisiones y HUD).
var memory: Array = []
## Objetivo actual y destino.
var goal := "explorar"
var goal_target := Vector3.ZERO
var goal_survivor := ""
## Agente visual (CharacterBody3D del NPC o nodo del jugador).
var agent: Node3D
## Variante visual del catálogo (CharacterVariantDB); "" = modelo base.
var visual_variant_id := ""
## Estadísticas de la partida.
var kills := 0
var robbed := 0
var crafted := 0
var explored: Dictionary = {}
var score := 0.0
var spawn_position := Vector3.ZERO
var survived_seconds := 0.0
var killed_by := ""
## Enfriamientos de acciones sociales por pareja ("rob:<id>" -> tiempo).
var social_cooldowns: Dictionary = {}
## Alianza temporal actual (id del aliado, "" si ninguna) y último agresor percibido.
var ally_id := ""
var aggressor_id := ""


func _init(survivor_id: String = "", survivor_name: String = "", player_controlled: bool = false) -> void:
	id = survivor_id
	name = survivor_name
	is_player = player_controlled
	needs = SurvivalNeeds.new()
	inventory = InventoryComponent.new()
	inventory.owner_id = id
	melee = MeleeCombat.new()
	personality = {"aggression": 0.5, "cooperation": 0.5, "caution": 0.5, "greed": 0.5, "loyalty": 0.5, "curiosity": 0.5, "risk_tolerance": 0.5}
	base_personality = personality.duplicate()


func is_alive() -> bool:
	return alive and not eliminated and needs != null and not needs.is_dead()


## Ajusta tendencias (evolución explicable, no aleatoria).
func adjust_personality(changes: Dictionary) -> void:
	for key in changes.keys():
		if personality.has(String(key)):
			personality[String(key)] = clampf(float(personality[key]) + float(changes[key]), 0.0, 1.0)


## Deriva la personalidad de las experiencias: hambre, sed, agresiones, miedo,
## escasez y relaciones. Reglas explícitas y deterministas.
func evolve_personality(relations: RelationshipSystem, other_ids: Array) -> void:
	var hunger_pressure := 0.0
	if needs != null:
		hunger_pressure = (maxf(0.0, 40.0 - needs.nutrition) + maxf(0.0, 40.0 - needs.hydration)) / 80.0
	if hunger_pressure > 0.1:
		adjust_personality({"greed": hunger_pressure * 0.02, "cooperation": -hunger_pressure * 0.02})
	if needs != null and needs.health < 35.0:
		adjust_personality({"caution": 0.02, "aggression": -0.01})
	var hostility := 0.0
	var trust := 0.0
	for other in other_ids:
		if other == id or not relations.records.has(RelationshipSystem.pair_key(id, String(other))):
			continue
		var side := relations.directed(id, String(other))
		hostility += float(side.hostility)
		trust += float(side.trust)
	if hostility > 0.3:
		adjust_personality({"aggression": 0.015, "cooperation": -0.01})
	if trust > 0.5:
		adjust_personality({"loyalty": 0.01, "cooperation": 0.01})


func remember(kind: String, text: String, other_id: String = "", amount: float = 0.0) -> void:
	memory.append({"kind": kind, "text": text, "other": other_id, "amount": amount})
	if memory.size() > 12:
		memory.pop_front()


## Últimos recuerdos de un tipo (p. ej. robos sufridos).
func memories_of(kind: String) -> Array:
	var out: Array = []
	for m in memory:
		if String(m.kind) == kind:
			out.append(m)
	return out


## Daño físico del superviviente (fuente: mutante, otro superviviente...).
func take_damage(amount: float, source_id: String = "", protection: float = 0.0) -> void:
	if needs == null or not alive:
		return
	needs.apply_damage(amount, protection)
	if source_id != "" and amount > 0.0:
		remember("agresion", "%s me hirió (%.0f)" % [source_id, amount], source_id, amount)
	if needs.is_dead():
		die(source_id)


func die(killer_id: String = "") -> void:
	if not alive:
		return
	alive = false
	eliminated = true
	killed_by = killer_id
	if needs != null:
		needs.dead = true


func summary() -> String:
	if not alive:
		return "%s (eliminado)" % name
	return "%s · %d%% salud · %s" % [name, int(needs.health), ", ".join(needs.status_flags()) if not needs.status_flags().is_empty() else "estable"]


func to_state() -> Dictionary:
	return {
		"id": id, "name": name, "age": age, "is_player": is_player, "alive": alive,
		"eliminated": eliminated, "needs": needs.to_state(), "inventory": inventory.to_state(),
		"personality": personality.duplicate(), "goal": goal, "goal_survivor": goal_survivor,
		"kills": kills, "score": score,
	}
