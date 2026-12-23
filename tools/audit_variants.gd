## tools/audit_variants.gd — Métricas reales de cada variante de personaje (Etapa 18).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/audit_variants.gd
## Imprime por GLB: superficies (materiales), vértices, triángulos, AABB, huesos y clips.
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	print("=== MÉTRICAS DE VARIANTES ===")
	var total_v := 0
	var total_t := 0
	for path in CharacterVariantDB.all_paths():
		var inst: Node = (load(String(path)) as PackedScene).instantiate()
		get_root().add_child(inst)
		var mesh: MeshInstance3D = _find_type(inst, "MeshInstance3D")
		var skeleton: Skeleton3D = _find_type(inst, "Skeleton3D")
		var anim: AnimationPlayer = _find_type(inst, "AnimationPlayer")
		var verts := 0
		var tris := 0
		var surfaces := 0
		if mesh != null and mesh.mesh != null:
			surfaces = mesh.mesh.get_surface_count()
			for s in range(surfaces):
				var arrays: Array = mesh.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				verts += v.size()
				var idx = arrays[Mesh.ARRAY_INDEX]
				tris += (idx.size() / 3) if idx != null else (v.size() / 3)
		var aabb: AABB = mesh.get_aabb() if mesh != null else AABB()
		print("%-58s sup=%d verts=%5d tris=%5d alto=%.4f huesos=%d clips=%d" % [
			String(path).replace("res://assets/characters/", ""),
			surfaces, verts, tris, aabb.size.y,
			skeleton.get_bone_count() if skeleton != null else 0,
			anim.get_animation_list().size() if anim != null else 0])
		total_v += verts
		total_t += tris
		inst.queue_free()
		await process_frame
	print("TOTAL: %d vértices, %d triángulos en las %d variantes" % [total_v, total_t, CharacterVariantDB.count()])
	quit(0)


func _find_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for c in node.get_children():
		var found := _find_type(c, type_name)
		if found != null:
			return found
	return null
