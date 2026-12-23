class_name NPCDecisionSystem
extends RefCounted
## IA de decisión de los supervivientes NPC (Etapa 16).
##
## Evalúa alternativas con utilidades explicables a partir de:
## necesidades, riesgo percibido, salud, armamento, relaciones y personalidad.
## REGLA FUNDAMENTAL: solo usa lo que el NPC ha percibido (npc.known_*), nunca la
## posición global del jugador ni inventarios ajenos no observados.
##
## Interfaz esperada de `npc` (SurvivorNPC):
##   data (SurvivorData), known_mutants (Array), known_survivors (Dictionary
##   id -> {pos, agent}), known_loot (Array), ctx (contexto de partida).

## Contador real de evaluaciones de IA (métrica de rendimiento y auditoría).
static var evaluations := 0


## Devuelve {kind, reason, score, target_pos, target_id, intent}.
func evaluate(npc, _ctx) -> Dictionary:
	evaluations += 1
	var options: Array = []
	var data: SurvivorData = npc.data
	if data == null or not data.is_alive():
		return {"kind": "none", "reason": "muerto", "score": 0.0, "target_pos": Vector3.ZERO, "target_id": "", "intent": ""}
	var needs := data.needs
	var pers := data.personality
	var threat: Node3D = _nearest_mutant(npc)
	var armed := data.inventory.equipped_weapon != ""
	var health_ratio := needs.health / 100.0

	# --- Amenaza mutante: huir o defenderse ---
	if threat != null:
		var d := data.agent.global_position.distance_to(threat.global_position) if data.agent != null else 20.0
		var flee := 0.55 + needs.fear / 200.0 + (1.0 - health_ratio) * 0.35 + float(pers.caution) * 0.25 + (0.2 if not armed else 0.0)
		var fight := float(pers.aggression) * 0.55 + (0.35 if armed else -0.2) + health_ratio * 0.3 - (0.25 if d > 15.0 else 0.0)
		var hide := float(pers.caution) * 0.55 + (1.0 - health_ratio) * 0.35 + needs.fear / 250.0
		if flee >= fight:
			options.append(_opt("flee", "miedo al mutante a %.0f m" % d, flee, threat.global_position, "", "huir"))
		else:
			options.append(_opt("defend", "arma en mano contra mutante a %.0f m" % d, fight, threat.global_position, "", "combatir"))
		if hide > maxf(flee, fight) * 0.9:
			options.append(_opt("hide", "busca cobertura ante el mutante", hide, threat.global_position, "", "esconderse"))

	# --- Reacción a sonidos percibidos (percepción acústica) ---
	if not npc.heard_events.is_empty():
		var ev: Dictionary = npc.heard_events[-1]
		var dist: float = npc.data.agent.global_position.distance_to(ev.pos) if npc.data.agent != null else 30.0
		var curiosity := float(pers.get("curiosity", 0.5))
		var investigate := curiosity * 0.55 + float(pers.aggression) * 0.20 + (0.10 if armed else 0.0) \
			+ (1.0 - clampf(dist / 60.0, 0.0, 1.0)) * 0.15
		var hide_noise := float(pers.caution) * 0.55 + needs.fear / 200.0 + (1.0 - health_ratio) * 0.20
		var flee_noise := (1.0 - health_ratio) * 0.45 + float(pers.caution) * 0.25 + needs.fear / 150.0
		var exploit := float(pers.greed) * 0.45 + (0.15 if not armed else 0.0) + (0.10 if not npc.known_loot.is_empty() else 0.0)
		options.append(_opt("investigate_sound", "ruido de %s a %.0f m" % [String(ev.type), dist], investigate, ev.pos, "", "investigar"))
		options.append(_opt("hide", "ruido peligroso: esconderse", hide_noise, ev.pos, "", "esconderse"))
		options.append(_opt("flee_noise", "ruido: alejarse", flee_noise, ev.pos, "", "huir"))
		options.append(_opt("exploit_noise", "aprovechar el ruido para saquear", exploit, ev.pos, "", "saquear"))

	# --- Necesidades fisiológicas ---
	var water := _has_category(data.inventory, SurvivalItemDB.Category.WATER)
	var food := _has_category(data.inventory, SurvivalItemDB.Category.FOOD)
	var meds := _has_category(data.inventory, SurvivalItemDB.Category.MEDS)
	if needs.hydration < 55.0:
		if water:
			options.append(_opt("drink", "sed (%.0f)" % needs.hydration, (55.0 - needs.hydration) / 55.0 + 0.25, Vector3.ZERO, "", "beber"))
		else:
			options.append(_opt("seek_loot", "sed y sin agua: buscar recursos", (55.0 - needs.hydration) / 55.0 + 0.15, _nearest_loot_pos(npc), "", "agua"))
	if needs.nutrition < 50.0:
		if food:
			options.append(_opt("eat", "hambre (%.0f)" % needs.nutrition, (50.0 - needs.nutrition) / 50.0 + 0.2, Vector3.ZERO, "", "comer"))
		else:
			options.append(_opt("seek_loot", "hambre y sin comida: buscar recursos", (50.0 - needs.nutrition) / 50.0 + 0.1, _nearest_loot_pos(npc), "", "comida"))
	if needs.bleeding > 0.0 or needs.health < 55.0:
		if meds:
			options.append(_opt("heal", "herido (salud %.0f, sangrado %.0f)" % [needs.health, needs.bleeding], 0.5 + (1.0 - health_ratio) * 0.4, Vector3.ZERO, "", "curar"))
		else:
			options.append(_opt("seek_loot", "herido y sin medicinas", 0.35 + (1.0 - health_ratio) * 0.3, _nearest_loot_pos(npc), "", "medicinas"))
	if (needs.energy < 28.0 or needs.sleep < 25.0) and threat == null:
		options.append(_opt("rest", "cansancio (energía %.0f, sueño %.0f)" % [needs.energy, needs.sleep],
			0.45 + (30.0 - needs.energy) / 100.0, Vector3.ZERO, "", "descansar"))

	# --- Interacción social con lo que ha visto ---
	var other := _best_known_survivor(npc)
	if other != null:
		var rec := _relationship(npc, other)
		var d := data.agent.global_position.distance_to((other.agent as Node3D).global_position) if data.agent != null and other.agent != null else 30.0
		if float(rec.hostility) > 0.45 and float(pers.aggression) > 0.45:
			options.append(_opt("approach_survivor", "hostilidad con %s" % other.name, 0.5 + float(pers.aggression) * 0.3, Vector3.ZERO, other.id, "atacar"))
		elif float(rec.trust) > 0.45 and (needs.nutrition < 55.0 or needs.hydration < 55.0):
			options.append(_opt("approach_survivor", "confianza con %s y necesidad" % other.name, 0.4, Vector3.ZERO, other.id, "comerciar"))
		elif float(pers.greed) > 0.6 and float(rec.hostility) < 0.3 and d < 40.0:
			options.append(_opt("approach_survivor", "codicia: recursos de %s" % other.name, 0.35 + float(pers.greed) * 0.25, Vector3.ZERO, other.id, "robar"))
		elif float(pers.cooperation) > 0.55 and other.needs.health < 60.0:
			options.append(_opt("approach_survivor", "%s está herido: ayudar" % other.name, 0.3, Vector3.ZERO, other.id, "ayudar"))
		if data.ally_id == "" and float(rec.trust) > 0.6 and float(pers.cooperation) > 0.55:
			options.append(_opt("approach_survivor", "alianza con %s" % other.name, 0.32, Vector3.ZERO, other.id, "aliarse"))
		elif data.ally_id == other.id and float(rec.trust) < 0.25:
			options.append(_opt("approach_survivor", "romper con %s" % other.name, 0.3, Vector3.ZERO, other.id, "romper"))

	# --- Exploración / saqueo como base ---
	var loot_pos := _nearest_loot_pos(npc)
	if loot_pos != Vector3.ZERO:
		options.append(_opt("seek_loot", "recursos conocidos", 0.28, loot_pos, "", "saquear"))
	options.append(_opt("explore", "sin urgencias: explorar zona nueva", 0.22, _next_explore_pos(npc), "", "explorar"))

	# --- Elegir la mayor utilidad ---
	var best: Dictionary = options[0] if not options.is_empty() else _opt("explore", "sin opciones", 0.1, Vector3.ZERO, "", "explorar")
	for o in options:
		if float(o.score) > float(best.score):
			best = o
	return best


