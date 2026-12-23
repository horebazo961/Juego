## tools/capture_etapa20.gd — Evidencia visual de la Etapa 20.
## Uso (con ventana, NO headless):
##   Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa20.gd
extends SceneTree

const OUT_DIR := "user://capturas_etapa20"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _capture_weapon()
	await _capture_inventory()
	print("CAPTURAS EN: ", ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


## El arma GLB con su animación de recarga a mitad de clip.
func _capture_weapon() -> void:
	var stage := Node3D.new()
	get_root().add_child(stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.18)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.environment = e
	stage.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -40, 0)
	light.light_energy = 1.4
	stage.add_child(light)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(1.05, 0.55, 1.35), Vector3(-0.15, 0.15, -0.9), Vector3.UP)
	cam.current = true
	var inst: Node3D = (load("res://assets/weapons/survivor_rifle.glb") as PackedScene).instantiate()
	inst.rotation_degrees = Vector3(8, -32, 0)
	stage.add_child(inst)
	var anim := _find_anim(inst)
	if anim != null and anim.has_animation("Recarga"):
		anim.play("Recarga")
		anim.seek(0.45, true)
	for i in range(12):
		await process_frame
	await _capture("01_arma_recarga.png")
	stage.queue_free()
	await process_frame


## Inventario interactivo con un módulo instalado en el arma.
func _capture_inventory() -> void:
	var scene = (load("res://scenes/survival.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame
	scene._on_start_requested(30)
	for i in range(60):
		await process_frame
	var game: SurvivalMatch = scene.game
	if game == null:
		print("SIN PARTIDA")
		return
	var inv := game.player_data.inventory
	inv.add("rifle_survival", 1, "mapa")
	inv.add("ammo_rifle", 2, "mapa")
	inv.add("scope_old", 1, "mapa")
	inv.add("canned_food", 1, "mapa")
	inv.add("bandage", 2, "mapa")
	inv.equip("rifle_survival")
	game.inventory_action("modificar", "scope_old")
	scene.hud.toggle_panel("inventario")
	for i in range(6):
		await process_frame
	await _capture("02_inventario_modulos.png")
	scene.queue_free()
	await process_frame


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim(c)
		if found != null:
			return found
	return null


func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	if img == null or img.is_empty():
		print("CAPTURA VACÍA: ", file_name)
		return
	img.save_png(OUT_DIR + "/" + file_name)
	print("CAPTURA: ", file_name)
