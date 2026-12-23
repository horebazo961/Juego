## tests/test_etapa_12.gd — Pruebas de la IA táctica avanzada (Etapa 12).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_12.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

const ENEMY := preload("res://scripts/enemy.gd")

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
	print("=== ETAPA 12 — Pruebas de IA táctica ===")
	_test_clases()
	_test_armamento()
	await _test_recarga()
	await _test_percepcion()
	await _test_cobertura()
	_test_escuadron()
	_test_precision()
	await _test_rendimiento()
	print("RESULTADO ETAPA 12: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


## Arena mínima: suelo y jugador de pruebas.
func _arena(player_pos: Vector3 = Vector3(0, 0.05, 10)) -> Dictionary:
	var arena := Node3D.new()
	get_root().add_child(arena)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 0.2, 80)
	col.shape = box
	floor_body.position = Vector3(0, -0.1, 0)
	floor_body.add_child(col)
	arena.add_child(floor_body)
	var dummy := Node3D.new()
	dummy.position = player_pos
	arena.add_child(dummy)
	return {"arena": arena, "player": dummy}


func _enemy(arena: Node3D, pos: Vector3, player: Node3D, class_id: String = "rifleman") -> CharacterBody3D:
	var e: CharacterBody3D = ENEMY.new()
	e.enemy_class_id = class_id
	e.player = player
	e.position = pos
	arena.add_child(e)
	return e


func _test_clases() -> void:
	_check(EnemyClass.ids().size() == 5, "Clases: existen las cinco clases")
	var ranges := {}
	for id in EnemyClass.ids():
		var p := EnemyClass.get_profile(String(id))
		_check(p.health > 0 and p.speed > 0.0 and not p.weapons.is_empty(),
			"Clase %s: salud, velocidad y armas definidas" % id)
		ranges[p.preferred_range] = true
	_check(ranges.size() == 5, "Clases: cada clase tiene una distancia preferida distinta")
	_check(EnemyClass.get_profile("machine_gunner").health > EnemyClass.get_profile("marksman").health,
		"Clases: la ametralladora aguanta más que el tirador")
	_check(EnemyClass.get_profile("marksman").preferred_range > EnemyClass.get_profile("assault").preferred_range,
		"Clases: el tirador prefiere más distancia que el asalto")
	var unknown := EnemyClass.get_profile("no_existe")
	_check(unknown.id == "rifleman", "Clases: un id desconocido cae a rifleman")


func _test_armamento() -> void:
	var ctx := _arena()
	var e := _enemy(ctx.arena, Vector3.ZERO, ctx.player, "rifleman")
	_check(e.weapon_inventory.has("rifle") and e.weapon_inventory.has("pistol"), "Armamento: el rifleman lleva fusil y pistola")
	_check(int(e.weapon_inventory["rifle"].mag) == 5 and int(e.weapon_inventory["rifle"].reserve) == 20, "Armamento: munición inicial del fusil")
	# Selección por distancia.
	_check(e.choose_weapon_for_distance(30.0) == "rifle", "Armamento: a 30 m usa el fusil")
	_check(e.choose_weapon_for_distance(3.0) == "pistol", "Armamento: a 3 m cambia a la pistola")
	# Un arma sin munición no se elige.
	e.weapon_inventory["pistol"].mag = 0
	e.weapon_inventory["pistol"].reserve = 0
	_check(e.choose_weapon_for_distance(3.0) == "rifle", "Armamento: sin munición no elige la pistola")
	e.queue_free()
	ctx.arena.queue_free()


