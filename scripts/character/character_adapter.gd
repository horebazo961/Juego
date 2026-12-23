## CharacterAdapter — Puente entre entidades de combate y su representación visual.
## Etapas 08.1 y 14:
##  - Validación estricta del GLB: Skeleton3D con huesos, malla con Skin real cuyos
##    binds y SkeletonPath resuelven al esqueleto, y clips reproducibles.
##  - Máquina de estados lógica de 13 estados (idle, walk, run, sprint, crouch,
##    crouch_walk, aim, fire, reload, switch, grenade, hit, death) mapeada a los
##    clips disponibles con cadenas de alternativa. Nunca falla por un clip ausente.
##  - One-shots (disparo, recarga, cambio, granada, impacto) con duración acotada:
##    vuelven al estado base y nunca bloquean el movimiento indefinidamente.
##  - Anclaje del arma al hueso de la mano (BoneAttachment3D) resuelto por datos.
##  - LOD: lejos se detiene la animación y se apaga la sombra.
##  - Fallback automático a HumanoidRig procedural si la carga o validación falla.
## Regla de arquitectura: la lógica de combate no conoce la malla ni el esqueleto.
class_name CharacterAdapter
extends Node3D

signal death_animation_finished
signal one_shot_finished(logical_name: String)

enum State { IDLE, WALK, RUN, SPRINT, CROUCH, CROUCH_WALK, AIM, FIRE, RELOAD, SWITCH, GRENADE, HIT, DEATH }

const STATE_NAMES: Dictionary = {
	State.IDLE: "idle", State.WALK: "walk", State.RUN: "run", State.SPRINT: "sprint",
	State.CROUCH: "crouch", State.CROUCH_WALK: "crouch_walk", State.AIM: "aim",
	State.FIRE: "fire", State.RELOAD: "reload", State.SWITCH: "switch",
	State.GRENADE: "grenade", State.HIT: "hit", State.DEATH: "death",
}

## Prioridad de estados (mayor = se impone sobre los menores).
const STATE_PRIORITY: Dictionary = {
	State.DEATH: 100, State.HIT: 80, State.GRENADE: 70, State.RELOAD: 65,
	State.SWITCH: 60, State.FIRE: 55, State.AIM: 40, State.CROUCH_WALK: 30,
	State.CROUCH: 28, State.SPRINT: 26, State.RUN: 20, State.WALK: 10, State.IDLE: 0,
}

## Estados que se reproducen una vez y vuelven al estado base.
const ONE_SHOT_STATES: Array = [State.FIRE, State.RELOAD, State.SWITCH, State.GRENADE, State.HIT]
## Tope de seguridad de un one-shot: jamás bloquea más de esto.
const ONE_SHOT_MAX := 4.0
const BASE_BLEND := 0.15
const ONE_SHOT_BLEND := 0.08
## Estados cuya animación es de un solo pase (no bucle).
const ONE_SHOT_LOGICAL: Array = ["fire", "reload", "switch", "grenade", "hit", "death"]

## Alternativas válidas cuando el modelo no trae el clip lógico pedido.
const FALLBACK_CHAINS: Dictionary = {
	"idle": ["idle", "walk", "run"],
	"walk": ["walk", "run", "idle"],
	"run": ["run", "walk", "idle"],
	"sprint": ["sprint", "run", "walk", "idle"],
	"crouch": ["crouch", "idle", "walk"],
	"crouch_walk": ["crouch_walk", "crouch", "walk", "idle"],
	"aim": ["aim", "idle", "walk", "run"],
	"fire": ["fire", "aim", "idle"],
	"reload": ["reload", "aim", "idle"],
	"switch": ["switch", "idle"],
	"grenade": ["grenade", "fire", "aim", "idle"],
	"hit": ["hit", "idle"],
	"death": ["death"],
}

## Alias aceptados por clip lógico (comparación en minúsculas).
const CLIP_ALIASES: Dictionary = {
	"idle": ["idle", "stand", "breathing"],
	"walk": ["walk", "walking"],
	"run": ["run", "running", "jog"],
	"sprint": ["sprint", "running", "run"],
	"crouch": ["crouch", "crouching", "sneak"],
	"crouch_walk": ["crouch_walk", "crouchwalk", "sneak_walk"],
	"aim": ["aim", "aiming", "rifle_aim", "idle_aim"],
	"fire": ["fire", "shoot", "attack", "shot"],
	"reload": ["reload", "reloading", "special"],
	"switch": ["switch", "weapon_switch", "draw"],
	"grenade": ["grenade", "throw", "grenade_throw", "special"],
	"hit": ["hit", "hurt", "damage", "flinch"],
	"death": ["death", "die", "dead", "dying"],
}

