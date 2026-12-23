## tools/audit_character_assets.gd — Auditoría de modelos humanoides (Etapa 14).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/audit_character_assets.gd
## Informa, para cada GLB de assets/models/characters: esqueleto, huesos, mallas con
## Skin real, clips de animación y su duración. No modifica nada.
extends SceneTree

const DIR := "res://assets/models/characters/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	print("=== AUDITORÍA DE PERSONAJES ===")
	# Con un argumento de usuario se audita ese GLB concreto (Etapa 18).
	var user_args := OS.get_cmdline_user_args()
	if not user_args.is_empty():
		_inspect(String(user_args[0]))
		print("=== FIN DE LA AUDITORÍA ===")
		quit(0)
		return
	var files := DirAccess.get_files_at(DIR)
	for file in files:
		if not file.ends_with(".glb"):
			continue
		_inspect(DIR + file)
	print("=== FIN DE LA AUDITORÍA ===")
	quit(0)


func _inspect(path: String) -> void:
	print("\n--- %s ---" % path)
	if not ResourceLoader.exists(path):
		print("  NO EXISTE")
		return
	var res: Resource = load(path)
	if not (res is PackedScene):
		print("  No carga como PackedScene")
		return
	var inst: Node = (res as PackedScene).instantiate()
	get_root().add_child(inst)
	var skeletons: Array = []
	var meshes: Array = []
	var players: Array = []
	_collect(inst, skeletons, meshes, players)
	if skeletons.is_empty():
		print("  SIN Skeleton3D")
	else:
		for sk in skeletons:
			var skel := sk as Skeleton3D
			print("  Skeleton3D '%s': %d huesos" % [skel.name, skel.get_bone_count()])
			for i in range(skel.get_bone_count()):
				var parent := skel.get_bone_parent(i)
				print("    [%d] %s  padre=%d  reposo=%s" % [i, skel.get_bone_name(i), parent, str(skel.get_bone_rest(i).origin)])
	for mi in meshes:
		var m := mi as MeshInstance3D
		var skin_info := "sin skin"
		if m.skin != null:
			skin_info = "Skin con %d binds, skeleton=%s" % [m.skin.get_bind_count(), str(m.skeleton)]
		print("  MeshInstance3D '%s': %s  aabb=%s" % [m.name, skin_info, str(m.get_aabb())])
		_print_bone_centroids(m, skeletons[0] as Skeleton3D if not skeletons.is_empty() else null)
	if players.is_empty():
		print("  SIN AnimationPlayer")
	for ap in players:
		var a := ap as AnimationPlayer
		var clips: PackedStringArray = a.get_animation_list()
		print("  AnimationPlayer '%s': %d clips" % [a.name, clips.size()])
		for clip in clips:
			var anim := a.get_animation(clip)
			if anim == null:
				continue
			var animated: Array = []
			for tr in range(anim.get_track_count()):
				var track_path := str(anim.track_get_path(tr))
				var bone := track_path.split(":")[-1]
				if not animated.has(bone):
					animated.append(bone)
			print("    - %s (%.2fs) anima: %s" % [clip, anim.length, ", ".join(animated)])
	inst.queue_free()


func _collect(node: Node, skeletons: Array, meshes: Array, players: Array) -> void:
	if node is Skeleton3D:
		skeletons.append(node)
	elif node is MeshInstance3D:
		meshes.append(node)
	elif node is AnimationPlayer:
		players.append(node)
	for c in node.get_children():
		_collect(c, skeletons, meshes, players)


## Centroide (y peso total) de los vértices influidos por cada hueso del skin.
## Sirve para identificar huesos con nombres ofuscados: manos = extremos
## laterales, cabeza = arriba, pies = abajo.
func _print_bone_centroids(mesh: MeshInstance3D, skeleton: Skeleton3D) -> void:
	if mesh.mesh == null or skeleton == null:
		return
	var sums: Dictionary = {}
	var weights: Dictionary = {}
	for s in range(mesh.mesh.get_surface_count()):
		var arr: Array = mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones = arr[Mesh.ARRAY_BONES]
		var wts = arr[Mesh.ARRAY_WEIGHTS]
		if bones == null or wts == null:
			continue
		var stride: int = bones.size() / maxi(verts.size(), 1)
		for vi in range(verts.size()):
			for k in range(stride):
				var bi: int = int(bones[vi * stride + k])
				var w: float = float(wts[vi * stride + k])
				if w <= 0.0:
					continue
				sums[bi] = sums.get(bi, Vector3.ZERO) + verts[vi] * w
				weights[bi] = float(weights.get(bi, 0.0)) + w
	for bi in sums.keys():
		if int(bi) < 0 or int(bi) >= skeleton.get_bone_count():
			continue
		var centroid: Vector3 = (sums[bi] as Vector3) / maxf(float(weights[bi]), 0.0001)
		print("    hueso %d (%s): centroide=%s peso=%.1f" % [bi, skeleton.get_bone_name(int(bi)), str(centroid), float(weights[bi])])