func _opt(kind: String, reason: String, score: float, target_pos: Vector3, target_id: String, intent: String) -> Dictionary:
	return {"kind": kind, "reason": reason, "score": score, "target_pos": target_pos, "target_id": target_id, "intent": intent}


func _nearest_mutant(npc) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for m in npc.known_mutants:
		if not is_instance_valid(m):
			continue
		var d: float = npc.data.agent.global_position.distance_to((m as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = m
	return best


func _nearest_loot_pos(npc) -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for p in npc.known_loot:
		if not is_instance_valid(p):
			continue
		var d: float = npc.data.agent.global_position.distance_to((p as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = (p as Node3D).global_position
	return best


func _best_known_survivor(npc) -> SurvivorData:
	var best: SurvivorData = null
	var best_d := INF
	for id in npc.known_survivors.keys():
		var other: SurvivorData = npc.ctx.survivors.get_data(String(id))
		if other == null or other == npc.data or not other.is_alive():
			continue
		if other.agent == null or not is_instance_valid(other.agent):
			continue
		var d: float = npc.data.agent.global_position.distance_to(other.agent.global_position)
		if d < best_d:
			best_d = d
			best = other
	return best


func _relationship(npc, other: SurvivorData) -> Dictionary:
	if npc.ctx == null or npc.ctx.relationships == null:
		return {"trust": 0.2, "hostility": 0.0}
	return npc.ctx.relationships.directed(npc.data.id, other.id)


func _has_category(inv: InventoryComponent, cat: int) -> bool:
	for id in inv.slots.keys():
		if int(SurvivalItemDB.get_item(String(id)).get("cat", -1)) == cat:
			return true
	return false


func _next_explore_pos(npc) -> Vector3:
	if npc.ctx == null or npc.ctx.nav == null:
		return Vector3.ZERO
	var current: String = npc.ctx.nav.sector_at(npc.data.agent.global_position)
	for cfg in SectorConfig.all():
		if String(cfg.id) != current and not npc.data.explored.has(String(cfg.id)):
			return cfg.center as Vector3
	return SectorConfig.center_of(current)
