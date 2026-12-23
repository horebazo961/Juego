class_name Pickup
extends Area3D
## Objeto recogible del mundo (Etapa 11).
## Detecta al jugador con un Area3D, muestra un modelo sencillo con etiqueta y
## reaparece tras su tiempo si corresponde. No aplica efectos: el jugador decide
## si puede recogerlo y llama a consume().

signal collected(pickup)
signal respawned(pickup)

var item_id := ""
var data: Dictionary = {}
var respawn_time := 0.0
var respawn_left := 0.0
var available := true

var _visual: Node3D
var _time := 0.0


func setup(id: String) -> void:
	item_id = id
	data = ItemDB.get_item(id)
	respawn_time = float(data.get("respawn", 0.0))

	collision_layer = 0   # no bloquea ni es detectado como obstáculo
	collision_mask = 1    # detecta al jugador (PhysicsBody3D en la capa 1)
	monitoring = true
	monitorable = false

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.0, 1.8)
	cs.shape = box
	cs.position.y = 0.5
	add_child(cs)

	_build_visual()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var color: Color = data.get("color", Color.WHITE)
	var kind := int(data.get("kind", ItemDB.Kind.SUPPLY))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6

	# Cuerpo del objeto (caja) + distintivo según el tipo.
	var body_mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.46, 0.30, 0.46) if kind != ItemDB.Kind.HEALTH else Vector3(0.50, 0.34, 0.38)
	body_mesh.mesh = box_mesh
	body_mesh.material_override = mat
	_visual.add_child(body_mesh)

	var badge_mat := StandardMaterial3D.new()
	badge_mat.albedo_color = Color(0.96, 0.95, 0.90)
	var badge := MeshInstance3D.new()
	var badge_box := BoxMesh.new()
	match kind:
		ItemDB.Kind.HEALTH:
			badge_box.size = Vector3(0.34, 0.08, 0.10)
		ItemDB.Kind.AMMO:
			badge_box.size = Vector3(0.34, 0.06, 0.08)
		ItemDB.Kind.GRENADE:
			badge_box.size = Vector3(0.20, 0.10, 0.20)
		ItemDB.Kind.UPGRADE:
			badge_box.size = Vector3(0.26, 0.26, 0.06)
		_:
			badge_box.size = Vector3(0.30, 0.08, 0.30)
	badge.mesh = badge_box
	badge.material_override = badge_mat
	badge.position.y = 0.17
	_visual.add_child(badge)
	if kind == ItemDB.Kind.HEALTH:
		var cross := MeshInstance3D.new()
		var cross_mesh := BoxMesh.new()
		cross_mesh.size = Vector3(0.08, 0.08, 0.34)
		cross.mesh = cross_mesh
		cross.material_override = badge_mat
		cross.position.y = 0.17
		_visual.add_child(cross)

	# Etiqueta flotante (siempre visible, sin billboard costoso).
	var label := Label3D.new()
	label.text = String(data.get("name", item_id)).to_upper()
	label.font_size = 26
	label.pixel_size = 0.0028
	label.position.y = 0.62
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.95, 0.80, 0.95)
	_visual.add_child(label)


func get_display_name() -> String:
	return String(data.get("name", item_id))


func get_prompt() -> String:
	return "[E] RECOGER " + get_display_name().to_upper()


func _on_body_entered(body: Node3D) -> void:
	if available and body.has_method("register_pickup"):
		body.register_pickup(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("unregister_pickup"):
		body.unregister_pickup(self)


## Marca el objeto como recogido y programa su reaparición (si tiene).
func consume() -> void:
	if not available:
		return
	available = false
	visible = false
	monitoring = false
	respawn_left = respawn_time
	collected.emit(self)


func _respawn() -> void:
	available = true
	visible = true
	monitoring = true
	respawn_left = 0.0
	respawned.emit(self)


func _process(delta: float) -> void:
	_time += delta
	if available:
		if _visual:
			_visual.position.y = 0.22 + sin(_time * 2.0) * 0.05
			_visual.rotation.y += delta * 1.1
	elif respawn_time > 0.0:
		respawn_left -= delta
		if respawn_left <= 0.0:
			_respawn()
