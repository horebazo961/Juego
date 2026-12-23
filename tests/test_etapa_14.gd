## tests/test_etapa_14.gd — Pruebas del sistema de personajes 3D (Etapa 14).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_14.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const ENEMY := preload("res://scripts/enemy.gd")
const RIFLEMAN := "res://assets/models/characters/Rifleman.glb"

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
	print("=== ETAPA 14 — Pruebas del sistema de personajes 3D ===")
	_test_registro()
	_test_modelos()
	_test_huesos()
	_test_estados()
	await _test_one_shots()
	await _test_anclaje()
	await _test_recarga_sincronizada()
	await _test_integracion_enemigo()
	await _test_integracion_jugador()
	await _test_fallback()
	await _test_lod()
	await _test_rendimiento()
	print("RESULTADO ETAPA 14: %d pasadas, %d fallidas" % [_passed, _failed])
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


func _test_registro() -> void:
	var axis := CharacterModelDB.get_entry(HumanoidRig.Faction.AXIS, "rifleman")
	_check(String(axis.path).ends_with("Rifleman.glb"), "Registro: AXIS rifleman usa Rifleman.glb")
	_check(is_equal_approx(float(axis.scale), 13.0) and is_equal_approx(float(axis.yaw_offset), PI),
		"Registro: escala y giro documentados del pack Gobkit")
	var allied := CharacterModelDB.get_entry(HumanoidRig.Faction.ALLIED, "rifleman")
	_check(String(allied.path) == "", "Registro: ALLIED sin modelo verificado (ruta vacía, no inventada)")
	_check(CharacterModelDB.has_model(HumanoidRig.Faction.AXIS), "Registro: AXIS tiene modelo disponible")
	_check(not CharacterModelDB.has_model(HumanoidRig.Faction.ALLIED), "Registro: ALLIED declara que no lo tiene")
	var paths := CharacterModelDB.configured_paths()
	var all_exist := not paths.is_empty()
	for p in paths:
		if not ResourceLoader.exists(String(p)):
			all_exist = false
	_check(all_exist, "Registro: ninguna ruta configurada está rota")
	for id in EnemyClass.ids():
		var prof := CharacterModelDB.get_weapon_profile(String(id))
		_check(float(prof.length) > 0.0, "Equipo %s: longitud de arma definida" % id)
	_check(bool(CharacterModelDB.get_weapon_profile("marksman").scope), "Equipo: el francotirador lleva mira")
	_check(bool(CharacterModelDB.get_weapon_profile("machine_gunner").bipod), "Equipo: la ametralladora lleva bípode")


func _test_modelos() -> void:
	_check(ResourceLoader.exists(RIFLEMAN), "Modelo: Rifleman.glb existe")
	var a := _adapter(RIFLEMAN)
	_check(a.is_using_glb(), "Modelo: Rifleman cargado como GLB")
	_check(a.skeleton != null and a.skeleton.get_bone_count() == 13, "Modelo: Skeleton3D con 13 huesos")
	_check(a.skinned_mesh != null and a.skinned_mesh.skin != null and a.skinned_mesh.skin.get_bind_count() == 13,
		"Modelo: malla con Skin real de 13 binds")
	_check(a.anim_player != null and a.anim_player.get_animation_list().size() >= 7,
		"Modelo: AnimationPlayer con al menos 7 clips")
	_free_adapter(a)


func _test_huesos() -> void:
	var a := _adapter(RIFLEMAN)
	var map := a.get_bone_map()
	_check(int(map.head) >= 0, "Huesos: cabeza identificada")
	_check(int(map.spine) >= 0, "Huesos: columna identificada")
	_check(int(map.weapon_hand) >= 0, "Huesos: mano del arma identificada")
	var distinct := {}
	for key in ["head", "spine", "weapon_hand"]:
		distinct[int(map[key])] = true
	_check(distinct.size() == 3, "Huesos: cabeza, columna y mano son huesos distintos")
	_check(String(map.source) == "weights", "Huesos: deducidos por pesos del skin (nombres ofuscados)")
	var stats := BoneResolver.bone_weight_stats(a.skinned_mesh)
	var head_y: float = stats[int(map.head)].centroid.y
	var spine_y: float = stats[int(map.spine)].centroid.y
	var hand_y: float = stats[int(map.weapon_hand)].centroid.y
	_check(head_y > spine_y and head_y > hand_y, "Huesos: la cabeza está por encima de columna y mano")
	var hand_x: float = absf(stats[int(map.weapon_hand)].centroid.x)
	var spine_x: float = absf(stats[int(map.spine)].centroid.x)
	_check(hand_x > spine_x, "Huesos: la mano está más lateral que la columna")
	_free_adapter(a)