## Clips que se mapean de entrada (el resto se resuelve bajo demanda por alias).
const LOGICAL_CLIPS: Array = ["idle", "walk", "run", "aim", "death"]
const SPEED_THRESHOLD := 0.2
const RUN_SPEED_THRESHOLD := 4.5
const DEATH_FALLBACK_DURATION := 0.8
const FALLBACK_DEATH_DURATION := 0.85

## Ruta opcional a una escena empaquetada (.glb / .tscn) con Skeleton3D + Skin + AnimationPlayer.
## Vacía (o inválida) activa el fallback HumanoidRig procedural.
@export var glb_scene_path: String = ""
## Ajustes específicos del asset GLB: escala extra y giro respecto a -Z.
var glb_scale: float = 1.0
var glb_yaw_offset: float = 0.0

var rig: HumanoidRig = null
var glb_instance: Node3D = null
var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var skinned_mesh: MeshInstance3D = null
## Mapa de huesos lógicos (ver BoneResolver) y anclaje del arma.
var bone_map: Dictionary = {}
var weapon_attachment: BoneAttachment3D = null
var class_id := "rifleman"

var _owner_body: CharacterBody3D
var _death_played := false
var _death_emitted := false
var _using_glb := false
var _aiming := false
var _crouching := false
var _sprinting := false
var _state := State.IDLE
var _locomotion_state := State.IDLE
var _current_clip := ""
var _anim_map: Dictionary = {}  # logical_name -> actual clip name
var _configured_clips: Dictionary = {}
var _faction := 0
var _scale := 1.0
var _last_validation_error := ""
var _speed_for_anim := 0.0
## One-shot activo (-1 = ninguno) y tiempo restante.
var _one_shot_state := -1
var _one_shot_left := 0.0
## LOD.
var lod_target: Node3D = null
var lod_distance := 42.0
var shadow_distance := 28.0
var _lod_accum := 0.0
var _lod_paused := false
var _lod_offscreen := false
var _anim_speed := 1.0
## Distancia mínima para pausar la animación por estar fuera del frustum.
var offscreen_distance := 12.0
## Últimos datos de movimiento (para recalcular la locomoción al agacharse/esprintar).
var _last_speed := 0.0
var _last_on_floor := true
## Cachés compartidas entre todas las instancias (Etapa 15): materiales y modelos
## de arma se construyen una vez y se reutilizan; los recursos de malla se comparten.
static var _shared_materials: Dictionary = {}
static var _prop_cache: Dictionary = {}


## Libera las cachés compartidas (al cerrar el mundo) para no dejar recursos vivos.
## Los nodos en caché no están en el árbol: hay que liberarlos a mano.
static func clear_caches() -> void:
	for key in _prop_cache.keys():
		var cached = _prop_cache[key]
		if cached is Node and is_instance_valid(cached):
			(cached as Node).free()
	_prop_cache.clear()
	_shared_materials.clear()


func _ready() -> void:
	lod_distance = float(ProjectSettings.get_setting("wwii/characters/lod_distance", 42.0))
	shadow_distance = float(ProjectSettings.get_setting("wwii/characters/shadow_distance", 28.0))
	offscreen_distance = float(ProjectSettings.get_setting("wwii/characters/offscreen_distance", 12.0))
	set_process(true)


func setup(body: CharacterBody3D, faction: int = HumanoidRig.Faction.AXIS, scale: float = 1.0, preferred_glb_path: String = "", preferred_class: String = "rifleman") -> void:
	_owner_body = body
	_faction = faction
	_scale = scale
	class_id = preferred_class
	if preferred_glb_path != "":
		glb_scene_path = preferred_glb_path

	_clear_visual()
	_reset_state()

	if glb_scene_path != "":
		if not ResourceLoader.exists(glb_scene_path):
			_reject("archivo GLB no encontrado", glb_scene_path)
		elif _try_load_glb(glb_scene_path, scale):
			return

	_activate_procedural_fallback(faction, scale)


