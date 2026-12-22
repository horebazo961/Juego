## RigPreview — Isolated scene to inspect HumanoidRig (Allied + Axis).
extends Node3D

func _ready() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.20, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.65)
	env.ambient_light_energy = 0.85
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -30, 0)
	light.shadow_enabled = true
	add_child(light)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.4, 3.2)
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.current = true

	var axis := HumanoidRig.new()
	axis.faction = HumanoidRig.Faction.AXIS
	axis.position = Vector3(-0.9, 0, 0)
	add_child(axis)

	var allied := HumanoidRig.new()
	allied.faction = HumanoidRig.Faction.ALLIED
	allied.position = Vector3(0.9, 0, 0)
	add_child(allied)

	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(6, 0.1, 6)
	floor_mesh.mesh = box
	floor_mesh.position.y = -0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.24, 0.20)
	floor_mesh.material_override = mat
	add_child(floor_mesh)

	set_meta("axis_rig", axis)
	set_meta("phase", 0.0)

func _process(delta: float) -> void:
	var axis: HumanoidRig = get_meta("axis_rig")
	var phase: float = get_meta("phase") + delta
	set_meta("phase", phase)
	if axis:
		axis.update_locomotion(delta, 2.0, true)