func _test_recarga() -> void:
	var ctx := _arena(Vector3(0, 0.05, 8))
	var e := _enemy(ctx.arena, Vector3.ZERO, ctx.player, "rifleman")
	await physics_frame
	e.current_weapon = "rifle"
	e.weapon_inventory["rifle"].mag = 1
	e.attack_timer = 0.0
	e._fire_weapon(10.0)
	_check(int(e.weapon_inventory["rifle"].mag) == 0, "Recarga: el disparo consume munición")
	_check(e.is_reloading(), "Recarga: al vaciar el cargador pasa a recargar")
	var reserve_before := int(e.weapon_inventory["rifle"].reserve)
	await create_timer(2.7).timeout
	_check(int(e.weapon_inventory["rifle"].mag) == 5, "Recarga: rellena el cargador desde la reserva")
	_check(int(e.weapon_inventory["rifle"].reserve) == reserve_before - 5, "Recarga: descuenta la reserva")
	# Sin reserva: cambia de arma o se retira, nunca queda inmóvil recargando para siempre.
	e.weapon_inventory["rifle"].mag = 0
	e.weapon_inventory["rifle"].reserve = 0
	e.weapon_inventory["pistol"].mag = 0
	e.weapon_inventory["pistol"].reserve = 0
	e.state = e.State.RELOAD
	e._reload_left = 0.0
	# Dos frames: `physics_frame` se emite ANTES de _physics_process.
	await physics_frame
	await physics_frame
	_check(e.get_state_name() == "RETREAT" or e.get_state_name() == "INVESTIGATE" or e.get_state_name() == "COMBAT",
		"Recarga: sin munición sale del estado de recarga (%s)" % e.get_state_name())
	e.queue_free()
	ctx.arena.queue_free()
	await process_frame


func _test_percepcion() -> void:
	var ctx := _arena(Vector3(0, 0.05, 20))
	var e := _enemy(ctx.arena, Vector3.ZERO, ctx.player, "rifleman")
	await physics_frame
	# A 20 m por la espalda: fuera del FOV → no detecta.
	for i in range(6):
		await physics_frame
	_check(e.get_state_name() != "COMBAT", "Percepción: no ve al jugador a 20 m por la espalda (FOV)")
	_check(not e.has_last_known, "Percepción: no conoce una posición que no ha visto")
	# Delante: sí lo ve.
	ctx.player.position = Vector3(0, 0.05, -20)
	ctx.player.force_update_transform()
	for i in range(6):
		await physics_frame
	_check(e.get_state_name() == "COMBAT", "Percepción: ve al jugador a 20 m de frente")
	_check(e.has_last_known, "Percepción: guarda la última posición conocida")
	# Pared en medio: pierde el contacto y pasa a investigar la última posición.
	var wall := StaticBody3D.new()
	var wc := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(12, 5, 0.6)
	wc.shape = wb
	wall.add_child(wc)
	wall.position = Vector3(0, 2.5, -3.0)
	ctx.arena.add_child(wall)
	var remembered: Vector3 = e.last_known_position
	for i in range(200):
		await physics_frame
	_check(not e._sees_player(), "Percepción: la pared bloquea la línea de visión")
	_check(e.get_state_name() == "INVESTIGATE" or e.get_state_name() == "PATROL",
		"Percepción: al perder el contacto investiga (%s)" % e.get_state_name())
	_check(e.last_known_position.distance_to(remembered) < 6.0, "Percepción: recuerda la última posición vista")
	# Un disparo oído hace investigar aunque no vea.
	e.state = e.State.PATROL
	e.hear_gunshot(Vector3(8, 0, 0))
	_check(e.get_state_name() == "INVESTIGATE" and e.last_known_position == Vector3(8, 0, 0),
		"Percepción: reacciona a un disparo oído")
	e.queue_free()
	ctx.arena.queue_free()
	await process_frame


func _test_cobertura() -> void:
	var ctx := _arena(Vector3(0, 0.05, 12))
	var e := _enemy(ctx.arena, Vector3.ZERO, ctx.player, "rifleman")
	await physics_frame
	# Pared grande entre enemigo y jugador.
	var wall := StaticBody3D.new()
	var wc := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(10, 4, 1.0)
	wc.shape = wb
	wall.add_child(wc)
	wall.position = Vector3(0, 2.0, 6.0)
	ctx.arena.add_child(wall)
	e.last_known_position = ctx.player.global_position
	e.has_last_known = true
	await physics_frame
	var cover: Vector3 = e.find_cover_position()
	_check(cover != Vector3.ZERO, "Cobertura: encuentra una posición de cobertura")
	_check(cover.distance_to(e.global_position) <= 5.5, "Cobertura: está cerca del enemigo")
	_check(not e.test_move(e.global_transform, cover - e.global_position), "Cobertura: la posición es alcanzable")
	e.queue_free()
	ctx.arena.queue_free()
	await process_frame