func _reset_state() -> void:
	_state = State.IDLE
	_locomotion_state = State.IDLE
	_aiming = false
	_crouching = false
	_sprinting = false
	_death_played = false
	_death_emitted = false
	_one_shot_state = -1
	_one_shot_left = 0.0
	_lod_paused = false
	_last_validation_error = ""


func _clear_visual() -> void:
	if glb_instance and is_instance_valid(glb_instance):
		if glb_instance.get_parent() == self:
			remove_child(glb_instance)
		glb_instance.queue_free()
	glb_instance = null
	if rig and is_instance_valid(rig):
		if rig.get_parent() == self:
			remove_child(rig)
		rig.queue_free()
	rig = null
	anim_player = null
	skeleton = null
	skinned_mesh = null
	weapon_attachment = null
	bone_map = {}
	_using_glb = false
	_current_clip = ""
	_anim_map.clear()
	_configured_clips.clear()


func _reject(reason: String, path: String) -> void:
	_last_validation_error = reason
	push_warning("[CharacterAdapter] GLB rechazado (%s): %s → se usará HumanoidRig procedural" % [reason, path])


func _try_load_glb(path: String, scale: float) -> bool:
	if not ResourceLoader.exists(path):
		_reject("archivo GLB no encontrado", path)
		return false
	var resource: Resource = load(path)
	if not (resource is PackedScene):
		_reject("no carga como PackedScene", path)
		return false

	var scene := resource as PackedScene
	var instance: Node = scene.instantiate()
	if instance == null:
		_reject("no se pudo instanciar la escena", path)
		return false
	if not (instance is Node3D):
		_reject("la raíz no es Node3D", path)
		instance.free()
		return false

	var root := instance as Node3D
	root.scale = Vector3.ONE * (scale * glb_scale)
	root.rotation.y = glb_yaw_offset
	# Añadir al árbol antes de validar: así SkeletonPath y AnimationPlayer.root_node
	# se resuelven igual que en el juego real.
	add_child(root)

	var failure := _validate_and_attach(root)
	if failure != "":
		remove_child(root)
		root.queue_free()
		_reject(failure, path)
		return false

	glb_instance = root
	_using_glb = true
	_configure_clips()
	_apply_state(true)
	_resolve_skeleton_and_attach_weapon()

	var missing: Array = []
	for logical in LOGICAL_CLIPS:
		if not _anim_map.has(logical):
			missing.append(logical)
	print("[CharacterAdapter] GLB aceptado: %s | clips=%s | sin clip (usan alternativa)=%s" % [path, str(_anim_map), str(missing)])
	return true


## Valida el modelo ya añadido al árbol. Devuelve "" si es válido y deja asignados
## skeleton, skinned_mesh, anim_player y _anim_map; si no, devuelve el motivo.
func _validate_and_attach(root: Node3D) -> String:
	var skeletons: Array[Node] = _find_all_of_type(root, "Skeleton3D")
	if skeletons.is_empty():
		return "no contiene Skeleton3D"

	var mesh_result := _find_valid_skinned_mesh(root)
	if not mesh_result.ok:
		return mesh_result.reason

	var players: Array[Node] = _find_all_of_type(root, "AnimationPlayer")
	if players.is_empty():
		return "no contiene AnimationPlayer"

	var chosen_player: AnimationPlayer = null
	var chosen_map: Dictionary = {}
	var anim_failure := "no contiene AnimationPlayer"
	for node in players:
		var ap := node as AnimationPlayer
		if ap.get_node_or_null(ap.root_node) == null:
			anim_failure = "AnimationPlayer.root_node no resuelve (%s)" % str(ap.root_node)
			continue
		var map := _build_anim_map(ap)
		if not (map.has("idle") or map.has("walk") or map.has("run")):
			anim_failure = "sin clips de locomoción reproducibles (idle/walk/run)"
			continue
		chosen_player = ap
		chosen_map = map
		break
	if chosen_player == null:
		return anim_failure

	# Comprobar que el clip puede reproducirse de verdad antes de aceptar el modelo.
	var probe_clip: String = ""
	for logical in LOGICAL_CLIPS:
		if chosen_map.has(logical):
			probe_clip = chosen_map[logical]
			break
	chosen_player.play(probe_clip)
	var plays: bool = chosen_player.is_playing() and chosen_player.current_animation == probe_clip
	chosen_player.stop()
	if not plays:
		return "el clip '%s' no se puede reproducir" % probe_clip

	skeleton = mesh_result.skeleton
	skinned_mesh = mesh_result.mesh
	anim_player = chosen_player
	_anim_map = chosen_map
	return ""


