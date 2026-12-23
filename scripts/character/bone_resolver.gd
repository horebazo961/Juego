class_name BoneResolver
extends RefCounted
## Identifica huesos lógicos de un esqueleto humano (Etapa 14).
##
## Dos estrategias, en este orden:
## 1. Nombres convencionales (Mixamo, Godot, Blender, HumanoidRig del proyecto).
## 2. Deducción por los pesos del skin: la cabeza es el hueso cuyo centro de
##    vértices está más alto; las manos son los dos huesos con mayor |x| en la
##    mitad superior; la columna es el hueso de mayor peso restante.
##
## Así funciona con modelos cuyos huesos tienen nombres ofuscados sin depender
## de ningún nombre concreto.

const HEAD_NAMES: Array = ["Head", "head", "mixamorig:Head", "Bip01 Head", "head_1"]
const SPINE_NAMES: Array = ["Spine2", "Chest", "Spine", "spine", "mixamorig:Spine2", "mixamorig:Spine1", "Bip01 Spine1"]
const HIPS_NAMES: Array = ["Hips", "hip", "mixamorig:Hips", "Bip01 Pelvis"]
const HAND_R_NAMES: Array = ["RightHand", "hand_r", "mixamorig:RightHand", "Hand.R", "Bip01 R Hand", "hand_right"]
const HAND_L_NAMES: Array = ["LeftHand", "hand_l", "mixamorig:LeftHand", "Hand.L", "Bip01 L Hand", "hand_left"]


## Devuelve {"head", "spine", "hips", "hand_right", "hand_left", "weapon_hand"} con
## índices de hueso (-1 si no se pudo identificar) y "source" (nombres/pesos/mixto).
static func resolve(skeleton: Skeleton3D, mesh: MeshInstance3D = null) -> Dictionary:
	var out := {
		"head": _by_names(skeleton, HEAD_NAMES),
		"spine": _by_names(skeleton, SPINE_NAMES),
		"hips": _by_names(skeleton, HIPS_NAMES),
		"hand_right": _by_names(skeleton, HAND_R_NAMES),
		"hand_left": _by_names(skeleton, HAND_L_NAMES),
		"weapon_hand": -1,
		"source": "names",
	}
	var named_found := int(out.head) >= 0 or int(out.spine) >= 0 or int(out.hand_right) >= 0
	var missing := int(out.head) < 0 or int(out.spine) < 0 or int(out.hand_right) < 0 or int(out.hand_left) < 0
	if missing and mesh != null:
		var inferred := _by_weights(skeleton, mesh)
		if int(out.head) < 0:
			out.head = inferred.head
		if int(out.spine) < 0:
			out.spine = inferred.spine
		if int(out.hips) < 0:
			out.hips = inferred.hips
		if int(out.hand_right) < 0:
			out.hand_right = inferred.hand_right
		if int(out.hand_left) < 0:
			out.hand_left = inferred.hand_left
	out.source = "names" if not missing else ("mixed" if named_found else "weights")
	# La mano del arma: la derecha si existe (convención del proyecto), si no la que haya.
	out.weapon_hand = int(out.hand_right)
	if int(out.weapon_hand) < 0:
		out.weapon_hand = int(out.hand_left)
	return out


static func _by_names(skeleton: Skeleton3D, names: Array) -> int:
	for n in names:
		var idx := skeleton.find_bone(String(n))
		if idx >= 0:
			return idx
	return -1


## Centro de vértices y peso acumulado por hueso del skin.
static func bone_weight_stats(mesh: MeshInstance3D) -> Dictionary:
	var stats: Dictionary = {}
	if mesh == null or mesh.mesh == null:
		return stats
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
				var entry: Dictionary = stats.get(bi, {"sum": Vector3.ZERO, "weight": 0.0})
				entry.sum = (entry.sum as Vector3) + verts[vi] * w
				entry.weight = float(entry.weight) + w
				stats[bi] = entry
	var out: Dictionary = {}
	for bi in stats.keys():
		var e: Dictionary = stats[bi]
		var w := maxf(float(e.weight), 0.0001)
		out[int(bi)] = {"centroid": (e.sum as Vector3) / w, "weight": float(e.weight)}
	return out


static func _by_weights(skeleton: Skeleton3D, mesh: MeshInstance3D) -> Dictionary:
	var out := {"head": -1, "spine": -1, "hips": -1, "hand_right": -1, "hand_left": -1}
	var stats := bone_weight_stats(mesh)
	if stats.is_empty():
		return out
	var total := 0.0
	var min_y := INF
	var max_y := -INF
	for bi in stats.keys():
		var c: Vector3 = stats[bi].centroid
		total += float(stats[bi].weight)
		min_y = minf(min_y, c.y)
		max_y = maxf(max_y, c.y)
	var height := maxf(max_y - min_y, 0.001)
	# Cabeza: el centro más alto con peso significativo.
	var head := -1
	var head_y := -INF
	for bi in stats.keys():
		var c: Vector3 = stats[bi].centroid
		if float(stats[bi].weight) < total * 0.005:
			continue
		if c.y > head_y:
			head_y = c.y
			head = int(bi)
	out.head = head
	# Manos: los dos huesos con mayor |x| por encima de la cintura.
	var lateral: Array = []
	for bi in stats.keys():
		if int(bi) == head:
			continue
		var c: Vector3 = stats[bi].centroid
		if c.y < min_y + height * 0.40:
			continue
		lateral.append({"idx": int(bi), "x": absf(c.x), "weight": float(stats[bi].weight)})
	lateral.sort_custom(func(a, b): return float(a.x) > float(b.x))
	if lateral.size() >= 1:
		var first: Dictionary = lateral[0]
		out.hand_right = int(first.idx)
		if lateral.size() >= 2:
			var second: Dictionary = lateral[1]
			out.hand_left = int(second.idx)
			# La "mano derecha" es la que más vértices influye (suele sostener el arma).
			if float(second.weight) > float(first.weight):
				out.hand_right = int(second.idx)
				out.hand_left = int(first.idx)
	# Columna: el hueso de mayor peso que no sea cabeza ni manos.
	var spine := -1
	var spine_w := -INF
	for bi in stats.keys():
		if int(bi) == int(out.head) or int(bi) == int(out.hand_right) or int(bi) == int(out.hand_left):
			continue
		if float(stats[bi].weight) > spine_w:
			spine_w = float(stats[bi].weight)
			spine = int(bi)
	out.spine = spine
	if spine >= 0:
		var parent := skeleton.get_bone_parent(spine)
		out.hips = parent if parent >= 0 else spine
	return out