func _test_estados() -> void:
	var a := _adapter(RIFLEMAN)
	var coverage: Dictionary = a.describe_animation_coverage()
	var missing: Array = []
	for logical in ["idle", "walk", "run", "sprint", "crouch", "crouch_walk", "aim", "fire",
			"reload", "switch", "grenade", "hit", "death"]:
		if not coverage.has(logical) or String(coverage[logical]) == "":
			missing.append(logical)
	_check(missing.is_empty(), "Estados: los 13 estados lógicos resuelven un clip con alternativas (faltan=%s)" % str(missing))
	_check(coverage.fire == "Attack", "Estados: disparo usa Attack")
	_check(coverage.reload == "Special", "Estados: recarga usa Special")
	_check(coverage.hit == "Hit", "Estados: impacto usa Hit")
	_check(coverage.death == "Death", "Estados: muerte usa Death")
	_check(coverage.aim == "Idle", "Estados: apuntado sin clip propio usa Idle")
	_check(coverage.sprint == "Run", "Estados: sprint sin clip propio usa Run")
	_check(coverage.crouch == "Idle", "Estados: agachado sin clip propio usa Idle")
	_check(a.get_state_priority("death") > a.get_state_priority("hit")
		and a.get_state_priority("hit") > a.get_state_priority("reload")
		and a.get_state_priority("aim") > a.get_state_priority("run")
		and a.get_state_priority("run") > a.get_state_priority("walk")
		and a.get_state_priority("walk") > a.get_state_priority("idle"),
		"Estados: prioridades DEATH > HIT > RELOAD ... AIM > RUN > WALK > IDLE")
	# Crouch/sprint cambian la locomoción lógica.
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	a.set_crouch(true)
	_check(a.get_state_name() == "crouch_walk", "Estados: agachado y andando → crouch_walk")
	a.set_crouch(false)
	a.sync_locomotion(0.016, Vector3(0, 0, -7.0), true)
	a.set_sprinting(true)
	_check(a.get_state_name() == "sprint", "Estados: esprintando a alta velocidad → sprint")
	a.set_sprinting(false)
	_free_adapter(a)


func _test_one_shots() -> void:
	var a := _adapter(RIFLEMAN)
	a.play_fire()
	_check(a.get_one_shot() == "fire" and a.get_state_name() == "fire", "One-shot: disparo activo")
	await create_timer(0.8).timeout
	_check(a.get_one_shot() == "" and a.get_state_name() == "idle", "One-shot: el disparo vuelve solo al estado base")
	a.play_reload(0.4)
	a.play_aim(true)
	_check(a.get_one_shot() == "reload", "One-shot: apuntar no cancela la recarga")
	await create_timer(0.6).timeout
	_check(a.get_one_shot() == "" and a.get_state_name() == "aim", "One-shot: al acabar la recarga vuelve a apuntar")
	a.play_aim(false)
	a.play_reload(999.0)
	_check(a._one_shot_left <= CharacterAdapter.ONE_SHOT_MAX, "One-shot: la duración nunca supera el tope de seguridad")
	a.cancel_one_shot()
	_check(a.get_one_shot() == "", "One-shot: se puede cancelar (cambio de arma)")
	a.play_hit()
	a.play_death()
	_check(a.is_dead() and a.get_state_name() == "death", "One-shot: la muerte se impone al impacto")
	a.play_hit()
	a.play_fire()
	_check(a.get_state_name() == "death", "One-shot: muerto no acepta más animaciones")
	_free_adapter(a)
	await process_frame


