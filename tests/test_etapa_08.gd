## tests/test_etapa_08.gd — Pruebas automáticas de Etapa 08.1 dentro de Godot 4.8.
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_08.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

const VALID_GLB := "res://assets/models/characters/Rifleman.glb"
const FIXTURES := "res://tests/fixtures/"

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


func _create_adapter(glb_path: String, scale: float = 1.0, yaw: float = 0.0, faction: int = HumanoidRig.Faction.AXIS) -> CharacterAdapter:
	var body := CharacterBody3D.new()
	body.name = "DummyBody"
	get_root().add_child(body)
	var adapter := CharacterAdapter.new()
	adapter.name = "CharacterAdapter"
	adapter.glb_scale = scale
	adapter.glb_yaw_offset = yaw
	body.add_child(adapter)
	adapter.setup(body, faction, 1.0, glb_path)
	return adapter


func _free_adapter(adapter: CharacterAdapter) -> void:
	var body := adapter.get_parent()
	if body:
		body.queue_free()


func _run() -> void:
	await process_frame
	print("=== ETAPA 08.1 — Pruebas CharacterAdapter / Enemy / Integración ===")

	_test_sin_glb()
	_test_glb_valido()
	_test_glbs_invalidos()
	_test_glb_con_todos_los_clips()
	_test_locomocion()
	_test_apuntado()
	await _test_clips_faltantes()
	await _test_muerte()
	await _test_enemigo_configurable()
	await _test_enemigo_combate()
	await _test_integracion_main()

	print("RESULTADO ETAPA 08.1: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_sin_glb() -> void:
	var a := _create_adapter("")
	_check(not a.is_using_glb(), "Sin GLB: no usa GLB")
	_check(a.rig != null and a.get_rig() == a.rig, "Sin GLB: activa HumanoidRig procedural")
	_check(a.get_last_validation_error() == "", "Sin GLB: ruta vacía no es error de validación")
	_check(a.get_state_name() == "idle", "Sin GLB: estado inicial idle")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "walk", "Sin GLB: locomoción → walk")
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	_check(a.get_state_name() == "run", "Sin GLB: velocidad alta → run")
	a.play_aim(true)
	_check(a.get_state_name() == "aim", "Sin GLB: play_aim(true) → aim")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "aim", "Sin GLB: AIM no es sobrescrito por la locomoción")
	a.play_aim(false)
	_check(a.get_state_name() == "walk", "Sin GLB: al soltar aim vuelve a la locomoción")
	_free_adapter(a)


func _test_glb_valido() -> void:
	var a := _create_adapter(VALID_GLB, 13.0, PI)
	_check(a.is_using_glb(), "GLB Rifleman: aceptado")
	_check(a.get_last_validation_error() == "", "GLB Rifleman: sin error de validación")
	_check(a.skeleton != null and a.skeleton.get_bone_count() == 13, "GLB Rifleman: Skeleton3D con 13 huesos")
	_check(a.skinned_mesh != null and a.skinned_mesh.skin != null and a.skinned_mesh.skin.get_bind_count() == 13, "GLB Rifleman: malla con Skin real de 13 binds")
	var resolved: Node = null
	if a.skinned_mesh != null:
		resolved = a.skinned_mesh.get_node_or_null(a.skinned_mesh.skeleton)
	_check(resolved == a.skeleton and a.skeleton != null, "GLB Rifleman: SkeletonPath de la malla resuelto al Skeleton3D")
	var map := a.get_available_animations()
	_check(map.get("idle") == "Idle" and map.get("walk") == "Walk" and map.get("run") == "Run" and map.get("death") == "Death", "GLB Rifleman: clips idle/walk/run/death mapeados")
	_check(not map.has("aim"), "GLB Rifleman: sin clip aim (usará alternativa)")
	_check(a.get_state_name() == "idle" and a.get_current_clip() == "Idle", "GLB Rifleman: arranca en idle/Idle")
	_check(a.anim_player != null and a.anim_player.is_playing(), "GLB Rifleman: AnimationPlayer reproduciendo")
	_check(a.glb_instance != null and a.glb_instance.scale.is_equal_approx(Vector3.ONE * 13.0), "GLB Rifleman: escala ×13 aplicada")
	_check(a.glb_instance != null and is_equal_approx(a.glb_instance.rotation.y, PI), "GLB Rifleman: giro 180° aplicado")
	var loops_ok := a.anim_player != null
	if loops_ok:
		for logical in ["idle", "walk", "run"]:
			if a.anim_player.get_animation(map[logical]).loop_mode != Animation.LOOP_LINEAR:
				loops_ok = false
		if a.anim_player.get_animation(map["death"]).loop_mode != Animation.LOOP_NONE:
			loops_ok = false
	_check(loops_ok, "GLB Rifleman: idle/walk/run en bucle y death sin bucle")
	_free_adapter(a)


