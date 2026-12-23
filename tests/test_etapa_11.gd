## tests/test_etapa_11.gd — Pruebas de suministros, inventario y mejoras (Etapa 11).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_11.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

const PLAYER := preload("res://scripts/player.gd")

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
	print("=== ETAPA 11 — Pruebas de suministros, inventario y mejoras ===")
	_test_item_db()
	_test_inventario_limites()
	_test_mejoras()
	await _test_pickups()
	await _test_reaparicion()
	await _test_loot_manager()
	print("RESULTADO ETAPA 11: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_item_db() -> void:
	var kinds := {}
	for id in ItemDB.ids():
		var d := ItemDB.get_item(id)
		var ok := d.has("name") and d.has("kind") and d.has("color") and float(d.get("weight", 0.0)) > 0.0
		_check(ok, "ItemDB %s: tiene nombre, tipo, color y peso" % id)
		kinds[int(d.kind)] = true
	_check(kinds.size() >= 5, "ItemDB: cubre los tipos de objeto (salud, munición, granadas, caja, mejora)")
	_check(ItemDB.by_kind(ItemDB.Kind.HEALTH).size() >= 2, "ItemDB: hay botiquín pequeño y grande")
	_check(ItemDB.by_kind(ItemDB.Kind.AMMO).size() >= 4, "ItemDB: hay munición de fusil, Garand, subfusil y pistola")
	_check(ItemDB.get_item("no_existe").is_empty(), "ItemDB: id inexistente devuelve vacío")
	# El reparto ponderado solo devuelve objetos válidos y llega a todos.
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var seen := {}
	for i in range(3000):
		var id := ItemDB.roll(rng)
		seen[id] = true
	_check(seen.size() == ItemDB.ids().size(), "ItemDB: el reparto ponderado alcanza todos los objetos (%d/%d)" % [seen.size(), ItemDB.ids().size()])


func _test_inventario_limites() -> void:
	var inv := Inventory.new()
	for i in range(10):
		inv.add_medkit()
	_check(inv.medkits == Inventory.MAX_MEDKITS, "Inventario: los botiquines no pasan del máximo (%d)" % Inventory.MAX_MEDKITS)
	_check(inv.use_medkit() and inv.medkits == Inventory.MAX_MEDKITS - 1, "Inventario: se puede gastar un botiquín")
	for i in range(10):
		inv.add_upgrade("recoil")
	_check(inv.upgrades.level("recoil") == 3, "Inventario: las mejoras respetan su nivel máximo")
	_check(not inv.add_upgrade("recoil"), "Inventario: una mejora al máximo no sube más")
	_check(inv.has_upgrade("recoil"), "Inventario: la mejora queda registrada")


func _test_mejoras() -> void:
	var stats := WeaponStats.new()
	_check(is_equal_approx(stats.recoil_multiplier(), 1.0), "Mejoras: sin mejoras el multiplicador es 1")
	stats.add("recoil")
	stats.add("recoil")
	_check(stats.recoil_multiplier() < 0.8, "Mejoras: el retroceso baja al acumular niveles")
	stats.add("accuracy")
	_check(stats.spread_multiplier() < 1.0, "Mejoras: la precisión reduce la dispersión")
	stats.add("reload")
	_check(stats.reload_multiplier() < 1.0, "Mejoras: la recarga se acorta")
	stats.add("mag")
	_check(stats.mag_bonus("kar98k") == 2, "Mejoras: el cargador ampliado suma capacidad")
	_check(stats.mag_bonus("grenade") == 0, "Mejoras: la granada nunca recibe bonus de cargador")
	_check(not stats.add("desconocida"), "Mejoras: una mejora inexistente se rechaza")


func _test_pickups() -> void:
	var p = PLAYER.new()
	get_root().add_child(p)
	await process_frame

	# Salud: a tope se rechaza; herido cura sin pasar del máximo.
	p.health = p.max_health
	var full := Pickup.new()
	full.setup("medkit_small")
	get_root().add_child(full)
	p.register_pickup(full)
	_check(not p.try_interact(), "Botiquín: no se recoge con la salud completa")
	_check(full.available, "Botiquín: sigue en el suelo si no se recoge")

	p.health = 40
	p.health_changed.emit(p.health)
	_check(p.try_interact(), "Botiquín: se recoge estando herido")
	_check(p.health == 65, "Botiquín: cura exactamente la cantidad del objeto (%d)" % p.health)
	_check(not full.available, "Botiquín: el objeto desaparece al recogerse")

	p.health = p.max_health - 5
	var big := Pickup.new()
	big.setup("medkit_large")
	get_root().add_child(big)
	p.register_pickup(big)
	p.try_interact()
	_check(p.health == p.max_health, "Botiquín grande: la salud nunca supera el máximo")

	# Munición: respeta el tope de reserva.
	var ws: WeaponSystem = p.weapon_system
	var added := ws.add_reserve("kar98k", 9999)
	_check(added > 0 and ws.get_reserve() <= int(WeaponSystem.WEAPON_CONFIG["kar98k"].reserve) * WeaponSystem.RESERVE_CAP_MULT,
		"Munición: la reserva queda topada (%d)" % ws.get_reserve())
	_check(ws.add_reserve("kar98k", 10) == 0, "Munición: con la reserva llena no se añade nada")

	# Granadas: respeta MAX_GRENADES.
	ws.add_grenade_ammo(999)
	_check(ws.get_grenade_count() == WeaponSystem.MAX_GRENADES, "Granadas: tope máximo respetado (%d)" % ws.get_grenade_count())
	_check(ws.add_grenade_ammo(2) == 0, "Granadas: con el tope lleno no se añaden")

	# Mejora aplicada al arma real.
	var base_mag := ws.get_mag_capacity("kar98k")
	var base_spread := ws.get_spread_radians()
	var up := Pickup.new()
	up.setup("upgrade_mag")
	get_root().add_child(up)
	p.register_pickup(up)
	_check(p.try_interact(), "Mejora: se recoge del suelo")
	_check(ws.get_mag_capacity("kar98k") == base_mag + 2, "Mejora: el cargador efectivo crece en el arma")
	var acc := Pickup.new()
	acc.setup("upgrade_accuracy")
	get_root().add_child(acc)
	p.register_pickup(acc)
	p.try_interact()
	_check(ws.get_spread_radians() < base_spread, "Mejora: la dispersión efectiva del arma baja")
	_check(p.inventory.upgrades.level("accuracy") == 1, "Mejora: queda registrada en el inventario")

	p.queue_free()
	await process_frame


func _test_reaparicion() -> void:
	var pk := Pickup.new()
	pk.setup("ammo_rifle")
	pk.respawn_time = 0.2
	get_root().add_child(pk)
	pk.consume()
	_check(not pk.available and not pk.visible, "Reaparición: al recogerse queda oculto")
	await create_timer(0.45).timeout
	_check(pk.available and pk.visible, "Reaparición: vuelve tras su tiempo")
	pk.queue_free()
	await process_frame


func _test_loot_manager() -> void:
	var host := Node3D.new()  # contenedor en el origen, como el mundo real
	get_root().add_child(host)
	var dummy := Node3D.new()
	dummy.position = Vector3(0, 0, 50)  # lejos de los puntos de suministro del pueblo
	get_root().add_child(dummy)
	var sm := SectorManager.new()
	get_root().add_child(sm)
	sm.process_mode = Node.PROCESS_MODE_DISABLED
	sm.setup(dummy)
	sm.update_sectors(dummy.global_position)
	_check(sm.is_built("pueblo") and sm.is_active("pueblo"), "Loot: el sector del pueblo está activo")

	var loot := LootManager.new()
	get_root().add_child(loot)
	loot.process_mode = Node.PROCESS_MODE_DISABLED  # refresco manual y determinista
	loot.setup(host, sm, dummy)
	loot.rng.seed = 7
	loot.refresh()
	_check(loot.active_count() > 0, "Loot: genera suministros en puntos del sector (%d)" % loot.active_count())

	var points := sm.get_loot_points("pueblo")
	var all_at_points := true
	for obj in loot.active.values():
		var found := false
		for q in points:
			if (obj as Node3D).global_position.distance_to(q) < 0.01:
				found = true
		if not found:
			all_at_points = false
	_check(all_at_points, "Loot: cada objeto está exactamente en un punto del sector")

	# Sin superposición: no se puede crear otro encima.
	var existing: Node3D = loot.active.values()[0]
	_check(loot.spawn_item(existing.global_position, "prueba:dup") == null, "Loot: no apila objetos en el mismo sitio")

	# Tope de objetos activos.
	var i := 0
	while loot.active_count() < LootManager.MAX_ACTIVE and i < 100:
		loot.spawn_item(Vector3(-200.0 + float(i) * 5.0, 0, 0), "prueba:%d" % i)
		i += 1
	_check(loot.active_count() == LootManager.MAX_ACTIVE, "Loot: respeta el máximo de objetos activos")
	_check(loot.spawn_item(Vector3(400, 0, 400), "prueba:extra") == null, "Loot: con el tope lleno no genera más")

	# No genera delante del jugador: jugador sobre un punto → ese punto se omite.
	loot.clear_all()
	dummy.position = points[0]
	dummy.force_update_transform()
	loot.rng.seed = 7
	loot.refresh()
	var near := false
	for obj in loot.active.values():
		if (obj as Node3D).global_position.distance_to(dummy.global_position) < LootManager.MIN_PLAYER_DISTANCE:
			near = true
	_check(not near, "Loot: nunca genera suministros delante del jugador")

	# Descarga del sector: sus objetos se liberan.
	sm.unload("pueblo")
	loot.refresh()
	await process_frame
	_check(loot.active_count() == 0, "Loot: al descargar el sector se liberan sus objetos")

	loot.queue_free()
	sm.queue_free()
	host.queue_free()
	dummy.queue_free()
	await process_frame
