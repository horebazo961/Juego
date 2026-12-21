## character_glb_preview.gd
## Escena de validación aislada para CharacterAdapter + GLB (o fallback).
## Ejecutar con F6 sobre character_glb_preview.tscn.
extends Node3D

@export var test_glb_path: String = ""  # ej. "res://assets/models/characters/axis_soldier_low.glb"

var adapter: CharacterAdapter
var label: Label

func _ready() -> void:
	_build_environment()
	_build_ui()

	adapter = CharacterAdapter.new()
	adapter.name = "CharacterAdapter"
	add_child(adapter)

	# Usamos un CharacterBody3D dummy solo para satisfacer la firma de setup.
	var dummy := CharacterBody3D.new()
	dummy.name = "DummyBody"
	add_child(dummy)

	adapter.setup(dummy, HumanoidRig.Faction.AXIS, 1.0, test_glb_path)

	var status := "GLB ACTIVO" if adapter.is_using_glb() else "FALLBACK HumanoidRig"
	var clips := adapter.get_available_clips() if adapter.has_method("get_available_clips") else []
	label.text = "CharacterAdapter | %s\nClips: %s\nPath: %s" % [status, str(clips), test_glb_path if test_glb_path else "(vacío)"]

	print("[character_glb_preview] %s" % status)


func _process(delta: float) -> void:
	if adapter == null:
		return
	# Simula caminata lenta para ver walk / idle
	var t := Time.get_ticks_msec() / 1000.0
	var moving := fmod(t, 4.0) < 2.5
	var vel := Vector3(0, 0, -1.8) if moving else Vector3.ZERO
	adapter.sync_locomotion(delta, vel, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_1:
			adapter.play_aim(true)
		elif event.keycode == KEY_2:
			adapter.play_aim(false)
		elif event.keycode == KEY_3:
			adapter.play_death()
			label.text += "\n→ play_death() llamado"


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.20)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.65)
	env.ambient_light_energy = 0.9
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -28, 0)
	light.shadow_enabled = false  # low-spec
	add_child(light)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.5, 3.4)
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.current = true

	var floor_m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(8, 0.08, 8)
	floor_m.mesh = box
	floor_m.position.y = -0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.21, 0.18)
	floor_m.material_override = mat
	add_child(floor_m)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	label.position = Vector2(16, 16)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	label.text = "Cargando…"
	layer.add_child(label)
	var help := Label.new()
	help.position = Vector2(16, 90)
	help.add_theme_font_size_override("font_size", 14)
	help.text = "1 = aim  ·  2 = idle  ·  3 = death"
	layer.add_child(help)