func _test_glbs_invalidos() -> void:
	var cases := [
		[FIXTURES + "invalid_no_skeleton.tscn", "Skeleton3D"],
		[FIXTURES + "invalid_no_skin.tscn", "Skin"],
		[FIXTURES + "invalid_bad_skeleton_path.tscn", "SkeletonPath"],
		[FIXTURES + "invalid_unresolved_bind.tscn", "binds"],
		[FIXTURES + "invalid_no_animation_player.tscn", "AnimationPlayer"],
		[FIXTURES + "invalid_no_usable_clips.tscn", "locomoción"],
		["res://assets/models/characters/NoExiste.glb", "no encontrado"],
	]
	for c in cases:
		var path: String = c[0]
		var file := path.get_file()
		var a := _create_adapter(path)
		var err := a.get_last_validation_error()
		_check(not a.is_using_glb(), "GLB inválido rechazado (%s)" % file)
		_check(a.rig != null and a.get_rig() == a.rig, "GLB inválido activa fallback (%s)" % file)
		_check(err.contains(c[1]), "GLB inválido motivo contiene '%s' (%s → '%s')" % [c[1], file, err])
		_check(a.get_child_count() == 1, "GLB inválido libera la instancia parcial (%s)" % file)
		_free_adapter(a)


func _test_glb_con_todos_los_clips() -> void:
	var a := _create_adapter(FIXTURES + "valid_with_aim.tscn")
	_check(a.is_using_glb(), "Fixture completo: aceptado")
	var map := a.get_available_animations()
	_check(map.size() == 5 and map.get("aim") == "Aim" and map.get("death") == "Death", "Fixture completo: mapea los 5 clips lógicos")
	_check(a.get_state_name() == "idle" and a.get_current_clip() == "Idle", "Fixture completo: idle/Idle")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "walk" and a.get_current_clip() == "Walk", "Fixture completo: walk/Walk")
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	_check(a.get_state_name() == "run" and a.get_current_clip() == "Run", "Fixture completo: run/Run")
	a.play_aim(true)
	_check(a.get_state_name() == "aim" and a.get_current_clip() == "Aim", "Fixture completo: aim/Aim real (no alternativa)")
	a.sync_locomotion(0.016, Vector3(0, 0, -8.0), true)
	_check(a.get_state_name() == "aim" and a.get_current_clip() == "Aim", "Fixture completo: AIM gana a RUN")
	_check(a.get_state_priority("death") > a.get_state_priority("aim") and a.get_state_priority("aim") > a.get_state_priority("run") and a.get_state_priority("run") > a.get_state_priority("walk") and a.get_state_priority("walk") > a.get_state_priority("idle"), "Prioridades: DEATH > AIM > RUN > WALK > IDLE")
	_free_adapter(a)


func _test_locomocion() -> void:
	var a := _create_adapter(VALID_GLB, 13.0, PI)
	a.sync_locomotion(0.016, Vector3.ZERO, true)
	_check(a.get_state_name() == "idle" and a.get_current_clip() == "Idle", "Locomoción: quieto → idle/Idle")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "walk" and a.get_current_clip() == "Walk", "Locomoción: 2 m/s → walk/Walk")
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	_check(a.get_state_name() == "run" and a.get_current_clip() == "Run", "Locomoción: 6 m/s → run/Run")
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), false)
	_check(a.get_state_name() == "idle" and a.get_current_clip() == "Idle", "Locomoción: en el aire no camina → idle")
	a.sync_locomotion(0.016, Vector3(0, 0, -1.0), true)
	_check(a.get_state_name() == "walk" and a.get_current_clip() == "Walk", "Locomoción: 1 m/s → walk/Walk")
	_free_adapter(a)


