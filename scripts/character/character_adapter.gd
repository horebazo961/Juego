## CharacterAdapter — Puente entre entidades de combate y su representación visual.
## Etapa 08.1:
##  - Validación estricta del GLB: Skeleton3D con huesos, malla con Skin real cuyos
##    binds y SkeletonPath resuelven al esqueleto, y clips reproducibles.
##  - Máquina de estados con prioridades: DEATH > AIM > RUN > WALK > IDLE.
##  - Fallback automático a HumanoidRig procedural si la carga o validación falla.
## Regla de arquitectura: la lógica de combate no conoce la malla ni el esqueleto.
class_name CharacterAdapter
extends Node3D

signal death_animation_finished

enum State { IDLE, WALK, RUN, AIM, DEATH }

const STATE_NAMES: Dictionary = {
	State.IDLE: "idle",
	State.WALK: "walk",
	State.RUN: "run",
	State.AIM: "aim",
	State.DEATH: "death",
}

## Prioridad de estados (mayor = se impone sobre los menores).
const STATE_PRIORITY: Dictionary = {
	State.IDLE: 0,
	State.WALK: 1,
	State.RUN: 2,
	State.AIM: 3,
	State.DEATH: 4,
}

## Alternativas válidas cuando el modelo no trae el clip lógico pedido.
const FALLBACK_CHAINS: Dictionary = {
	"idle": ["idle", "walk", "run"],
	"walk": ["walk", "run", "idle"],
	"run": ["run", "walk", "idle"],
	"aim": ["aim", "idle", "walk", "run"],
	"death": ["death"],
}

## Alias aceptados por clip lógico (comparación en minúsculas).
const CLIP_ALIASES: Dictionary = {
	"idle": ["idle", "stand", "breathing"],
	"walk": ["walk", "walking"],
	"run": ["run", "running", "sprint", "jog"],
	"aim": ["aim", "aiming", "rifle_aim", "idle_aim"],
	"death": ["death", "die", "dead", "dying"],
}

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

var _owner_body: CharacterBody3D
var _death_played: bool = false
var _death_emitted: bool = false
var _using_glb: bool = false
var _aiming: bool = false
var _state: int = State.IDLE
var _locomotion_state: int = State.IDLE
var _current_clip: String = ""
var _anim_map: Dictionary = {}  # logical_name -> actual clip name
var _faction: int = 0
var _scale: float = 1.0
var _last_validation_error: String = ""


func setup(body: CharacterBody3D, faction: int = HumanoidRig.Faction.AXIS, scale: float = 1.0, preferred_glb_path: String = "") -> void:
	_owner_body = body
	_faction = faction
	_scale = scale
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
	_death_played = false
	_death_emitted = false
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
	_using_glb = false
	_current_clip = ""
	_anim_map.clear()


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
		var clip: String = _anim_map[logical]
		var anim := anim_player.get_animation(clip)
		if anim == null:
			continue
		# Los clips GLB se importan sin bucle: idle/walk/run/aim deben repetirse; death no.
		anim.loop_mode = Animation.LOOP_NONE if logical == "death" else Animation.LOOP_LINEAR


func _activate_procedural_fallback(faction: int, scale: float) -> void:
	rig = HumanoidRig.new()
	rig.faction = faction as HumanoidRig.Faction
	rig.body_scale = scale
	rig.position = Vector3.ZERO
	add_child(rig)
	_using_glb = false
	_state = State.IDLE
	print("[CharacterAdapter] Using procedural HumanoidRig fallback (faction=%d)" % faction)


# --- Máquina de estados: DEATH > AIM > RUN > WALK > IDLE ---

func _resolve_target_state() -> int:
	if _death_played:
		return State.DEATH
	if _aiming:
		return State.AIM
	return _locomotion_state


func _refresh_state() -> int:
	_state = _resolve_target_state()
	return _state


func _resolve_clip(logical: String) -> String:
	var chain: Array = FALLBACK_CHAINS.get(logical, [logical])
	for candidate in chain:
		if _anim_map.has(candidate):
			return _anim_map[candidate]
	return ""


func _apply_state(force: bool = false) -> void:
	var target := _refresh_state()
	if not _using_glb or anim_player == null:
		return
	var logical: String = STATE_NAMES[target]
	var clip := _resolve_clip(logical)
	if clip == "":
		return
	if not force and clip == _current_clip and anim_player.is_playing():
		return  # evita reiniciar la misma animación cada frame
	anim_player.play(clip)
	_current_clip = clip


func sync_locomotion(delta: float, vel: Vector3, on_floor: bool) -> void:
	if _death_played:
		return
	var horizontal := Vector3(vel.x, 0.0, vel.z)
	var speed := horizontal.length()
	var moving := on_floor and speed > SPEED_THRESHOLD
	var next_loco := State.IDLE
	if moving:
		next_loco = State.RUN if speed > RUN_SPEED_THRESHOLD else State.WALK
	var changed := next_loco != _locomotion_state
	_locomotion_state = next_loco

	if _using_glb:
		# Mientras apunta, la locomoción no sobrescribe AIM (AIM tiene más prioridad).
		if changed:
			_apply_state()
	elif rig:
		if _aiming:
			_refresh_state()
			return  # el rig procedural conserva la pose de apuntado
		rig.update_locomotion(delta, speed, moving)
		_refresh_state()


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


func play_death() -> void:
	if _death_played:
		return
	_death_played = true  # bloquea cualquier transición posterior
	_aiming = false
	_state = State.DEATH
	var duration := DEATH_FALLBACK_DURATION

	if _using_glb and anim_player != null:
		var clip := _resolve_clip("death")
		if clip != "":
			anim_player.play(clip)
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
	return STATE_NAMES.get(_state, "idle")


func get_current_clip() -> String:
	return _current_clip


func is_aiming() -> bool:
	return _aiming


func is_dead() -> bool:
	return _death_played


func get_state_priority(state_name: String) -> int:
	for st in STATE_NAMES.keys():
		if STATE_NAMES[st] == state_name:
			return STATE_PRIORITY[st]
	return -1
