class_name PlayerBody
extends Node3D
## Cuerpo humanoide 3D del jugador (Etapa 15).
##
## - Usa el mismo CharacterAdapter de los enemigos (Skeleton3D + Skin reales,
##   máquina de estados y anclaje del arma).
## - Se sincroniza SOLO en yaw con `cam_pivot`: la cámara nunca depende de la
##   animación del cuerpo ni el cuerpo gira al jugador.
## - Vive en una capa visual propia y la cámara FPS la excluye: no se ven
##   partes deformadas del propio cuerpo en primera persona (la vista FPS usa
##   FirstPersonArms).
## - Al morir reproduce la animación Death y activa una cámara de muerte en
##   tercera persona que sí ve el cuerpo completo.
##
## LIMITACIÓN DECLARADA: el único GLB verificado del repositorio es el Rifleman
## alemán (CC0). Se usa provisionalmente también para el cuerpo del jugador hasta
## tener un modelo aliado con licencia verificada.

## Capa de renderizado exclusiva del cuerpo del jugador (bit 2).
const BODY_LAYER := 2

var adapter: CharacterAdapter
var player: CharacterBody3D
var death_camera: Camera3D
var view_camera: Camera3D
## Representación visual del arma equipada, independiente de su lógica (Etapa 19).
var weapon_visual: WeaponVisual
var _dead := false


func setup(p: CharacterBody3D, fps_camera: Camera3D) -> void:
	player = p
	view_camera = fps_camera
	adapter = CharacterAdapter.new()
	adapter.name = "AdaptadorDelCuerpo"
	# El cuerpo del jugador usa su variante del catálogo (Etapa 18) si existe;
	# si no, el modelo base verificado de la campaña.
	var entry := CharacterModelDB.get_entry(HumanoidRig.Faction.AXIS, "rifleman")
	if ResourceLoader.exists(String(CharacterVariantDB.PLAYER.path)):
		entry = CharacterVariantDB.PLAYER
	adapter.glb_scale = float(entry.get("scale", 1.0))
	adapter.glb_yaw_offset = PI
	add_child(adapter)
	adapter.setup(player, HumanoidRig.Faction.AXIS, 1.0, String(entry.get("path", "")), "rifleman")
	adapter.set_lod_target(player)
	# Visual del arma enganchado al hueso de la mano; si no hay anclaje, al adaptador.
	weapon_visual = WeaponVisual.new()
	weapon_visual.name = "VisualDelArma"
	# El hueso vive bajo un esqueleto escalado (glb_scale): compensar para que el
	# arma tenga tamaño humano real.
	weapon_visual.base_scale = 1.0 / maxf(adapter.glb_scale, 0.001)
	var attachment := adapter.get_weapon_attachment()
	if attachment != null:
		weapon_visual.attach_to(attachment)
	else:
		adapter.add_child(weapon_visual)
	# La capa del cuerpo se aplica al FINAL para incluir también el arma de la
	# mano: en primera persona no debe tapar la cámara (arma FPS aparte).
	_apply_body_layer(adapter)
	if view_camera != null:
		exclude_from_camera(view_camera)
	_create_death_camera()


## Cambia el arma mostrada sin tocar estadísticas, munición ni disparo.
func refresh_weapon_visual(item_id: String) -> void:
	if weapon_visual != null and is_instance_valid(weapon_visual):
		weapon_visual.setup(item_id)


## Todos los VisualInstance3D del cuerpo van a la capa propia.
func _apply_body_layer(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = 1 << (BODY_LAYER - 1)
	for child in node.get_children():
		_apply_body_layer(child)


## La cámara FPS no dibuja la capa del cuerpo: sin auto-oclusión ni caras internas.
func exclude_from_camera(cam: Camera3D) -> void:
	cam.cull_mask &= ~(1 << (BODY_LAYER - 1))


func _create_death_camera() -> void:
	death_camera = Camera3D.new()
	death_camera.name = "CamaraDeMuerte"
	death_camera.position = Vector3(0.0, 2.2, 3.6)
	death_camera.rotation.x = deg_to_rad(-22.0)
	death_camera.fov = 70.0
	death_camera.current = false
	add_child(death_camera)


## Sincroniza el cuerpo con el estado del jugador. No toca cam_pivot ni head.
func sync(delta: float) -> void:
	if player == null or adapter == null or _dead:
		return
	var cam_yaw := 0.0
	if player.cam_pivot != null:
		cam_yaw = player.cam_pivot.rotation.y
	rotation.y = lerp_angle(rotation.y, cam_yaw, clampf(delta * 14.0, 0.0, 1.0))
	var ws: WeaponSystem = player.weapon_system
	adapter.play_aim(ws != null and ws.is_ads())
	adapter.set_crouch(bool(player.crouching))
	var hspeed := Vector2(player.velocity.x, player.velocity.z).length()
	adapter.set_sprinting(hspeed > float(player.walk_speed) + 0.3)
	adapter.sync_locomotion(delta, player.velocity, player.is_on_floor())


## Muerte: animación del cuerpo y cambio a la cámara en tercera persona.
func enter_death_view() -> void:
	if _dead:
		return
	_dead = true
	if adapter != null:
		adapter.play_death()
	if death_camera != null:
		death_camera.current = true


func is_dead() -> bool:
	return _dead


func is_using_glb() -> bool:
	return adapter != null and adapter.is_using_glb()