func _find_all_of_type(node: Node, type_name: String) -> Array[Node]:
	var found: Array[Node] = []
	_collect_of_type(node, type_name, found)
	return found


func _collect_of_type(node: Node, type_name: String, out: Array[Node]) -> void:
	if node.get_class() == type_name:
		out.append(node)
	for child in node.get_children():
		_collect_of_type(child, type_name, out)


## Solo acepta MeshInstance3D con Skin real, binds resueltos y SkeletonPath que
## apunte a un Skeleton3D con huesos. Estar junto al esqueleto no basta.
func _find_valid_skinned_mesh(root: Node) -> Dictionary:
	var meshes: Array[Node] = _find_all_of_type(root, "MeshInstance3D")
	if meshes.is_empty():
		return {"ok": false, "reason": "no contiene ningún MeshInstance3D"}
	var last_reason := "ninguna malla tiene Skin real"
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			last_reason = "malla sin recurso Mesh"
			continue
		if mi.skin == null:
			last_reason = "malla sin Skin (no se acepta una malla suelta junto al esqueleto)"
			continue
		if mi.skin.get_bind_count() == 0:
			last_reason = "Skin sin binds"
			continue
		if mi.skeleton == NodePath(""):
			last_reason = "malla con Skin sin SkeletonPath"
			continue
		var resolved: Node = mi.get_node_or_null(mi.skeleton)
		if not (resolved is Skeleton3D):
			last_reason = "el SkeletonPath de la malla (%s) no resuelve a un Skeleton3D" % str(mi.skeleton)
			continue
		var sk := resolved as Skeleton3D
		if sk.get_bone_count() == 0:
			last_reason = "Skeleton3D sin huesos"
			continue
		if not _skin_binds_resolve(mi.skin, sk):
			last_reason = "los binds del Skin no resuelven a huesos del Skeleton3D"
			continue
		return {"ok": true, "mesh": mi, "skeleton": sk}
	return {"ok": false, "reason": last_reason}


func _skin_binds_resolve(skin: Skin, sk: Skeleton3D) -> bool:
	for i in range(skin.get_bind_count()):
		var bone := skin.get_bind_bone(i)
		if bone >= 0:
			if bone >= sk.get_bone_count():
				return false
			continue
		var bone_name := skin.get_bind_name(i)
		if bone_name == &"" or sk.find_bone(bone_name) < 0:
			return false
	return true


func _clip_base(clip: String) -> String:
	var base := clip.to_lower()
	var slash := base.rfind("/")
	if slash >= 0:
		base = base.substr(slash + 1)
	return base


func _build_anim_map(player: AnimationPlayer) -> Dictionary:
	var map: Dictionary = {}
	var clips: PackedStringArray = player.get_animation_list()
	for logical in LOGICAL_CLIPS:
		var clip := _find_clip_for_logical(player, clips, logical)
		if clip != "":
			map[logical] = clip
	return map


func _find_clip_for_logical(player: AnimationPlayer, clips: PackedStringArray, logical: String) -> String:
	var aliases: Array = CLIP_ALIASES.get(logical, [logical])
	# 1) coincidencia exacta; 2) coincidencia por palabra (prefijo/sufijo con separador).
	for pass_index in range(2):
		for clip in clips:
			var base := _clip_base(clip)
			var matches := false
			for alias in aliases:
				if base == alias:
					matches = true
				elif pass_index == 1:
					if base.begins_with(alias + "_") or base.begins_with(alias + "-"):
						matches = true
					elif base.ends_with("_" + alias) or base.ends_with("-" + alias):
						matches = true
				if matches:
					break
			if not matches:
				continue
			var anim := player.get_animation(clip)
			if anim == null or anim.length <= 0.0 or anim.get_track_count() == 0:
				continue
			return clip
	return ""


