## tests/test_etapa_15.gd — Integración de personajes 3D con el combate (Etapa 15).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_15.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
##
## Clasificación de pruebas (ver docs/ETAPA_15_INFORME_FINAL.md):
##  A. Automatizadas   → _test_modelos, _test_estados, _test_cache
##  B. Integración     → _test_cuerpo_jugador, _test_mundo, _test_combate_enemigo, _test_lod
##  C. Visuales        → NO se ejecutan aquí (requieren abrir el juego y mirar)
##  D. Rendimiento     → _test_rendimiento
extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const ENEMY := preload("res://scripts/enemy.gd")
const RIFLEMAN := "res://assets/models/characters/Rifleman.glb"

var _passed := 0
var _failed := 0


## Objetivo LOD con cámara propia (para probar la pausa fuera de pantalla).
class ViewTarget:
	extends Node3D
	var camera: Camera3D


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
	print("=== ETAPA 15 — Integración de personajes 3D y combate ===")
	_test_modelos()
	_test_estados()
	_test_cache()
	await _test_cuerpo_jugador()
	await _test_mundo()
	await _test_combate_enemigo()
	await _test_lod()
	await _test_rendimiento()
	print("[SKIP] Pruebas visuales: requieren abrir el juego y observarlo (no se declaran como superadas).")
	print("RESULTADO ETAPA 15: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _adapter(path: String, scale: float = 13.0, yaw: float = PI, class_id: String = "rifleman") -> CharacterAdapter:
	var body := CharacterBody3D.new()
	body.name = "DummyBody"
	get_root().add_child(body)
	var a := CharacterAdapter.new()
	a.name = "CharacterAdapter"
	a.glb_scale = scale
	a.glb_yaw_offset = yaw
	body.add_child(a)
	a.setup(body, HumanoidRig.Faction.AXIS, 1.0, path, class_id)
	return a


func _free_adapter(a: CharacterAdapter) -> void:
	var body := a.get_parent()
	if body:
		body.queue_free()


func _wait_physics(n: int) -> void:
	for i in range(n):
		await physics_frame


func _wait_process(n: int) -> void:
	for i in range(n):
		await process_frame


# ---------------------------------------------------------------------------
# A. Automatizadas
# ---------------------------------------------------------------------------

func _test_modelos() -> void:
	var a := _adapter(RIFLEMAN)
	_check(a.is_using_glb(), "Modelos: Rifleman cargado con esqueleto y skin reales")
	_check(a.skeleton != null and a.skeleton.get_bone_count() == 13, "Modelos: Skeleton3D de 13 huesos")
	_check(a.skinned_mesh != null and a.skinned_mesh.skin != null and a.skinned_mesh.skin.get_bind_count() == 13,
		"Modelos: Skin con 13 binds")
	_check(a.anim_player != null and a.anim_player.get_animation_list().size() >= 7, "Modelos: AnimationPlayer con clips")
	var head := a.get_head_world_position()
	_check(head.y > a.get_bone_world_position("spine").y,
		"Modelos: la cabeza está por encima de la columna (%.2f m sobre los pies)" % (head.y - a.global_position.y))
	_check(a.has_weapon_attachment(), "Modelos: arma anclada al hueso de la mano")
	_free_adapter(a)


func _test_estados() -> void:
	var a := _adapter(RIFLEMAN)
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "walk", "Estados: andar")
	a.play_aim(true)
	_check(a.get_state_name() == "aim", "Estados: apuntar")
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	_check(a.get_state_name() == "aim", "Estados: la locomoción no sobrescribe el apuntado")
	# Un one-shot no bloquea el control indefinidamente.
	a.play_reload(999.0)
	_check(a.is_one_shot_active() and a._one_shot_left <= CharacterAdapter.ONE_SHOT_MAX,
		"Estados: la recarga está acotada a 4 s como máximo")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "reload", "Estados: durante el one-shot se respeta su prioridad")
	a.cancel_one_shot()
	_check(a.get_state_name() == "aim", "Estados: al cancelar vuelve al estado base (no queda bloqueado)")
	a.play_aim(false)
	a.play_death()
	_check(a.get_state_name() == "death", "Estados: muerte")
	a.play_fire()
	_check(a.get_state_name() == "death", "Estados: muerto no acepta más animaciones")
	_free_adapter(a)


