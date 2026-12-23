## tests/test_etapa_20.gd — Experiencia de supervivencia estilo DayZ.
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_20.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
##
## Cobertura (numeración de la Fase 10 del encargo):
##  1-2  inicio desarmado del jugador y de todos los NPC humanos
##  3-4  combate cuerpo a cuerpo del jugador y de los NPC
##  5-6  loot contextual y recogida
##  7    E abre y cierra el inventario (escena real)
##  8-11 consumo, equipo, munición y accesorios
##  12   modelos GLB con animaciones
##  13   no rompe infección, traición ni supervivencia
##  14   rendimiento medido
extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		print("[FAIL] ", label)


func _run() -> void:
	await process_frame
	print("=== ETAPA 20 — Experiencia DayZ ===")
	_test_melee_unit()
	_test_loot_tables()
	await _test_match()
	await _test_inventory_key()
	print("RESULTADO ETAPA 20: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# Fase 2 (unitaria): combate cuerpo a cuerpo
# ---------------------------------------------------------------------------

func _test_melee_unit() -> void:
	var melee := MeleeCombat.new()
	var check := melee.can_start(MeleeCombat.Attack.QUICK)
	_check(bool(check.ok), "Cuerpo a cuerpo: se puede iniciar un golpe rápido")
	var stamina_before := melee.stamina
	_check(melee.start(MeleeCombat.Attack.QUICK, "objetivo"), "Cuerpo a cuerpo: ataque iniciado")
	_check(melee.stamina < stamina_before, "Cuerpo a cuerpo: el golpe consume stamina")
	_check(not melee.start(MeleeCombat.Attack.HEAVY, "otro"), "Cuerpo a cuerpo: no se encadenan ataques sin terminar")
	var impact := {}
	for i in range(30):
		impact = melee.tick(0.05)
		if bool(impact.impact):
			break
	_check(bool(impact.impact), "Cuerpo a cuerpo: hay una ventana de impacto real")
	# El daño depende de la distancia real, no se aplica a ciegas.
	var hit := melee.resolve_hit(1.2, false, false)
	_check(bool(hit.hit) and float(hit.damage) > 0.0, "Cuerpo a cuerpo: impacto dentro del alcance")
	var miss := melee.resolve_hit(4.0, false, false)
	_check(not bool(miss.hit) and float(miss.damage) == 0.0, "Cuerpo a cuerpo: sin daño fuera de alcance")
	var blocked := melee.resolve_hit(1.2, true, false)
	_check(bool(blocked.blocked) and float(blocked.damage) < float(hit.damage), "Cuerpo a cuerpo: el bloqueo reduce el daño")
	var dodged := melee.resolve_hit(1.2, false, true)
	_check(not bool(dodged.hit) and bool(dodged.dodged), "Cuerpo a cuerpo: la esquiva anula el golpe")
	# Aturdimiento: interrumpe y bloquea acciones.
	melee.start(MeleeCombat.Attack.HEAVY, "x")
	melee.take_hit(5.0, 0.8)
	_check(melee.is_stunned(), "Cuerpo a cuerpo: un golpe puede aturdir")
	_check(not bool(melee.can_start(MeleeCombat.Attack.QUICK).ok), "Cuerpo a cuerpo: aturdido no puede atacar")
	# Recuperación de stamina con el tiempo.
	var low := melee.stamina
	for i in range(200):
		melee.tick(0.05)
	_check(melee.stamina > low, "Cuerpo a cuerpo: la stamina se recupera")
	_check(melee.try_dodge(), "Cuerpo a cuerpo: se puede esquivar")
	_check(melee.try_block(true) and melee.blocking, "Cuerpo a cuerpo: se puede bloquear")


# ---------------------------------------------------------------------------
# Fase 3: loot contextual y escasez
# ---------------------------------------------------------------------------

func _test_loot_tables() -> void:
	var c := SurvivalItemDB.Category
	var hospital := SurvivalWorldGenerator.poi_pool("hospital")
	var armory := SurvivalWorldGenerator.poi_pool("armory")
	var houses := SurvivalWorldGenerator.poi_pool("houses")
	var hospital_weapons := 0
	for id in hospital:
		if int(SurvivalItemDB.get_item(String(id)).get("cat", -1)) == c.WEAPON:
			hospital_weapons += 1
	var house_weapons := 0
	for id in houses:
		if int(SurvivalItemDB.get_item(String(id)).get("cat", -1)) == c.WEAPON:
			house_weapons += 1
	var armory_weapons := 0
	for id in armory:
		if int(SurvivalItemDB.get_item(String(id)).get("cat", -1)) == c.WEAPON:
			armory_weapons += 1
	_check(hospital_weapons == 0, "Loot: el hospital no suelta armas")
	_check(house_weapons == 0, "Loot: las viviendas no sueltan armas")
	_check(armory_weapons > 0, "Loot: la armería sí suelta armas")
	# Las armas pesan menos que la comida en el sorteo (escasez).
	var gen := SurvivalWorldGenerator.new()
	_check(gen._loot_weight("rifle_survival") < gen._loot_weight("canned_food"),
		"Loot: las armas son más raras que la comida")


# ---------------------------------------------------------------------------
# Integración en una partida real
# ---------------------------------------------------------------------------

func _test_match() -> void:
	var game := SurvivalMatch.new()
	get_root().add_child(game)
	_check(game.start_match(30, 777), "Partida: se inicia")
	game.begin()
	for i in range(10):
		await physics_frame

	# 1-2. Nadie empieza armado (jugador ni NPC humanos).
	var armed: Array = []
	for s in game.survivors.all():
		var sd := s as SurvivorData
		if String(sd.inventory.equipped_weapon) != "":
			armed.append(sd.id)
		for id in sd.inventory.slots.keys():
			var cat := int(SurvivalItemDB.get_item(String(id)).get("cat", -1))
			if cat == SurvivalItemDB.Category.WEAPON or cat == SurvivalItemDB.Category.AMMO:
				armed.append("%s:%s" % [sd.id, id])
	_check(armed.is_empty(), "Inicio: ningún superviviente humano empieza con armas ni munición (%s)" % str(armed))
	_check(not game.player.weapon_system.is_armed(), "Inicio: el sistema FPS del jugador está desarmado")

	# 5-6. El loot existe en el mundo y se puede recoger.
	_check(game.loot.active_count() > 0, "Loot: recursos generados en el mundo (%d)" % game.loot.active_count())
	var pickup: SurvivalPickup = game.loot.nearest(game.player.global_position, 400.0, false)
	if pickup != null:
		var inv := game.player_data.inventory
		var ok := game.loot.collect(pickup, inv, game.player_data.id)
		_check(ok and not pickup.available, "Loot: el objeto recogido deja de estar disponible (sin duplicados)")
	else:
		_check(false, "Loot: hay un recogible cercano")

	# 3. Melee del jugador contra un mutante: fuera de alcance no hace daño.
	var mutant: MutantEntity = game.mutants.spawn_at(game.player.global_position + Vector3(5, 0, 0), "stalker")
	await physics_frame
	var health_before := mutant.health
	game.player_link.melee_attack(true)
	for i in range(20):
		game.player_link._tick_melee(0.05)
	_check(is_equal_approx(mutant.health, health_before), "Melee: fuera de alcance no hay daño")
	# Dentro de alcance sí golpea.
	mutant.global_position = game.player.global_position + Vector3(1.4, 0, 0)
	await physics_frame
	game.player_link.melee_attack(true)
	for i in range(20):
		game.player_link._tick_melee(0.05)
	_check(mutant.health < health_before, "Melee: el golpe dentro del alcance hace daño")

	# 4. Un NPC sin arma también puede combatir.
	var npc: SurvivorNPC = game.survivors.npc_nodes()[0]
	npc.global_position = game.player.global_position + Vector3(1.2, 0, 0)
	await physics_frame
	var hp_before := float(game.player_data.needs.health)
	npc.data.melee.stamina = MeleeCombat.MAX_STAMINA
	npc._do_social(game.player_data, "atacar")
	_check(float(game.player_data.needs.health) < hp_before, "Melee: un NPC desarmado hace daño cuerpo a cuerpo")
	_check(String(npc.data.inventory.equipped_weapon) == "", "Melee: el NPC sigue desarmado tras atacar")

	# 13. La infección y las relaciones siguen funcionando.
	game.infection.config.infection_chance = 1.0
	game.infection.register_mutant("mut_t20", "cadena:t20")
	var bite := game.infection.bite("mut_t20", String(npc.data.id))
	_check(bool(bite.infected), "Regresión: la infección por mordida sigue funcionando")
	game.relationships.adjust_with_reason(npc.data.id, String(game.player_data.id), {"hostility": 0.8, "trust": -0.5}, "agresión")
	_check(game.relationships.state_of(npc.data.id, String(game.player_data.id)) == RelationshipSystem.RelationState.HOSTILE,
		"Regresión: las relaciones con causa siguen funcionando")

	# 8-11. Consumo, equipo, munición y accesorios.
	var inv2 := game.player_data.inventory
	inv2.add("bandage", 1, "mapa")
	inv2.add("rifle_survival", 1, "mapa")
	inv2.add("ammo_rifle", 1, "mapa")
	inv2.add("scope_old", 1, "mapa")
	var r := game.inventory_action("usar", "bandage")
	_check(bool(r.ok), "Inventario: consumir un medicamento")
	r = game.inventory_action("equipar", "rifle_survival")
	_check(bool(r.ok) and inv2.equipped_weapon == "rifle_survival", "Inventario: equipar un arma")
	inv2.loaded_ammo["rifle_survival"] = 0
	r = game.inventory_action("recargar", "rifle_survival")
	_check(bool(r.ok), "Inventario: usar munición compatible")
	r = game.inventory_action("modificar", "scope_old")
	_check(bool(r.ok) and game.weapon_mods.mods_of("rifle_survival").has("scope"), "Inventario: instalar un accesorio")
	var removed := game.remove_mod_for_player("scope")
	_check(removed == "scope_old" and inv2.has("scope_old"), "Inventario: retirar un accesorio y recuperarlo")

	# 12. El modelo GLB del arma carga con su representación.
	var body: PlayerBody = game.player.body
	body.refresh_weapon_visual("rifle_survival")
	_check(body.weapon_visual.has_real_model(), "Armas: el GLB del arma se carga de verdad")
	var anim := _find_anim(body.weapon_visual)
	_check(anim != null and anim.get_animation_list().size() >= 1,
		"Armas: el GLB incluye animaciones de manipulación (%s)" % (str(anim.get_animation_list()) if anim != null else "sin AnimationPlayer"))

	# 14. Rendimiento medido.
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	print("[INFO] partida Etapa 20: %.2f ms/frame; %d NPC vivos, %d mutantes" % [
		ms, game.survivors.alive_count(), game.mutants.active_mutants().size()])
	_check(ms < 16.0, "Rendimiento: menos de 16 ms/frame (%.2f ms)" % ms)

	game.cleanup()
	game.queue_free()
	await process_frame


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim(c)
		if found != null:
			return found
	return null


# ---------------------------------------------------------------------------
# Fase 4: E abre y cierra el inventario en la escena real
# ---------------------------------------------------------------------------

func _test_inventory_key() -> void:
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame
	scene._on_start_requested(30)
	for i in range(40):
		await process_frame
	var game: SurvivalMatch = scene.game
	if game == null or game.player == null:
		_check(false, "E: hay partida y jugador")
		scene.queue_free()
		return
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = true
	game.player._unhandled_input(ev)
	await process_frame
	_check(scene.hud.current_panel() == "inventario", "E: abre el inventario interactivo")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "E: el ratón se libera para usar el panel")
	game.player._unhandled_input(ev)
	await process_frame
	_check(scene.hud.current_panel() == "", "E: cierra el inventario")
	if DisplayServer.get_name() == "headless":
		# En headless no hay ratón físico que capturar: se comprueba que el
		# panel se cerró y el jugador recupera el control lógico.
		_check(not game.player_link.is_panel_open(), "E: al cerrar se devuelve el control al jugador")
	else:
		_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "E: al cerrar se recupera el control de cámara")
	scene.queue_free()
	await process_frame