func _configure_clips() -> void:
	if anim_player == null:
		return
	for logical in _anim_map.keys():
		_configure_clip(String(_anim_map[logical]), String(logical))


func _configure_clip(clip: String, logical: String) -> void:
	if anim_player == null or _configured_clips.has(clip):
		return
	var anim := anim_player.get_animation(clip)
	if anim == null:
		return
	# idle/walk/run/aim/crouch en bucle; disparo, recarga, impacto y muerte, no.
	anim.loop_mode = Animation.LOOP_NONE if ONE_SHOT_LOGICAL.has(logical) else Animation.LOOP_LINEAR
	_configured_clips[clip] = true


# ---------------------------------------------------------------------------
# Resolución de huesos, anclaje del arma y LOD (Etapa 14)
# ---------------------------------------------------------------------------

func _resolve_skeleton_and_attach_weapon() -> void:
	if skeleton == null:
		return
	bone_map = BoneResolver.resolve(skeleton, skinned_mesh)
	_attach_weapon_prop(skeleton, int(bone_map.get("weapon_hand", -1)))


## Crea un BoneAttachment3D en el hueso indicado con un arma low-poly.
func _attach_weapon_prop(target_skeleton: Skeleton3D, bone_idx: int) -> void:
	if target_skeleton == null or bone_idx < 0 or bone_idx >= target_skeleton.get_bone_count():
		return
	var attach := BoneAttachment3D.new()
	attach.name = "AnclajeArma"
	attach.bone_name = target_skeleton.get_bone_name(bone_idx)
	target_skeleton.add_child(attach)
	var prop := _build_weapon_prop(class_id)
	attach.add_child(prop)
	weapon_attachment = attach


## Unidades del modelo por metro: el GLB está en "cm" y se escala 13; el rig procedural en metros.
func _weapon_units_per_meter() -> float:
	if _using_glb:
		return 1.0 / maxf(glb_scale, 0.001)
	return 1.0