func _test_escuadron() -> void:
	var coord := SquadCoordinator.new()
	get_root().add_child(coord)
	var ctx := _arena()
	var enemies: Array = []
	for i in range(3):
		var e := _enemy(ctx.arena, Vector3(float(i) * 3.0, 0, -6.0), ctx.player, "rifleman")
		e.attach_squad(coord)
		enemies.append(e)
	await physics_frame
	_check(coord.member_count() == 3, "Escuadrón: registra a sus tres miembros")
	coord.report_contact(Vector3(4, 0, 4), enemies[0])
	var shared := 0
	for e in enemies:
		if e.has_last_known:
			shared += 1
	_check(shared == 3, "Escuadrón: comparte el contacto con todos (%d/3)" % shared)
	var roles := {}
	for i in range(6):
		roles[coord.request_role()] = true
	_check(roles.size() == 3, "Escuadrón: reparte las tres funciones de forma rotatoria")
	var victim: Node = enemies[0]
	coord.on_member_lost(victim)
	_check(coord.member_count() == 2, "Escuadrón: da de baja al compañero caído")
	var reacted := 0
	for e in enemies.slice(1):
		if e.get_state_name() == "INVESTIGATE":
			reacted += 1
	_check(reacted == 2, "Escuadrón: los compañeros investigan la baja")
	coord.queue_free()
	ctx.arena.queue_free()
	await process_frame


func _test_precision() -> void:
	var ctx := _arena()
	var e := _enemy(ctx.arena, Vector3.ZERO, ctx.player, "rifleman")
	e.current_weapon = "rifle"
	e._aim_time = 0.0
	var near: float = e.get_accuracy_chance(5.0)
	var far: float = e.get_accuracy_chance(40.0)
	_check(near > far, "Precisión: acierta más cerca que lejos (%.2f > %.2f)" % [near, far])
	_check(near <= 0.92 and far >= 0.05, "Precisión: siempre dentro de [0.05, 0.92]")
	e._aim_time = 1.2
	var aimed: float = e.get_accuracy_chance(20.0)
	e._aim_time = 0.0
	var snap: float = e.get_accuracy_chance(20.0)
	_check(aimed > snap, "Precisión: apuntar con tiempo mejora la puntería (%.2f > %.2f)" % [aimed, snap])
	e.velocity = Vector3(4, 0, 0)
	var moving: float = e.get_accuracy_chance(20.0)
	e.velocity = Vector3.ZERO
	var still: float = e.get_accuracy_chance(20.0)
	_check(still > moving, "Precisión: en movimiento acierta menos (%.2f < %.2f)" % [moving, still])
	e.queue_free()
	ctx.arena.queue_free()


func _test_rendimiento() -> void:
	var ctx := _arena(Vector3(0, 0.05, 0))
	var classes := EnemyClass.ids()
	var enemies: Array = []
	var t_build := Time.get_ticks_msec()
	for i in range(8):
		enemies.append(_enemy(ctx.arena, Vector3(float(i % 4) * 3.0 - 4.5, 0, -6.0 - float(i / 4) * 4.0), ctx.player, String(classes[i % classes.size()])))
	var build_ms := Time.get_ticks_msec() - t_build
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var total_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var per_frame := total_ms / 120.0
	print("[INFO] 8 enemigos creados en %d ms; %0.2f ms por frame de simulación (120 frames)" % [build_ms, per_frame])
	_check(enemies.size() == 8, "Rendimiento: 8 enemigos de clases distintas instanciados")
	_check(per_frame < 16.0, "Rendimiento: menos de 16 ms por frame con 8 enemigos (%.2f ms)" % per_frame)
	for e in enemies:
		e.queue_free()
	ctx.arena.queue_free()
	await process_frame