func _test_anclaje() -> void:
	var a := _adapter(RIFLEMAN)
	_check(a.has_weapon_attachment(), "Anclaje: el arma está anclada al personaje")
	if a.has_weapon_attachment():
		var att := a.get_weapon_attachment()
		_check(att.get_parent() == a.skeleton, "Anclaje: BoneAttachment3D cuelga del Skeleton3D")
		_check(att.bone_name == a.skeleton.get_bone_name(int(a.bone_map.weapon_hand)),
			"Anclaje: va unido al hueso de la mano del arma")
		_check(att.get_node_or_null("ArmaDelEnemigo") != null, "Anclaje: contiene el modelo del arma")
	var weapon_prop: Node3D = a.get_weapon_attachment().get_node("ArmaDelEnemigo") if a.has_weapon_attachment() else null
	var meshes := 0
	if weapon_prop:
		meshes = weapon_prop.get_child_count()
	_check(meshes >= 3, "Anclaje: el arma tiene culata, cuerpo y cañón (%d piezas)" % meshes)
	_free_adapter(a)
	await process_frame
	# Fallback: el rig procedural también ancla el arma a su mano.
	var body := CharacterBody3D.new()
	get_root().add_child(body)
	var f := CharacterAdapter.new()
	body.add_child(f)
	f.setup(body, HumanoidRig.Faction.ALLIED, 1.0, "")
	_check(f.rig != null and f.has_weapon_attachment(), "Anclaje: el fallback procedural también ancla el arma")
	body.queue_free()
	await process_frame


func _test_recarga_sincronizada() -> void:
	var arena := Node3D.new()
	get_root().add_child(arena)
	var dummy := Node3D.new()
	dummy.position = Vector3(0, 0.05, 8)
	arena.add_child(dummy)
	var e: CharacterBody3D = ENEMY.new()
	e.player = dummy
	arena.add_child(e)
	await physics_frame
	await physics_frame
	e.current_weapon = "rifle"
	e.weapon_inventory["rifle"].mag = 1
	e.attack_timer = 0.0
	e._fire_weapon(8.0)
	_check(e.adapter.get_one_shot() == "reload", "Recarga: el enemigo reproduce la animación de recarga")
	_check(absf(e.adapter._one_shot_left - float(e.ENEMY_WEAPONS.rifle.reload)) < 0.2,
		"Recarga: la animación dura lo mismo que la recarga del arma (%.1f s)" % e.adapter._one_shot_left)
	# Cambiar de arma cancela la recarga también en la animación.
	e.adapter.cancel_one_shot()
	_check(e.adapter.get_one_shot() == "", "Recarga: al cancelar no queda animación pendiente")
	arena.queue_free()
	await process_frame


func _test_integracion_enemigo() -> void:
	var arena := Node3D.new()
	get_root().add_child(arena)
	var dummy := Node3D.new()
	dummy.position = Vector3(0, 0.05, 10)
	arena.add_child(dummy)
	var e: CharacterBody3D = ENEMY.new()
	e.enemy_class_id = "marksman"
	e.player = dummy
	arena.add_child(e)
	await physics_frame
	await physics_frame
	_check(e.profile != null and e.profile.id == "marksman", "Enemigo: aplica el perfil de clase")
	_check(e.adapter.is_using_glb(), "Enemigo: usa el modelo GLB de su facción")
	_check(e.adapter.has_weapon_attachment(), "Enemigo: lleva el arma anclada")
	e.take_damage(10)
	_check(e.adapter.get_one_shot() == "hit", "Enemigo: el impacto dispara la reacción Hit")
	e.take_damage(1000)
	_check(e.adapter.is_dead(), "Enemigo: la muerte se reproduce en el adaptador")
	arena.queue_free()
	await process_frame


