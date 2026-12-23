class_name WeaponVisual
extends Node3D
## Representación visual de un arma, independiente de su lógica (Etapa 19).
##
## Se engancha al hueso de la mano del CharacterAdapter (BoneAttachment3D) y
## muestra el GLB del arma según WeaponModelDB. Cambiar `swap_model()` no
## modifica estadísticas, munición ni disparo: esos viven en InventoryComponent,
## WeaponModSystem y el controlador del personaje.
##
## Si el GLB no existe o no carga, cae a una representación procedural mínima y
## lo deja registrado en `last_error`: nunca rompe la partida.

var item_id := ""
var model_path := ""
var weapon_instance: Node3D
var last_error := ""
## Compensación de escala del esqueleto al que se engancha (p. ej. 1/17.3 si
## el GLB del personaje se escala 17.3 para medir 1,8 m). El arma se modela a
## escala humana real y hereda la escala del hueso: hay que compensarla.
var base_scale := 1.0
var _attachment: Node3D


## Engancha la visual a un nodo (normalmente BoneAttachment3D del arma).
func attach_to(parent: Node3D) -> void:
	_attachment = parent
	if _attachment != null and is_instance_valid(_attachment):
		_attachment.add_child(self)


## Cambia el arma mostrada. Devuelve true si hay modelo real cargado.
func setup(new_item_id: String) -> bool:
	item_id = new_item_id
	var entry := WeaponModelDB.for_item(item_id)
	model_path = String(entry.path)
	_clear()
	if model_path == "":
		last_error = "sin modelo propio: representación procedural"
		_build_procedural()
		return false
	if not ResourceLoader.exists(model_path):
		last_error = "GLB no encontrado: %s" % model_path
		_build_procedural()
		return false
	var scene := load(model_path) as PackedScene
	if scene == null:
		last_error = "GLB no cargable: %s" % model_path
		_build_procedural()
		return false
	weapon_instance = scene.instantiate() as Node3D
	if weapon_instance == null:
		last_error = "GLB sin raíz Node3D: %s" % model_path
		_build_procedural()
		return false
	weapon_instance.scale = Vector3.ONE * float(entry.get("scale", 1.0)) * base_scale
	weapon_instance.position = entry.get("grip_offset", Vector3.ZERO)
	add_child(weapon_instance)
	last_error = ""
	return true


## Sustituye solo el modelo visible conservando `item_id` y la lógica asociada.
func swap_model(new_path: String) -> bool:
	if not ResourceLoader.exists(new_path):
		last_error = "GLB no encontrado: %s" % new_path
		return false
	var scene := load(new_path) as PackedScene
	if scene == null:
		last_error = "GLB no cargable: %s" % new_path
		return false
	_clear()
	weapon_instance = scene.instantiate() as Node3D
	if weapon_instance == null:
		last_error = "GLB sin raíz Node3D: %s" % new_path
		_build_procedural()
		return false
	weapon_instance.scale = Vector3.ONE * base_scale
	model_path = new_path
	add_child(weapon_instance)
	last_error = ""
	return true


func has_real_model() -> bool:
	return weapon_instance != null and is_instance_valid(weapon_instance) and last_error == ""


func _clear() -> void:
	if weapon_instance != null and is_instance_valid(weapon_instance):
		weapon_instance.queue_free()
	weapon_instance = null


## Fallback mínimo: una caja alargada (nunca es arte final, solo continuidad).
func _build_procedural() -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.08, 0.12, 0.7)
	mesh_instance.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.2, 0.18)
	mat.metallic = 0.6
	mat.roughness = 0.5
	mesh_instance.material_override = mat
	weapon_instance = mesh_instance
	add_child(mesh_instance)
