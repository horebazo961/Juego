class_name FirstPersonArms
extends Node3D
## Brazos y manos en primera persona (Etapa 14).
## Siguen la pose del modelo del arma (balanceo, ADS, retroceso y recarga), de
## modo que las manos quedan siempre pegadas al arma.
##
## LIMITACIÓN DECLARADA: es una representación geométrica provisional (manga,
## muñeca y guante), no un modelo de brazos con skinning. Se sustituirá cuando
## exista un GLB de brazos en primera persona con licencia verificada.

var _camera: Camera3D
var _weapon_system: WeaponSystem
var _arms: Array[Node3D] = []


func setup(cam: Camera3D, ws: WeaponSystem) -> void:
	_camera = cam
	_weapon_system = ws
	_build()


func get_arm_count() -> int:
	return _arms.size()


func _build() -> void:
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.25, 0.29, 0.18)
	sleeve.roughness = 0.9
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.16, 0.12, 0.09)
	glove.roughness = 0.95
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.55, 0.42)
	skin.roughness = 0.8
	_arms.append(_build_arm(1.0, sleeve, glove, skin))
	_arms.append(_build_arm(-1.0, sleeve, glove, skin))


func _build_arm(side: float, sleeve: Material, glove: Material, skin: Material) -> Node3D:
	var arm := Node3D.new()
	arm.name = "BrazoDerecho" if side > 0.0 else "BrazoIzquierdo"
	add_child(arm)
	# Antebrazo (manga), tumbado hacia la cámara.
	var fore := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.045
	cap.height = 0.34
	fore.mesh = cap
	fore.material_override = sleeve
	fore.rotation.x = PI * 0.5
	fore.position = Vector3(float(side) * 0.03, -0.10, 0.20)
	arm.add_child(fore)
	# Muñeca (piel).
	var wrist := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.036
	wm.bottom_radius = 0.036
	wm.height = 0.06
	wrist.mesh = wm
	wrist.material_override = skin
	wrist.rotation.x = PI * 0.5
	wrist.position = Vector3(float(side) * 0.01, -0.045, 0.03)
	arm.add_child(wrist)
	# Mano enguantada.
	var hand := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.075, 0.055, 0.11)
	hand.mesh = hm
	hand.material_override = glove
	arm.add_child(hand)
	# Pulgar.
	var thumb := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.025, 0.03, 0.055)
	thumb.mesh = tm
	thumb.material_override = glove
	thumb.position = Vector3(-float(side) * 0.04, 0.01, -0.01)
	arm.add_child(thumb)
	return arm


func _process(_delta: float) -> void:
	if _weapon_system == null or _arms.size() < 2:
		return
	var data: Dictionary = _weapon_system.get_current_model_data()
	if data.is_empty():
		return
	var root: Node3D = data.get("root")
	if root == null or not root.visible:
		return
	var base := root.transform
	var reload_t := 0.0
	if _weapon_system.is_reloading():
		reload_t = _weapon_system.get_reload_progress()
	var dip := sin(clampf(reload_t, 0.0, 1.0) * PI) if reload_t > 0.0 else 0.0
	# Mano derecha en la empuñadura.
	_arms[0].transform = base * Transform3D(Basis.from_euler(Vector3(0.2, 0.0, 0.1)), Vector3(0.06, -0.05, 0.10))
	# Mano izquierda en el guardamanos; se separa y baja al recargar.
	_arms[1].transform = base * Transform3D(
		Basis.from_euler(Vector3(-0.3 - dip * 0.5, 0.1, -0.2)),
		Vector3(-0.10 - dip * 0.05, -0.02 - dip * 0.12, -0.16 + dip * 0.10))