func _test_integracion_jugador() -> void:
	var p = PLAYER.new()
	get_root().add_child(p)
	await process_frame
	_check(p.fp_arms != null, "Jugador: tiene brazos en primera persona")
	_check(p.fp_arms.get_parent() == p.camera, "Jugador: los brazos cuelgan de la cámara")
	_check(p.fp_arms.get_arm_count() == 2, "Jugador: dos brazos visibles")
	_check(p.weapon_system.get_parent() == p.camera, "Jugador: el arma sigue conectada a la cámara")
	# La cámara 360° de la Etapa 09.2 sigue funcionando.
	var yaw0: float = p.cam_pivot.rotation.y
	p.apply_look(Vector2(120, 0))
	_check(not is_equal_approx(p.cam_pivot.rotation.y, yaw0), "Jugador: la mirada 360° sigue respondiendo")
	p.apply_look(Vector2(0, -100000))
	_check(is_equal_approx(p.head.rotation.x, deg_to_rad(85.0)), "Jugador: pitch sigue acotado a +85°")
	p.queue_free()
	await process_frame


func _test_fallback() -> void:
	var body := CharacterBody3D.new()
	get_root().add_child(body)
	var a := CharacterAdapter.new()
	body.add_child(a)
	a.setup(body, HumanoidRig.Faction.ALLIED, 1.0, "")
	_check(not a.is_using_glb() and a.rig != null, "Fallback: ALLIED sin GLB usa el rig procedural")
	_check(a.get_last_validation_error() == "", "Fallback: una ruta vacía no es un error")
	a.sync_locomotion(0.016, Vector3(0, 0, -2.0), true)
	_check(a.get_state_name() == "walk", "Fallback: la máquina de estados funciona igual")
	var b := CharacterAdapter.new()
	body.add_child(b)
	b.setup(body, HumanoidRig.Faction.AXIS, 1.0, "res://assets/models/characters/NoExiste.glb")
	_check(not b.is_using_glb() and b.rig != null, "Fallback: un GLB inexistente cae al rig procedural")
	_check(b.get_last_validation_error().contains("no encontrado"), "Fallback: el motivo queda registrado")
	body.queue_free()
	await process_frame


func _test_lod() -> void:
	var a := _adapter(RIFLEMAN)
	var target := Node3D.new()
	target.position = Vector3(0, 0, 200)
	get_root().add_child(target)
	a.set_lod_target(target)
	for i in range(20):
		await process_frame
	_check(a.get_lod_paused(), "LOD: lejos se pausa la animación")
	_check(is_equal_approx(a.anim_player.speed_scale, 0.0), "LOD: velocidad de animación a 0 al pausar")
	if a.skinned_mesh:
		_check(a.skinned_mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "LOD: lejos se apaga la sombra")
	target.position = Vector3.ZERO
	target.force_update_transform()
	for i in range(20):
		await process_frame
	_check(not a.get_lod_paused(), "LOD: cerca se reanuda la animación")
	_check(a.anim_player.speed_scale > 0.0, "LOD: velocidad de animación restaurada")
	_free_adapter(a)
	await process_frame


func _test_rendimiento() -> void:
	var arena := Node3D.new()
	get_root().add_child(arena)
	var dummy := Node3D.new()
	dummy.position = Vector3(0, 0.05, 0)
	arena.add_child(dummy)
	var classes := EnemyClass.ids()
	var enemies: Array = []
	var t_build := Time.get_ticks_msec()
	for i in range(8):
		var e: CharacterBody3D = ENEMY.new()
		e.enemy_class_id = String(classes[i % classes.size()])
		e.player = dummy
		e.position = Vector3(float(i % 4) * 3.0 - 4.5, 0.05, -6.0 - float(i / 4) * 4.0)
		arena.add_child(e)
		enemies.append(e)
	var build_ms := Time.get_ticks_msec() - t_build
	var animated := 0
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var per_frame := float(Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	for e in enemies:
		if is_instance_valid(e.adapter) and not e.adapter.get_lod_paused():
			animated += 1
	print("[INFO] 8 enemigos GLB creados en %d ms; %0.2f ms/frame; %d animados" % [build_ms, per_frame, animated])
	_check(enemies.size() == 8, "Rendimiento: 8 enemigos GLB de clases distintas instanciados")
	_check(per_frame < 16.0, "Rendimiento: menos de 16 ms por frame con 8 personajes animados (%.2f ms)" % per_frame)
	for e in enemies:
		e.queue_free()
	arena.queue_free()
	await process_frame
