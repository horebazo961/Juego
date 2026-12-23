class_name FirstPersonArms
extends Node3D
## Brazos y manos en primera persona (Etapas 14-15).
##
## El modelo de cada arma (WeaponModels) ya trae manos enguantadas con su muñeca y
## un tramo corto de manga. Este nodo COMPLETA esos brazos: para cada mano crea una
## extensión de manga que se orienta y estira desde la muñeca hasta el hombro
## (fuera del encuadre, abajo a los lados), de modo que no hay brazos flotantes ni
## manos duplicadas y los brazos desaparecen por el borde inferior de la pantalla.
##
## Las manos heredan la pose del arma: balanceo, ADS, retroceso, recarga y cambio.
##  - ADS: los hombros se acercan al eje de la mira.
##  - Retroceso: se acumula un pequeño culatazo informativo (la pose la da el arma).
##  - Cambio de arma: los hombros bajan durante la transición.
##
## LIMITACIÓN DECLARADA: la manga es geometría provisional (cápsula), no un
## modelo de brazos con skinning. Las manos sí son parte del modelo del arma.

const FOREARM_RADIUS := 0.031
## Hombros en espacio de cámara: abajo y a los lados, fuera del encuadre.
const SHOULDER_R := Vector3(0.30, -0.42, 0.22)
const SHOULDER_L := Vector3(-0.30, -0.42, 0.22)
## Color de la manga (coincide con "sleeve" de WeaponModels).
const SLEEVE_COLOR := Color(0.19, 0.21, 0.14)

var _camera: Camera3D
var _weapon_system: WeaponSystem
var _arms: Array[Node3D] = []
var _sleeves: Array[MeshInstance3D] = []
var _ads_blend := 0.0
var _switch_dip := 0.0
var _kick := Vector3.ZERO


func setup(cam: Camera3D, ws: WeaponSystem) -> void:
	_camera = cam
	_weapon_system = ws
	if _weapon_system != null and _weapon_system.has_signal("recoil_applied"):
		_weapon_system.recoil_applied.connect(_on_recoil)
	_build()


func get_arm_count() -> int:
	return _arms.size()


## Culatazo acumulado (0 = sin retroceso pendiente). Para pruebas.
func get_kick_amount() -> float:
	return _kick.length()


## Mezcla hacia la pose de apuntado (0 = cadera, 1 = ADS). Para pruebas.
func get_ads_blend() -> float:
	return _ads_blend


## Transformación (espacio de cámara) de la extensión de manga de un brazo.
func get_arm_transform(index: int) -> Transform3D:
	if index < 0 or index >= _arms.size():
		return Transform3D.IDENTITY
	return _arms[index].transform


func _on_recoil(pitch: float, _yaw: float, kick: float) -> void:
	_kick += Vector3(0.0, absf(pitch) * 3.0, kick * 1.2)


func _build() -> void:
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = SLEEVE_COLOR
	sleeve.roughness = 0.95
	for i in range(2):
		var arm := Node3D.new()
		arm.name = "BrazoDerecho" if i == 0 else "BrazoIzquierdo"
		add_child(arm)
		_arms.append(arm)
		var mesh := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = FOREARM_RADIUS
		cap.height = 0.30
		cap.radial_segments = 8
		cap.rings = 2
		mesh.mesh = cap
		mesh.material_override = sleeve
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(mesh)
		_sleeves.append(mesh)


func _process(delta: float) -> void:
	if _weapon_system == null or _arms.size() < 2:
		return
	var data: Dictionary = _weapon_system.get_current_model_data()
	if data.is_empty():
		return
	var root: Node3D = data.get("root")
	if root == null or not root.visible:
		return
	var right_hand: Node3D = data.get("right_hand")
	var left_hand: Node3D = data.get("left_hand")
	if right_hand == null or left_hand == null:
		return

	_ads_blend = lerpf(_ads_blend, 1.0 if _weapon_system.is_ads() else 0.0, clampf(delta * 10.0, 0.0, 1.0))
	_switch_dip = lerpf(_switch_dip, 1.0 if _weapon_system.is_switching() else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_kick = _kick.lerp(Vector3.ZERO, clampf(delta * 9.0, 0.0, 1.0))

	var base := root.transform
	# Hombros: en ADS se acercan al centro y suben un poco; al cambiar de arma bajan.
	var shoulder_r := SHOULDER_R.lerp(Vector3(0.20, -0.34, 0.18), _ads_blend)
	var shoulder_l := SHOULDER_L.lerp(Vector3(-0.20, -0.34, 0.18), _ads_blend)
	shoulder_r.y -= _switch_dip * 0.20
	shoulder_l.y -= _switch_dip * 0.20

	_place_sleeve(0, base * right_hand.transform, shoulder_r)
	_place_sleeve(1, base * left_hand.transform, shoulder_l)


## Ancla la manga en la muñeca y la orienta/estira hacia el hombro.
func _place_sleeve(index: int, wrist: Transform3D, shoulder: Vector3) -> void:
	var arm := _arms[index]
	arm.transform = Transform3D(wrist.basis, wrist.origin)
	var shoulder_local := arm.transform.affine_inverse() * shoulder
	var dir := shoulder_local.normalized()
	var dist := shoulder_local.length()
	var mesh := _sleeves[index]
	var cap := mesh.mesh as CapsuleMesh
	if cap != null:
		# Solapa con el tramo de manga del modelo del arma.
		cap.height = maxf(dist, 0.1) + 0.06
	mesh.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, dir)) if dir.length() > 0.001 else Basis.IDENTITY,
		shoulder_local * 0.5)