func _test_apuntado() -> void:
	var a := _create_adapter(VALID_GLB, 13.0, PI)
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	_check(a.get_state_name() == "run" and a.get_current_clip() == "Run", "Apuntado: parte de run/Run")
	a.play_aim(true)
	_check(a.get_state_name() == "aim", "Apuntado: estado AIM")
	_check(a.get_current_clip() == "Idle", "Apuntado: Rifleman sin clip aim usa alternativa Idle")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "aim" and a.get_current_clip() == "Idle", "Apuntado: AIM no es sobrescrito por WALK")
	a.sync_locomotion(0.016, Vector3(0, 0, -7.0), true)
	_check(a.get_state_name() == "aim" and a.get_current_clip() == "Idle", "Apuntado: AIM no es sobrescrito por RUN")
	a.play_aim(false)
	_check(a.get_state_name() == "run" and a.get_current_clip() == "Run", "Apuntado: al soltar AIM vuelve a la locomoción actual (RUN)")
	a.play_aim(false)
	_check(a.get_state_name() == "run", "Apuntado: play_aim(false) repetido no altera el estado")
	_free_adapter(a)


func _test_clips_faltantes() -> void:
	var a := _create_adapter(FIXTURES + "valid_minimal_idle.tscn")
	_check(a.is_using_glb(), "GLB mínimo (solo Idle): aceptado")
	var map := a.get_available_animations()
	_check(map.size() == 1 and map.has("idle"), "GLB mínimo: solo mapea idle")
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	_check(a.get_state_name() == "run" and a.get_current_clip() == "Idle", "GLB mínimo: run sin clip usa alternativa Idle")
	a.play_aim(true)
	_check(a.get_state_name() == "aim" and a.get_current_clip() == "Idle", "GLB mínimo: aim sin clip usa alternativa Idle y mantiene estado aim")
	a.play_aim(false)
	_check(a.get_state_name() == "run" and a.get_current_clip() == "Idle", "GLB mínimo: al soltar aim vuelve a run")
	var emitted := [0]
	a.death_animation_finished.connect(func(): emitted[0] += 1)
	a.play_death()
	_check(a.is_dead() and a.get_state_name() == "death", "GLB mínimo: play_death() bloquea el estado en death")
	await create_timer(1.0).timeout
	_check(emitted[0] == 1, "GLB mínimo: sin clip de muerte emite death_animation_finished tras duración segura")
	a.play_aim(true)
	a.sync_locomotion(0.016, Vector3.ZERO, true)
	_check(a.get_state_name() == "death", "GLB mínimo: tras morir no acepta más transiciones")
	_free_adapter(a)
	await process_frame


func _test_muerte() -> void:
	var a := _create_adapter(VALID_GLB, 13.0, PI)
	var emitted := [0]
	a.death_animation_finished.connect(func(): emitted[0] += 1)
	a.sync_locomotion(0.016, Vector3(0, 0, -6.0), true)
	a.play_death()
	_check(a.get_state_name() == "death" and a.get_current_clip() == "Death" and a.is_dead(), "Muerte: Death reproducido y estado death")
	a.play_death()
	a.play_aim(true)
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "death" and a.get_current_clip() == "Death", "Muerte: bloquea AIM y locomoción posteriores")
	_check(emitted[0] == 0, "Muerte: señal no emitida antes de terminar la animación")
	await create_timer(1.6).timeout
	_check(emitted[0] == 1, "Muerte: death_animation_finished emitida una sola vez")
	a.play_aim(false)
	a.sync_locomotion(0.016, Vector3.ZERO, true)
	_check(a.get_state_name() == "death", "Muerte: sigue bloqueada tras emitir la señal")
	_free_adapter(a)
	await process_frame


func _test_enemigo_configurable() -> void:
	var enemy_script: GDScript = load("res://scripts/enemy.gd")

	var e1: CharacterBody3D = enemy_script.new()
	get_root().add_child(e1)
	await process_frame
	_check(e1.adapter.is_using_glb(), "Enemigo AXIS por defecto: usa Rifleman GLB")
	_check(e1.adapter.glb_scale == 13.0 and is_equal_approx(e1.adapter.glb_yaw_offset, PI), "Enemigo AXIS: escala/giro del catálogo aplicados")
	e1.queue_free()

	var e2: CharacterBody3D = enemy_script.new()
	e2.faction = HumanoidRig.Faction.ALLIED
	get_root().add_child(e2)
	await process_frame
	_check(not e2.adapter.is_using_glb() and e2.adapter.rig != null, "Enemigo ALLIED sin asset: fallback procedural")
	_check(e2.adapter.get_last_validation_error() == "", "Enemigo ALLIED: no intenta cargar un archivo inexistente")
	e2.queue_free()

	var e3: CharacterBody3D = enemy_script.new()
	e3.model_glb_path = "res://assets/models/characters/NoExiste.glb"
	get_root().add_child(e3)
	await process_frame
	_check(not e3.adapter.is_using_glb() and e3.adapter.get_last_validation_error().contains("no encontrado"), "Enemigo con ruta explícita inválida: fallback y motivo registrado")
	e3.queue_free()

	var e4: CharacterBody3D = enemy_script.new()
	e4.model_glb_path = FIXTURES + "valid_with_aim.tscn"
	get_root().add_child(e4)
	await process_frame
	_check(e4.adapter.is_using_glb() and e4.adapter.get_available_animations().has("aim"), "Enemigo con ruta explícita válida: usa ese modelo")
	e4.queue_free()
	await process_frame


