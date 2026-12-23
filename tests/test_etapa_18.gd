## tests/test_etapa_18.gd — Personajes 3D producidos con Blender (Etapa 18).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_18.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
##
## Clasificación:
##  A. Unitarias    → catálogo de variantes, rutas y reparto determinista.
##  B. Integración  → cada GLB importado en Godot: esqueleto, skin, clips y materiales;
##                    partida real: NPC, mutantes y cuerpo del jugador con sus modelos;
##                    rendimiento de la partida.
##  C. Manuales     → sensación visual y animación a ojo; no se declaran aquí.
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
	print("=== ETAPA 18 — Personajes 3D ===")
	_test_catalog()
	await _test_variants_load()
	await _test_integration()
	print("RESULTADO ETAPA 18: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# A. Unitarias
# ---------------------------------------------------------------------------

func _test_catalog() -> void:
	_check(CharacterVariantDB.broken_paths().is_empty(),
		"Catálogo: ninguna ruta de modelo rota (%d variantes)" % CharacterVariantDB.count())
	_check(CharacterVariantDB.count() == 15, "Catálogo: 1 jugador + 11 NPC + 3 mutantes = 15")
	# Los nueve NPC reciben nueve variantes distintas.
	var ids: Array = []
	for i in range(9):
		var id := String(CharacterVariantDB.npc_variant(i).id)
		if not ids.has(id):
			ids.append(id)
	_check(ids.size() == 9, "Catálogo: los nueve NPC reciben nueve variantes distintas")
	# Los tres arquetipos de mutante usan tres modelos distintos.
	var mutant_paths: Array = []
	for archetype in ["stalker", "runner", "brute"]:
		var path := String(CharacterVariantDB.mutant_for(archetype).path)
		if not mutant_paths.has(path):
			mutant_paths.append(path)
	_check(mutant_paths.size() == 3, "Catálogo: tres modelos de mutante distintos")
	_check(String(CharacterVariantDB.by_id("medic").id) == "medic", "Catálogo: búsqueda por id")
	_check(String(CharacterVariantDB.by_id("no_existe").path) == String(CharacterVariantDB.FALLBACK.path),
		"Catálogo: id desconocido cae al modelo base verificado")


# ---------------------------------------------------------------------------
# B. Integración: cada GLB dentro de Godot
# ---------------------------------------------------------------------------

func _test_variants_load() -> void:
	var heights: Array = []
	var with_gear := 0
	var all_valid := true
	for path in CharacterVariantDB.all_paths():
		var res: Resource = load(String(path))
		if not (res is PackedScene):
			all_valid = false
			print("[FAIL] no carga como PackedScene: ", path)
			continue
		var inst: Node = (res as PackedScene).instantiate()
		get_root().add_child(inst)
		var skeleton: Skeleton3D = _find_type(inst, "Skeleton3D")
		var mesh: MeshInstance3D = _find_type(inst, "MeshInstance3D")
		var anim: AnimationPlayer = _find_type(inst, "AnimationPlayer")
		var ok := skeleton != null and mesh != null and anim != null \
			and skeleton.get_bone_count() >= 13 and mesh.skin != null \
			and anim.has_animation("Idle") and anim.has_animation("Walk") and anim.has_animation("Run")
		if not ok:
			all_valid = false
			print("[FAIL] GLB incompleto: ", path)
		if mesh != null:
			heights.append(snappedf(mesh.get_aabb().size.y, 0.001))
			if mesh.mesh != null and mesh.mesh.get_surface_count() >= 2:
				with_gear += 1
		inst.queue_free()
		await process_frame
	_check(all_valid, "Godot: los 15 GLB importan con esqueleto, skin y clips Idle/Walk/Run")
	var unique_heights: Array = []
	for h in heights:
		if not unique_heights.has(h):
			unique_heights.append(h)
	_check(unique_heights.size() >= 10,
		"Godot: al menos 10 proporciones distintas de %d variantes (%d alturas)" % [heights.size(), unique_heights.size()])
	_check(with_gear >= 8, "Godot: al menos 8 variantes tienen geometría de equipo propia (%d)" % with_gear)


func _find_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for c in node.get_children():
		var found := _find_type(c, type_name)
		if found != null:
			return found
	return null


# ---------------------------------------------------------------------------
# B. Integración: la partida real usa los modelos
# ---------------------------------------------------------------------------

func _test_integration() -> void:
	var game := SurvivalMatch.new()
	get_root().add_child(game)
	_check(game.start_match(30, 777), "Partida: se inicia con el catálogo nuevo")
	game.begin()
	for i in range(25):
		await physics_frame
	# Los nueve NPC usan variantes distintas y GLB real (sin fallback procedural).
	var used: Array = []
	var all_glb := true
	for npc in game.survivors.npc_nodes():
		var n := npc as SurvivorNPC
		used.append(String(n.data.visual_variant_id))
		if n.adapter == null or not n.adapter.is_using_glb():
			all_glb = false
	_check(used.size() == 9 and _unique(used).size() == 9, "Partida: los nueve NPC tienen apariencias distintas")
	_check(all_glb, "Partida: los nueve NPC cargan su GLB (ningún fallback)")
	# Los tres tipos de mutante cargan modelos distintos.
	var mutant_paths: Array = []
	for archetype in ["stalker", "runner", "brute"]:
		var m: MutantEntity = game.mutants.spawn_at(game.focus_position() + Vector3(6, 0, 0), archetype)
		await physics_frame
		if m != null and m.adapter != null:
			mutant_paths.append(String(m.adapter.glb_scene_path))
	_check(mutant_paths.size() == 3 and _unique(mutant_paths).size() == 3,
		"Partida: los tres mutantes usan modelos distintos")
	# El cuerpo del jugador usa su variante del catálogo.
	var body: PlayerBody = game.player.body if game.player != null else null
	_check(body != null and body.adapter != null and String(body.adapter.glb_scene_path).ends_with("player.glb"),
		"Partida: el cuerpo del jugador usa la variante del catálogo")
	# Rendimiento de la partida con los modelos nuevos.
	var t0 := Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	print("[INFO] partida con personajes nuevos: %.2f ms/frame; %d NPC, %d mutantes" % [
		ms, game.survivors.npc_nodes().size(), game.mutants.count_active()])
	_check(ms < 16.0, "Rendimiento: menos de 16 ms/frame con los modelos nuevos (%.2f ms)" % ms)
	game.cleanup()
	game.queue_free()
	await process_frame


func _unique(values: Array) -> Array:
	var out: Array = []
	for v in values:
		if not out.has(v):
			out.append(v)
	return out