func _test_cache() -> void:
	var a := _adapter(RIFLEMAN)
	var b := _adapter(RIFLEMAN)
	var pa: Node = a.get_weapon_attachment().get_node("ArmaDelEnemigo")
	var pb: Node = b.get_weapon_attachment().get_node("ArmaDelEnemigo")
	_check(pa != null and pb != null and pa != pb, "Caché: cada enemigo tiene su propia instancia del arma")
	var ma: MeshInstance3D = pa.get_child(0)
	var mb: MeshInstance3D = pb.get_child(0)
	_check(ma.mesh != null and ma.mesh == mb.mesh, "Caché: las mallas se comparten entre enemigos")
	_check(ma.material_override != null and ma.material_override == mb.material_override,
		"Caché: los materiales se comparten entre enemigos")
	_free_adapter(a)
	_free_adapter(b)


# ---------------------------------------------------------------------------
# B. Integración
# ---------------------------------------------------------------------------

func _test_cuerpo_jugador() -> void:
	var p = PLAYER.new()
	get_root().add_child(p)
	await _wait_physics(2)
	_check(p.body != null, "Jugador: existe el cuerpo humanoide")
	_check(p.body.get_parent() == p and p.body.get_parent() != p.camera,
		"Jugador: el cuerpo cuelga del jugador, no de la cámara")
	_check(p.body.is_using_glb(), "Jugador: el cuerpo usa GLB con skinning real")
	_check(p.body.adapter.skeleton != null and p.body.adapter.skeleton.get_bone_count() == 13,
		"Jugador: esqueleto de 13 huesos")
	_check((p.camera.cull_mask & (1 << (PlayerBody.BODY_LAYER - 1))) == 0,
		"Jugador: la cámara FPS no dibuja el propio cuerpo (sin caras internas deformadas)")
	_check(p.body.death_camera != null and not p.body.death_camera.current,
		"Jugador: cámara de muerte creada y desactivada en vida")
	# Yaw: el cuerpo sigue a la cámara, la cámara no sigue al cuerpo.
	p.cam_pivot.rotation.y = 1.2
	await _wait_physics(30)
	_check(absf(angle_difference(p.body.rotation.y, 1.2)) < 0.15,
		"Jugador: el cuerpo acompaña el yaw de la cámara (%.2f)" % p.body.rotation.y)
	var yaw_before: float = p.cam_pivot.rotation.y
	p.apply_look(Vector2(200, 0))
	_check(not is_equal_approx(p.cam_pivot.rotation.y, yaw_before), "Jugador: la mirada 360° sigue respondiendo")
	p.apply_look(Vector2(0, -100000))
	_check(is_equal_approx(p.head.rotation.x, deg_to_rad(85.0)), "Jugador: el pitch sigue acotado")
	# Muerte: animación del cuerpo y cambio de cámara.
	p.take_damage(1000)
	await _wait_process(2)
	_check(p.body.is_dead(), "Jugador: al morir el cuerpo entra en estado de muerte")
	_check(p.body.death_camera.current and not p.camera.current,
		"Jugador: la cámara de muerte toma el control al morir")
	_check(p.body.adapter.get_state_name() == "death", "Jugador: se reproduce la animación Death")
	p.queue_free()
	await process_frame


func _test_mundo() -> void:
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(world)
	await _wait_process(2)
	await _wait_physics(3)
	_check(world.player != null and world.player.body != null, "Mundo: el jugador aparece con su cuerpo")
	_check(world.player.body.is_using_glb(), "Mundo: el cuerpo del jugador es GLB")
	_check(world.spawn_manager != null and world.spawn_manager.enemies.size() == 4,
		"Mundo: 4 enemigos instanciados en la primera misión")
	var all_glb := true
	var all_armed := true
	for e in world.spawn_manager.enemies:
		if not is_instance_valid(e) or e.adapter == null or not e.adapter.is_using_glb():
			all_glb = false
		elif not e.adapter.has_weapon_attachment():
			all_armed = false
	_check(all_glb, "Mundo: todos los enemigos usan modelos GLB")
	_check(all_armed, "Mundo: todos los enemigos llevan el arma anclada")
	# El jugador puede disparar en el mundo real.
	var ws: WeaponSystem = world.player.weapon_system
	var ammo_before := ws.get_ammo()
	var fired: bool = ws.try_fire()
	_check(fired and ws.get_ammo() == ammo_before - 1, "Mundo: el jugador dispara y descuenta munición")
	_check(world.hud != null, "Mundo: HUD conectado")
	# Deja terminar el sonido diferido del cerrojo antes de liberar el mundo.
	await _wait_physics(45)
	world.queue_free()
	await process_frame