## Material compartido por clave: una sola instancia por color/estilo en todo el juego.
static func _shared_material(key: String, color: Color, metallic: float = 0.0, roughness: float = 0.8) -> StandardMaterial3D:
	if _shared_materials.has(key):
		return _shared_materials[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	_shared_materials[key] = mat
	return mat


## El modelo del arma se compone una vez por clase y escala; cada enemigo recibe
## un duplicado que comparte los recursos de malla y material (Etapa 15).
func _build_weapon_prop(preferred_class: String) -> Node3D:
	var k := _weapon_units_per_meter()
	var key := "%s|%d" % [preferred_class, int(round(k * 1000.0))]
	if _prop_cache.has(key):
		var cached: Node3D = _prop_cache[key]
		return cached.duplicate() as Node3D
	var built := _compose_weapon_prop(preferred_class, k)
	_prop_cache[key] = built.duplicate()
	return built


func _compose_weapon_prop(preferred_class: String, k: float) -> Node3D:
	var profile := CharacterModelDB.get_weapon_profile(preferred_class)
	var root := Node3D.new()
	root.name = "ArmaDelEnemigo"
	var wood := _shared_material("gun_wood", Color(0.30, 0.20, 0.12), 0.0, 0.82)
	var metal := _shared_material("gun_metal", Color(0.13, 0.13, 0.14), 0.55, 0.45)
	var length := float(profile.length) * k
	var barrel := float(profile.barrel) * k
	# Culata (madera) detrás de la mano.
	if bool(profile.stock):
		_prop_box(root, wood, Vector3(0.0, 0.0, length * 0.18), Vector3(0.045, 0.075, length * 0.55) * k)
	# Cuerpo del arma.
	_prop_box(root, metal, Vector3(0.0, 0.0, -length * 0.12), Vector3(0.030, 0.048, length * 0.52) * k)
	# Cañón.
	_prop_cyl(root, metal, Vector3(0.0, 0.006, -length * 0.40), 0.014 * k, barrel)
	# Cargador.
	if bool(profile.mag):
		_prop_box(root, metal, Vector3(0.0, -0.045, -length * 0.06), Vector3(0.026, 0.085, 0.05) * k)
	# Mira telescópica.
	if bool(profile.scope):
		_prop_cyl(root, metal, Vector3(0.0, 0.032, -length * 0.10), 0.013 * k, 0.16 * k, true)
	# Bípode.
	if bool(profile.bipod):
		for s in [-1.0, 1.0]:
			_prop_box(root, metal, Vector3(float(s) * 0.02, -0.06, -length * 0.34), Vector3(0.008, 0.11, 0.008) * k)
	return root


func _prop_box(parent: Node3D, mat: Material, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _prop_cyl(parent: Node3D, mat: Material, pos: Vector3, radius: float, length: float, horizontal_scope: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 6
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	# El cilindro nace vertical: se tumba para cañones y miras.
	mi.rotation.x = PI * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func get_bone_map() -> Dictionary:
	return bone_map


## Posición global de un hueso lógico ("head", "spine", "weapon_hand"...).
## Vector3.ZERO si no hay esqueleto o el hueso no se identificó.
func get_bone_world_position(key: String) -> Vector3:
	if skeleton == null or not bone_map.has(key):
		return Vector3.ZERO
	var idx := int(bone_map[key])
	if idx < 0 or idx >= skeleton.get_bone_count():
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(idx).origin


## Posición global de la cabeza (para zonas de impacto). Cae a la parte alta de
## la cápsula si el modelo no expone esqueleto.
func get_head_world_position() -> Vector3:
	var p := get_bone_world_position("head")
	if p != Vector3.ZERO:
		return p
	return global_position + Vector3(0.0, 1.65, 0.0)


func has_weapon_attachment() -> bool:
	return weapon_attachment != null and is_instance_valid(weapon_attachment)


func get_weapon_attachment() -> BoneAttachment3D:
	return weapon_attachment


func set_lod_target(target: Node3D) -> void:
	lod_target = target


func get_lod_paused() -> bool:
	return _lod_paused


func _update_lod(delta: float) -> void:
	_lod_accum += delta
	if _lod_accum < 0.25:
		return
	_lod_accum = 0.0
	if lod_target == null or not is_instance_valid(lod_target) or anim_player == null:
		return
	var d := global_position.distance_to(lod_target.global_position)
	# Fuera del frustum de la cámara del jugador (y no muy cerca) también se
	# pausa la animación: no se gasta CPU en personajes que no se ven.
	var camera := _resolve_view_camera()
	var offscreen := camera != null and not camera.is_position_in_frustum(global_position + Vector3(0.0, 1.0, 0.0))
	_lod_offscreen = offscreen
	var should_pause := d > lod_distance or (offscreen and d > offscreen_distance)
	if should_pause != _lod_paused:
		_lod_paused = should_pause
		_apply_playback_speed()
	if skinned_mesh:
		skinned_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if d > shadow_distance \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Cámara del jugador (el objetivo LOD suele ser el jugador y expone `camera`).
func _resolve_view_camera() -> Camera3D:
	if lod_target != null and is_instance_valid(lod_target):
		var cam = lod_target.get("camera")
		if cam is Camera3D and (cam as Camera3D).is_inside_tree():
			return cam as Camera3D
	return null


func is_offscreen() -> bool:
	return _lod_offscreen


func _apply_playback_speed() -> void:
	if anim_player == null:
		return
	anim_player.speed_scale = 0.0 if _lod_paused else _anim_speed


# ---------------------------------------------------------------------------
# Estado lógico
# ---------------------------------------------------------------------------

func _resolve_target_state() -> int:
	if _death_played:
		return State.DEATH
	if _one_shot_state >= 0:
		return _one_shot_state
	if _aiming:
		return State.AIM
	return _locomotion_state


func _refresh_state() -> int:
	_state = _resolve_target_state()
	return _state


func _resolve_clip(logical: String) -> String:
	if _anim_map.has(logical):
		return String(_anim_map[logical])
	# Búsqueda por alias ANTES de la cadena: permite usar Attack/Special/Hit sin
	# añadirlos al mapa fijo de core clips.
	if anim_player != null:
		var aliases: Array = CLIP_ALIASES.get(logical, [logical])
		for alias in aliases:
			for clip in anim_player.get_animation_list():
				var base := _clip_base(clip)
				if base == String(alias) or base.begins_with(String(alias) + "_") or base.ends_with("_" + String(alias)):
					_configure_clip(clip, logical)
					return clip
	for candidate in FALLBACK_CHAINS.get(logical, [logical]):
		if _anim_map.has(String(candidate)):
			return String(_anim_map[String(candidate)])
	return ""


func _apply_state(force: bool = false) -> void:
	var target := _resolve_target_state()
	_state = target
	if not _using_glb or anim_player == null:
		return
	var logical := String(STATE_NAMES[target])
	var clip := _resolve_clip(logical)
	if clip == "":
		return
	if not force and clip == _current_clip and anim_player.is_playing():
		return  # evita reiniciar la misma animación cada frame
	var blend := ONE_SHOT_BLEND if ONE_SHOT_STATES.has(target) else BASE_BLEND
	anim_player.play(clip, blend)
	_current_clip = clip
	_anim_speed = _speed_for_state(target)
	_apply_playback_speed()


## Sincroniza la velocidad de reproducción con el desplazamiento (menos patinaje de pies).
func _speed_for_state(target: int) -> float:
	match target:
		State.WALK:
			return clampf(_speed_for_anim / 2.0, 0.65, 1.5)
		State.RUN:
			return clampf(_speed_for_anim / 5.0, 0.7, 1.6)
		State.SPRINT:
			return clampf(_speed_for_anim / 6.5, 0.8, 1.6)
		State.CROUCH_WALK:
			return clampf(_speed_for_anim / 1.6, 0.6, 1.2)
	return 1.0


func sync_locomotion(delta: float, vel: Vector3, on_floor: bool) -> void:
	if _death_played:
		return
	var horizontal := Vector3(vel.x, 0.0, vel.z)
	_last_speed = horizontal.length()
	_last_on_floor = on_floor
	var next_loco := _compute_locomotion()
	var changed := next_loco != _locomotion_state
	_locomotion_state = next_loco
	_speed_for_anim = _last_speed

	if _using_glb:
		# Mientras apunta o hay un one-shot, la animación base no sobrescribe.
		if changed:
			_apply_state()
		else:
			_anim_speed = _speed_for_state(_resolve_target_state())
			_apply_playback_speed()
	elif rig:
		if _aiming:
			_refresh_state()
			return  # el rig procedural conserva la pose de apuntado
		rig.update_locomotion(delta, _last_speed, _last_on_floor and _last_speed > SPEED_THRESHOLD)
		_refresh_state()


## Locomoción lógica según los últimos datos de movimiento y el estado de agachado/esprint.
func _compute_locomotion() -> int:
	var moving := _last_on_floor and _last_speed > SPEED_THRESHOLD
	if moving:
		if _crouching:
			return State.CROUCH_WALK
		if _sprinting and _last_speed > RUN_SPEED_THRESHOLD:
			return State.SPRINT
		if _last_speed > RUN_SPEED_THRESHOLD:
			return State.RUN
		return State.WALK
	return State.CROUCH if _crouching else State.IDLE


func _recompute_locomotion() -> void:
	var next := _compute_locomotion()
	if next == _locomotion_state:
		return
	_locomotion_state = next
	_apply_state()


func set_crouch(on: bool) -> void:
	if _crouching == on:
		return
	_crouching = on
	_recompute_locomotion()
	_apply_state()


func set_sprinting(on: bool) -> void:
	if _sprinting == on:
		return
	_sprinting = on
	_recompute_locomotion()
	_apply_state()


func play_aim(aiming: bool) -> void:
	if _death_played:
		return
	if _aiming == aiming:
		return
	_aiming = aiming
	if _using_glb:
		_apply_state()
	elif rig:
		rig.play_aim_pose(aiming)
		_refresh_state()


## Dispara un estado de un solo pase (fire/reload/switch/grenade/hit).
## `duration` > 0 fija su duración (p. ej. la recarga real del arma).
func play_one_shot(target: int, duration: float = -1.0) -> void:
	if _death_played or not ONE_SHOT_STATES.has(target):
		return
	_one_shot_state = target
	var cap := ONE_SHOT_MAX
	if duration > 0.0:
		_one_shot_left = clampf(duration, 0.15, cap)
	else:
		var clip := _resolve_clip(String(STATE_NAMES[target]))
		var length := 0.5
		if clip != "" and anim_player != null:
			var anim := anim_player.get_animation(clip)
			if anim != null:
				length = anim.length
		_one_shot_left = clampf(length, 0.2, cap)
	_apply_state(true)


func play_fire() -> void:
	play_one_shot(State.FIRE)


func play_reload(duration: float = -1.0) -> void:
	play_one_shot(State.RELOAD, duration)


func play_switch() -> void:
	play_one_shot(State.SWITCH, 0.3)


func play_grenade() -> void:
	play_one_shot(State.GRENADE, 0.7)


func play_hit() -> void:
	if _death_played:
		return
	play_one_shot(State.HIT, 0.35)


## Corta el one-shot actual (cambio de arma, cancelación de recarga...).
func cancel_one_shot() -> void:
	if _one_shot_state < 0:
		return
	_one_shot_state = -1
	_one_shot_left = 0.0
	_apply_state(true)


func is_one_shot_active() -> bool:
	return _one_shot_state >= 0


func get_one_shot() -> String:
	if _one_shot_state < 0:
		return ""
	return String(STATE_NAMES[_one_shot_state])


func _process(delta: float) -> void:
	if _one_shot_state >= 0:
		_one_shot_left -= delta
		if _one_shot_left <= 0.0:
			var finished := String(STATE_NAMES[_one_shot_state])
			_one_shot_state = -1
			one_shot_finished.emit(finished)
			_apply_state(true)
	if _using_glb:
		_update_lod(delta)


func play_death() -> void:
	if _death_played:
		return
	_death_played = true  # bloquea cualquier transición posterior
	_aiming = false
	_one_shot_state = -1
	_one_shot_left = 0.0
	_state = State.DEATH
	var duration := DEATH_FALLBACK_DURATION

	if _using_glb and anim_player != null:
		var clip := _resolve_clip("death")
		if clip != "":
			anim_player.play(clip, 0.1)
			_current_clip = clip
			var anim := anim_player.get_animation(clip)
			if anim != null:
				duration = maxf(anim.length, 0.4)
		# Sin clip de muerte: se conserva la pose actual y se espera una duración segura.
	elif rig != null:
		rig.set_animation_state("death")
		duration = FALLBACK_DEATH_DURATION

	if not is_inside_tree():
		_emit_death_finished()
		return
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(self):
		_emit_death_finished()


func _emit_death_finished() -> void:
	if _death_emitted:
		return
	_death_emitted = true
	death_animation_finished.emit()


func get_rig() -> HumanoidRig:
	return rig


func is_using_glb() -> bool:
	return _using_glb


## Nombres lógicos de animación resueltos por el modelo (claves de _anim_map).
func get_available_clips() -> Array:
	return _anim_map.keys()


## Copia del mapa lógico → clip real (vacío si se usa HumanoidRig).
func get_available_animations() -> Dictionary:
	return _anim_map.duplicate()


func get_last_validation_error() -> String:
	return _last_validation_error


func get_state_name() -> String:
	return String(STATE_NAMES.get(_state, "idle"))


func get_current_clip() -> String:
	return _current_clip


func is_aiming() -> bool:
	return _aiming


func is_crouching() -> bool:
	return _crouching


func is_dead() -> bool:
	return _death_played


func get_state_priority(state_name: String) -> int:
	for st in STATE_NAMES.keys():
		if STATE_NAMES[st] == state_name:
			return int(STATE_PRIORITY[st])
	return -1


## Todos los estados lógicos y el clip (o alternativa) que usaría el modelo actual.
func describe_animation_coverage() -> Dictionary:
	var out: Dictionary = {}
	for st in STATE_NAMES.keys():
		var logical := String(STATE_NAMES[st])
		var clip := _resolve_clip(logical) if anim_player != null else ""
		out[logical] = clip
	return out


func _activate_procedural_fallback(faction: int, scale: float) -> void:
	rig = HumanoidRig.new()
	rig.faction = faction as HumanoidRig.Faction
	rig.body_scale = scale
	rig.position = Vector3.ZERO
	add_child(rig)
	_using_glb = false
	_state = State.IDLE
	print("[CharacterAdapter] Using procedural HumanoidRig fallback (faction=%d)" % faction)
	# También el fallback lleva arma anclada a la mano (por nombre de hueso convencional).
	if rig.skeleton != null:
		bone_map = BoneResolver.resolve(rig.skeleton, null)
		_attach_weapon_prop(rig.skeleton, int(bone_map.get("weapon_hand", -1)))
