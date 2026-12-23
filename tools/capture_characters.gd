## tools/capture_characters.gd — Captura cada variante de personaje en Godot (Etapa 18).
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_characters.gd
## Instancia cada GLB de assets/characters, lo normaliza a 1,8 m de alto, reproduce
## Idle y guarda un PNG en user://capturas_etapa18/.
extends SceneTree

const OUT_DIR := "user://capturas_etapa18"
const DIRS := ["player", "survivors", "military", "mutants"]
const TARGET_HEIGHT := 1.8


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var stage := Node3D.new()
	get_root().add_child(stage)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.17, 0.18, 0.19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.72, 0.74)
	e.ambient_light_energy = 1.0
	env.environment = e
	stage.add_child(env)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -35, 0)
	light.light_energy = 1.3
	light.shadow_enabled = false
	stage.add_child(light)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	ground.mesh = plane
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.24, 0.23, 0.21)
	gmat.roughness = 1.0
	ground.material_override = gmat
	stage.add_child(ground)

	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.45, 1.15, 2.0), Vector3(0, 0.95, 0), Vector3.UP)
	cam.current = true

	for dir_name in DIRS:
		var dir_path := "res://assets/characters/%s/" % dir_name
		if not DirAccess.dir_exists_absolute(dir_path):
			continue
		for file in DirAccess.get_files_at(dir_path):
			if not file.ends_with(".glb"):
				continue
			var path := dir_path + file
			if not ResourceLoader.exists(path):
				print("SIN IMPORTAR: ", path)
				continue
			var inst: Node3D = (load(path) as PackedScene).instantiate()
			stage.add_child(inst)
			var height := _mesh_height(inst)
			var factor := TARGET_HEIGHT / maxf(height, 0.001)
			inst.scale = Vector3.ONE * factor
			var ap := _find_anim(inst)
			if ap != null and ap.has_animation("Idle"):
				ap.play("Idle")
			for i in range(12):
				await process_frame
			await _capture("%s_%s.png" % [dir_name, file.get_basename()])
			print("VARIANTE %s/%s altura=%.3f escala=%.2f" % [dir_name, file.get_basename(), height, factor])
			inst.queue_free()
			await process_frame
	print("CAPTURAS EN: ", ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


func _mesh_height(node: Node) -> float:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).get_aabb().size.y
	for c in node.get_children():
		var h := _mesh_height(c)
		if h > 0.0:
			return h
	return 0.0


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var ap := _find_anim(c)
		if ap != null:
			return ap
	return null


func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	if img == null or img.is_empty():
		print("CAPTURA VACÍA: ", file_name)
		return
	img.save_png(OUT_DIR + "/" + file_name)