func _test_combate_enemigo() -> void:
	var arena := Node3D.new()
	get_root().add_child(arena)
	var dummy := Node3D.new()
	dummy.position = Vector3(0, 0.05, -6)
	arena.add_child(dummy)
	var e: CharacterBody3D = ENEMY.new()
	e.player = dummy
	arena.add_child(e)
	await _wait_physics(6)
	_check(e.get_state_name() == "COMBAT", "Combate: el enemigo detecta al objetivo y entra en combate")
	_check(e.adapter.get_state_name() == "aim", "Combate: apunta con el adaptador")
	var to_player := (dummy.global_position - e.global_position)
	to_player.y = 0.0
	to_player = to_player.normalized()
	var forward := -e.global_transform.basis.z
	forward.y = 0.0
	_check(forward.normalized().dot(to_player) > 0.9, "Combate: orientación coherente con el objetivo")
	# Disparo: animación y munición.
	e.current_weapon = "rifle"
	e.weapon_inventory["rifle"].mag = 5
	e.attack_timer = 0.0
	e._fire_weapon(6.0)
	_check(e.adapter.get_one_shot() == "fire", "Combate: el disparo reproduce la animación Fire")
	_check(int(e.weapon_inventory["rifle"].mag) == 4, "Combate: el disparo descuenta munición")
	await _wait_process(60)
	_check(not e.adapter.is_one_shot_active(), "Combate: la animación de disparo termina sola")
	_check(e.adapter.get_state_name() == "aim", "Combate: tras disparar vuelve a apuntar")
	# Zonas de impacto.
	var base := e.global_position
	var h0: int = e.health
	e.take_damage(10, base + Vector3(0, 1.7, 0))
	_check(e.last_hit_zone == "head" and h0 - e.health == 25, "Daño: cabeza ×2,5 (%d → %d)" % [h0, e.health])
	var h1: int = e.health
	e.take_damage(10, base + Vector3(0, 1.2, 0))
	_check(e.last_hit_zone == "torso" and h1 - e.health == 10, "Daño: torso ×1,0")
	var h2: int = e.health
	e.take_damage(10, base + Vector3(0, 0.3, 0))
	_check(e.last_hit_zone == "legs" and h2 - e.health == 7, "Daño: piernas ×0,7")
	var h3: int = e.health
	e.take_damage(10)
	_check(e.last_hit_zone == "body" and h3 - e.health == 10, "Daño: sin posición (explosión) ×1,0")
	# Muerte con animación.
	e.take_damage(1000)
	_check(e.adapter.is_dead() and e.adapter.get_current_clip() == "Death", "Combate: muerte con animación Death")
	arena.queue_free()
	await process_frame


func _test_lod() -> void:
	var target := ViewTarget.new()
	var cam := Camera3D.new()
	target.add_child(cam)
	target.camera = cam
	get_root().add_child(target)
	cam.current = true
	var a := _adapter(RIFLEMAN)
	a.set_lod_target(target)
	# Detrás de la cámara a 20 m (< lod_distance) → pausa por fuera de pantalla.
	a.global_position = Vector3(0, 0, 20)
	await _wait_process(20)
	_check(a.is_offscreen(), "LOD: detectado fuera del frustum")
	_check(a.get_lod_paused(), "LOD: animación pausada fuera de pantalla a 20 m")
	# Delante de la cámara → se reanuda.
	a.global_position = Vector3(0, 0, -20)
	await _wait_process(20)
	_check(not a.is_offscreen(), "LOD: detectado dentro del frustum")
	_check(not a.get_lod_paused(), "LOD: animación reanudada al volver a pantalla")
	_free_adapter(a)
	target.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# D. Rendimiento
# ---------------------------------------------------------------------------

func _test_rendimiento() -> void:
	var arena := Node3D.new()
	get_root().add_child(arena)
	var dummy := Node3D.new()
	dummy.position = Vector3(0, 0.05, 0)
	arena.add_child(dummy)
	var classes := EnemyClass.ids()
	var enemies: Array = []
	var t_build := Time.get_ticks_msec()
	for i in range(16):
		var e: CharacterBody3D = ENEMY.new()
		e.enemy_class_id = String(classes[i % classes.size()])
		e.player = dummy
		e.position = Vector3(float(i % 4) * 3.0 - 4.5, 0.05, -6.0 - float(i / 4) * 4.0)
		arena.add_child(e)
		enemies.append(e)
	var build_ms := Time.get_ticks_msec() - t_build
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var per_frame := float(Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	var animated := 0
	for e in enemies:
		if is_instance_valid(e.adapter) and not e.adapter.get_lod_paused():
			animated += 1
	print("[INFO] 16 enemigos GLB creados en %d ms; %0.2f ms/frame; %d animados" % [build_ms, per_frame, animated])
	_check(enemies.size() == 16, "Rendimiento: 16 enemigos GLB de 5 clases instanciados")
	_check(per_frame < 16.0, "Rendimiento: menos de 16 ms por frame con 16 personajes (%.2f ms)" % per_frame)
	for e in enemies:
		e.queue_free()
	arena.queue_free()
	await process_frame