func _test_enemigo_combate() -> void:
	var arena := Node3D.new()
	get_root().add_child(arena)

	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 0.2, 60)
	floor_col.shape = box
	floor_body.position = Vector3(0, -0.1, 0)
	floor_body.add_child(floor_col)
	arena.add_child(floor_body)

	var dummy_player := Node3D.new()
	dummy_player.position = Vector3(0, 0.05, 10.0)
	arena.add_child(dummy_player)

	var enemy_script: GDScript = load("res://scripts/enemy.gd")
	var enemy: CharacterBody3D = enemy_script.new()
	enemy.player = dummy_player
	enemy.position = Vector3(0, 0.05, 0.0)
	arena.add_child(enemy)

	for i in range(12):
		await physics_frame
	_check(enemy.adapter.is_using_glb(), "Combate: enemigo instanciado con GLB")
	_check(enemy.adapter.get_state_name() == "walk" and enemy.adapter.get_current_clip() == "Walk", "Combate: a 10 m camina hacia el jugador (walk/Walk; estado=%s clip=%s)" % [enemy.adapter.get_state_name(), enemy.adapter.get_current_clip()])

	dummy_player.position = Vector3(0, 0.05, 6.0)
	for i in range(10):
		await physics_frame
	_check(enemy.adapter.get_state_name() == "aim", "Combate: a distancia de tiro (≤ 8 m) apunta (estado=%s)" % enemy.adapter.get_state_name())
	_check(enemy.adapter.get_current_clip() == "Idle", "Combate: Rifleman sin clip aim usa alternativa Idle")

	var eliminated := [0]
	enemy.eliminated.connect(func(): eliminated[0] += 1)
	enemy.take_damage(100)
	_check(enemy.health == 0 and enemy.adapter.is_dead() and enemy.adapter.get_current_clip() == "Death", "Combate: take_damage(100) reproduce Death")
	await create_timer(1.6).timeout
	_check(eliminated[0] == 1, "Combate: eliminated emitida tras la animación de muerte")
	_check(not is_instance_valid(enemy), "Combate: enemigo liberado tras eliminarse")
	arena.queue_free()
	await process_frame


func _test_integracion_main() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var world: Node = main_scene.instantiate()
	get_root().add_child(world)
	await process_frame
	await physics_frame

	var enemies: Array = []
	for child in world.get_children():
		if child is CharacterBody3D and child.get("adapter") != null:
			enemies.append(child)
	_check(enemies.size() == 4, "main.tscn: 4 enemigos en la primera misión (encontrados=%d)" % enemies.size())

	var all_glb := not enemies.is_empty()
	var all_idle := not enemies.is_empty()
	for e in enemies:
		if not e.adapter.is_using_glb():
			all_glb = false
		if e.adapter.get_state_name() != "idle":
			all_idle = false
	_check(all_glb, "main.tscn: todos los enemigos usan GLB válido")
	_check(all_idle, "main.tscn: todos los enemigos arrancan en idle")

	var victim: CharacterBody3D = enemies[0]
	var before: int = world.remaining
	victim.take_damage(100)
	_check(victim.adapter.get_state_name() == "death", "main.tscn: enemigo herido de muerte pasa a death")
	await create_timer(1.6).timeout
	await process_frame
	_check(world.remaining == before - 1, "main.tscn: remaining decrementado tras la animación de muerte (%d → %d)" % [before, world.remaining])
	_check(not is_instance_valid(victim), "main.tscn: enemigo eliminado liberado")
	world.queue_free()
	await process_frame
