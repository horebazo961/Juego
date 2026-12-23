class_name LevelBuilder
extends Node3D
## Construye la calle europea de combate de WWII Combat (Etapa 08.2).
## - Geometría fusionada por material en un ArrayMesh por material (SurfaceTool):
##   muchas piezas visuales con muy pocas draw calls.
## - Colisiones simples (cajas) agrupadas en un único StaticBody3D.
## - Texturas CC0 1K de Poly Haven (ver assets/textures/world/CREDITS.md).
## - Sin luces dinámicas salvo el sol con sombras; sin scripts por objeto.

const TEX_DIR := "res://assets/textures/world/"
const FACADE_X := 9.8
const BUILDING_DEPTH := 6.4
const STREET_HALF := 5.4
const SIDEWALK_HALF := 9.3

const FACES: Array = [
	[[4, 5, 6, 7], Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	[[1, 0, 3, 2], Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	[[5, 1, 2, 6], Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[[0, 4, 7, 3], Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[[7, 6, 2, 3], Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	[[0, 1, 5, 4], Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
]

static var _templates: Dictionary = {}

var _surfaces: Dictionary = {}
var _tiles: Dictionary = {}
var _materials: Dictionary = {}
var _colliders: StaticBody3D
var _geometry: Node3D
var _rng := RandomNumberGenerator.new()
## Puntos que los demás sistemas (SpawnManager, LootManager) usan como anclas.
var spawn_points: Array = []
var loot_points: Array = []


func build() -> void:
	_rng.seed = 1944
	_geometry = Node3D.new()
	_geometry.name = "Geometria"
	add_child(_geometry)
	_colliders = StaticBody3D.new()
	_colliders.name = "Colisiones"
	add_child(_colliders)
	_build_materials()
	_build_ground()
	_build_street()
	_build_building_rows()
	_build_end_wall()
	_build_props()
	_build_rubble()
	_build_vegetation()
	_build_boundaries()
	_commit_geometry()
	# El entorno (cielo, sol, niebla) lo construye SectorManager una sola vez para
	# todo el mundo: si cada sector añadiera el suyo habría 10 soles y 10 nieblas.
	_mark_pueblo_anchors()


## Anclas del pueblo para spawns y suministros.
func _mark_pueblo_anchors() -> void:
	for z in [-2.0, -8.0, -14.0, -20.0, -26.0, 8.0, 14.0, 20.0]:
		spawn_points.append(Vector3(_rng.randf_range(-3.5, 3.5), 0.05, z))
	for p in [Vector3(-5.4, 0.05, -8.4), Vector3(5.8, 0.05, 1.6), Vector3(-5.7, 0.05, 13.0), Vector3(6.0, 0.05, -17.4), Vector3(-2.0, 0.05, 10.3)]:
		loot_points.append(p)


# ---------------------------------------------------------------------------
# Materiales y geometría base
# ---------------------------------------------------------------------------

func _tex_mat(file: String, tile: float, tint: Color = Color.WHITE, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX_DIR + file)
	m.albedo_color = tint
	m.roughness = 0.9
	m.metallic = metallic
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _solid_mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _build_materials() -> void:
	_materials["dirt"] = _tex_mat("dirt.jpg", 4.0, Color(0.82, 0.78, 0.70))
	_tiles["dirt"] = 4.0
	_materials["soil"] = _tex_mat("dirt.jpg", 2.2, Color(0.62, 0.54, 0.44))
	_tiles["soil"] = 2.2
	_materials["cobble"] = _tex_mat("cobblestone_02.jpg", 2.4, Color(0.92, 0.90, 0.86))
	_tiles["cobble"] = 2.4
	_materials["sidewalk"] = _tex_mat("concrete_wall_005.jpg", 2.0, Color(0.78, 0.76, 0.70))
	_tiles["sidewalk"] = 2.0
	_materials["concrete"] = _tex_mat("concrete_wall_005.jpg", 2.0, Color(0.74, 0.72, 0.68))
	_tiles["concrete"] = 2.0
	_materials["curb"] = _tex_mat("concrete_wall_005.jpg", 1.4, Color(0.58, 0.58, 0.55))
	_tiles["curb"] = 1.4
	_materials["plaster_grey"] = _tex_mat("grey_plaster.jpg", 3.4, Color(0.94, 0.90, 0.82))
	_tiles["plaster_grey"] = 3.4
	_materials["plaster_warm"] = _tex_mat("grey_plaster.jpg", 3.4, Color(1.0, 0.84, 0.66))
	_tiles["plaster_warm"] = 3.4
	_materials["plaster_damaged"] = _tex_mat("damaged_plaster.jpg", 3.2, Color(0.92, 0.88, 0.80))
	_tiles["plaster_damaged"] = 3.2
	_materials["plaster_green"] = _tex_mat("grey_plaster.jpg", 3.4, Color(0.76, 0.82, 0.72))
	_tiles["plaster_green"] = 3.4
	_materials["brick"] = _tex_mat("brick_wall_005.jpg", 2.4, Color(0.92, 0.84, 0.76))
	_tiles["brick"] = 2.4
	_materials["brick_ruin"] = _tex_mat("brick_wall_005.jpg", 2.0, Color(0.66, 0.58, 0.52))
	_tiles["brick_ruin"] = 2.0
	_materials["roof"] = _tex_mat("clay_roof_tiles.jpg", 1.7, Color(0.80, 0.56, 0.46))
	_tiles["roof"] = 1.7
	_materials["wood"] = _tex_mat("wood_planks.jpg", 1.5, Color(0.92, 0.80, 0.66))
	_tiles["wood"] = 1.5
	_materials["wood_dark"] = _tex_mat("wood_planks.jpg", 1.5, Color(0.55, 0.44, 0.34))
	_tiles["wood_dark"] = 1.5
	_materials["rust"] = _tex_mat("rust_coarse_01.jpg", 2.0, Color(0.88, 0.78, 0.70), 0.18)
	_tiles["rust"] = 2.0
	_materials["metal_green"] = _tex_mat("green_metal_rust.jpg", 1.4, Color(0.82, 0.86, 0.78), 0.25)
	_tiles["metal_green"] = 1.4
	_materials["sandbag"] = _tex_mat("concrete_wall_005.jpg", 1.1, Color(0.74, 0.64, 0.46))
	_tiles["sandbag"] = 1.1
	_materials["sandbag_dark"] = _tex_mat("concrete_wall_005.jpg", 1.1, Color(0.58, 0.50, 0.36))
	_tiles["sandbag_dark"] = 1.1
	_materials["dark"] = _solid_mat(Color(0.025, 0.025, 0.025), 1.0)
	_materials["glass"] = _solid_mat(Color(0.07, 0.10, 0.13), 0.18, 0.45)
	_materials["metal"] = _solid_mat(Color(0.11, 0.12, 0.12), 0.5, 0.55)
	_materials["rubber"] = _solid_mat(Color(0.04, 0.04, 0.04), 0.95)
	_materials["shutter_green"] = _solid_mat(Color(0.26, 0.35, 0.27), 0.82)
	_materials["shutter_brown"] = _solid_mat(Color(0.34, 0.25, 0.17), 0.82)
	_materials["shutter_blue"] = _solid_mat(Color(0.24, 0.31, 0.36), 0.82)
	_materials["foliage"] = _solid_mat(Color(0.20, 0.29, 0.14), 0.98)
	_materials["foliage_light"] = _solid_mat(Color(0.31, 0.40, 0.18), 0.98)
	_materials["bark"] = _solid_mat(Color(0.22, 0.17, 0.12), 0.96)
	_materials["lamp_glass"] = _solid_mat(Color(0.42, 0.40, 0.32), 0.25, 0.2)


func _template(kind: String) -> Mesh:
	if _templates.has(kind):
		return _templates[kind]
	var mesh: Mesh
	match kind:
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 10
			c.rings = 1
			mesh = c
		"cone":
			var k := CylinderMesh.new()
			k.top_radius = 0.03
			k.bottom_radius = 0.5
			k.height = 1.0
			k.radial_segments = 9
			k.rings = 1
			mesh = k
		"capsule":
			var cap := CapsuleMesh.new()
			cap.radius = 0.5
			cap.height = 2.0
			cap.radial_segments = 8
			cap.rings = 4
			mesh = cap
		"sphere":
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 8
			sp.rings = 4
			mesh = sp
		_:
			var b := BoxMesh.new()
			mesh = b
	_templates[kind] = mesh
	return mesh


func _st(mat_key: String) -> SurfaceTool:
	if not _surfaces.has(mat_key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[mat_key] = st
	return _surfaces[mat_key]


func _tile_for(mat_key: String) -> float:
	return float(_tiles.get(mat_key, 1.0))


## Caja axis-aligned o girada en Y, con UV en metros de mundo (textura repetida).
func add_box(mat_key: String, center: Vector3, size: Vector3, rot_y: float = 0.0, tile: float = -1.0) -> void:
	add_box_xf(mat_key, Transform3D(Basis(Vector3.UP, rot_y), center), size, tile)


func add_box_xf(mat_key: String, xf: Transform3D, size: Vector3, tile: float = -1.0) -> void:
	var st := _st(mat_key)
	var t := tile if tile > 0.0 else _tile_for(mat_key)
	var h := size * 0.5
	var corners := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	var world: Array = []
	for c in corners:
		world.append(xf * c)
	for face in FACES:
		var idx: Array = face[0]
		var n_world: Vector3 = (xf.basis * (face[1] as Vector3)).normalized()
		var u_axis: Vector3 = face[2]
		var v_axis: Vector3 = face[3]
		var uv_arr: Array = []
		for k in idx:
			uv_arr.append(Vector2(world[k].dot(u_axis) / t, world[k].dot(v_axis) / t))
		for order in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n_world)
			st.set_uv(uv_arr[order])
			st.add_vertex(world[idx[order]])


## Cilindro o cono apoyado en `base` (centro de la base inferior).
func add_cyl(mat_key: String, base: Vector3, radius: float, height: float, rot: Vector3 = Vector3.ZERO, cone: bool = false) -> void:
	var mesh := _template("cone" if cone else "cyl")
	var basis := Basis.from_euler(rot).scaled(Vector3(radius * 2.0, height, radius * 2.0))
	var center := base + Basis.from_euler(rot) * Vector3(0, height * 0.5, 0)
	_append_mesh(mat_key, mesh, Transform3D(basis, center))


func add_rod(mat_key: String, from: Vector3, to: Vector3, radius: float) -> void:
	var mesh := _template("cyl")
	var delta := to - from
	var length := delta.length()
	if length < 0.001:
		return
	var basis := Basis(Quaternion(Vector3.UP, delta.normalized())).scaled(Vector3(radius * 2.0, length, radius * 2.0))
	_append_mesh(mat_key, mesh, Transform3D(basis, (from + to) * 0.5))


func add_sphere(mat_key: String, center: Vector3, scale_vec: Vector3) -> void:
	_append_mesh(mat_key, _template("sphere"), Transform3D(Basis.IDENTITY.scaled(scale_vec), center))


## Saco de arena (cápsula tumbada) con orientación yaw y ligera inclinación.
func add_sandbag(mat_key: String, center: Vector3, yaw: float, length: float = 0.62, height: float = 0.22, width: float = 0.36, roll: float = 0.0) -> void:
	var mesh := _template("capsule")
	var local_scale := Vector3(height, length * 0.5, width)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), PI * 0.5 + roll) * Basis.IDENTITY.scaled(local_scale)
	_append_mesh(mat_key, mesh, Transform3D(basis, center))


func _append_mesh(mat_key: String, mesh: Mesh, xf: Transform3D) -> void:
	# Vuelca las primitivas triángulo a triángulo sobre el mismo SurfaceTool que las
	# cajas manuales. No se usa SurfaceTool.append_from(): mezclar vértices manuales con
	# geometría indexada en el mismo SurfaceTool generaba mallas inconsistentes y hacía
	# desaparecer partes del lote (p. ej. las faldas de los tejados y piezas metálicas).
	var st := _st(mat_key)
	var normal_basis := xf.basis.inverse().transposed()
	for s in range(mesh.get_surface_count()):
		var arr: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uvs = arr[Mesh.ARRAY_TEX_UV]
		var indices = arr[Mesh.ARRAY_INDEX]
		var has_normals: bool = normals != null and normals.size() == verts.size()
		var has_uvs: bool = uvs != null and uvs.size() == verts.size()
		var order: Array = []
		if indices != null and indices.size() > 0:
			order = indices
		else:
			order.resize(verts.size())
			for i in range(verts.size()):
				order[i] = i
		for k in order:
			var vi: int = k
			st.set_normal((normal_basis * normals[vi]).normalized() if has_normals else Vector3.UP)
			if has_uvs:
				st.set_uv(uvs[vi])
			st.add_vertex(xf * verts[vi])


func _commit_geometry() -> void:
	for mat_key in _surfaces.keys():
		var st: SurfaceTool = _surfaces[mat_key]
		var mesh: ArrayMesh = st.commit()
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Lote_" + String(mat_key)
		mi.mesh = mesh
		mi.material_override = _materials.get(mat_key, null)
		_geometry.add_child(mi)


func _collider(center: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	cs.rotation.y = rot_y
	_colliders.add_child(cs)


# ---------------------------------------------------------------------------
# Suelo, calle y aceras
# ---------------------------------------------------------------------------

func _build_ground() -> void:
	add_box("dirt", Vector3(0, -0.27, 0), Vector3(70, 0.5, 70))
	_collider(Vector3(0, -0.35, 0), Vector3(70, 0.7, 70))


func _build_street() -> void:
	# Calzada adoquinada.
	add_box("cobble", Vector3(0, 0.012, -2.5), Vector3(STREET_HALF * 2.0, 0.04, 57.0))
	# Aceras y bordillos (sin colisión: 7 cm visuales que no bloquean el paso).
	for side in [-1.0, 1.0]:
		var walk_w := FACADE_X - STREET_HALF
		add_box("sidewalk", Vector3(side * (STREET_HALF + walk_w * 0.5), 0.045, -2.5), Vector3(walk_w, 0.09, 57.0))
		add_box("curb", Vector3(side * (STREET_HALF + 0.11), 0.055, -2.5), Vector3(0.24, 0.12, 57.0))
		# Juntas de losas cada 2,6 m.
		for z in range(-29, 26, 3):
			add_box("curb", Vector3(side * (STREET_HALF + walk_w * 0.5), 0.093, float(z)), Vector3(walk_w - 0.1, 0.008, 0.05), 0.0, 1.0)
	# Tierra y hierba invadiendo los bordes de la calzada.
	for i in range(14):
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := _rng.randf_range(-29.0, 25.0)
		var w := _rng.randf_range(0.6, 1.8)
		var d := _rng.randf_range(0.8, 2.4)
		add_box("soil", Vector3(side * (_rng.randf_range(3.6, 5.2)), 0.034, z), Vector3(w, 0.012, d), _rng.randf_range(-0.3, 0.3), 2.2)


# ---------------------------------------------------------------------------
# Edificios
# ---------------------------------------------------------------------------

func _build_building_rows() -> void:
	# [z_ini, z_fin, altura, material_fachada, estilo, ruina]
	var left := [
		[-28.0, -17.2, 8.4, "plaster_grey", "green", 0.0],
		[-17.2, -4.8, 7.2, "brick", "brown", 0.42],
		[-4.8, 8.6, 8.8, "plaster_warm", "blue", 0.0],
		[8.6, 22.0, 7.6, "plaster_damaged", "green", 0.34],
		[22.0, 27.5, 8.0, "plaster_green", "brown", 0.0],
	]
	var right := [
		[-28.0, -18.0, 7.6, "brick", "brown", 0.36],
		[-18.0, -6.0, 8.6, "plaster_warm", "green", 0.0],
		[-6.0, 5.4, 7.0, "plaster_grey", "blue", 0.0],
		[5.4, 17.0, 8.9, "plaster_damaged", "brown", 0.40],
		[17.0, 27.5, 7.8, "plaster_green", "green", 0.0],
	]
	_add_row(-1.0, left)
	_add_row(1.0, right)


func _add_row(side: float, defs: Array) -> void:
	for i in range(defs.size()):
		var d: Array = defs[i]
		var z0: float = d[0]
		var z1: float = d[1]
		var h: float = d[2]
		var mat: String = d[3]
		var style: String = d[4]
		var ruin_frac: float = d[5]
		var zc := (z0 + z1) * 0.5
		var length := z1 - z0
		var x_center := side * (FACADE_X + BUILDING_DEPTH * 0.5)
		var ruin_len := length * ruin_frac
		# Cuerpo (si hay ruina, la parte dañada es más baja y con remate irregular).
		if ruin_frac <= 0.0:
			add_box(mat, Vector3(x_center, h * 0.5, zc), Vector3(BUILDING_DEPTH, h, length))
			_collider(Vector3(x_center, h * 0.5, zc), Vector3(BUILDING_DEPTH, h, length))
			_add_roof(side, z0, z1, h, ruin_frac)
			_add_facade_windows(side, z0, z1, h, mat, style)
		else:
			var ruin_at_low := i % 2 == 0
			var intact_len := length - ruin_len
			var ruin_z := (z0 + ruin_len * 0.5) if ruin_at_low else (z1 - ruin_len * 0.5)
			var intact_z := (z1 - intact_len * 0.5) if ruin_at_low else (z0 + intact_len * 0.5)
			add_box(mat, Vector3(x_center, h * 0.5, intact_z), Vector3(BUILDING_DEPTH, h, intact_len))
			_collider(Vector3(x_center, h * 0.5, intact_z), Vector3(BUILDING_DEPTH, h, intact_len))
			_add_roof(side, intact_z - intact_len * 0.5, intact_z + intact_len * 0.5, h, 0.0)
			_add_facade_windows(side, intact_z - intact_len * 0.5, intact_z + intact_len * 0.5, h, mat, style)
			# Parte en ruina: muñón bajo + ladrillo visto + remate dentado.
			var stub_h := _rng.randf_range(3.0, h * 0.52)
			add_box("brick_ruin", Vector3(x_center, stub_h * 0.5, ruin_z), Vector3(BUILDING_DEPTH, stub_h, ruin_len))
			_collider(Vector3(x_center, stub_h * 0.5, ruin_z), Vector3(BUILDING_DEPTH, stub_h, ruin_len))
			_add_facade_windows(side, ruin_z - ruin_len * 0.5, ruin_z + ruin_len * 0.5, stub_h, "brick_ruin", style, 0.55)
			for k in range(int(ruin_len * 1.2)):
				var rz := ruin_z + _rng.randf_range(-ruin_len * 0.46, ruin_len * 0.46)
				var rh := _rng.randf_range(0.35, 1.15)
				var bw := _rng.randf_range(0.7, 1.6)
				var bx := side * (FACADE_X + _rng.randf_range(0.3, 1.8))
				var mat_chunk := "brick_ruin" if _rng.randf() < 0.65 else "concrete"
				add_box_xf(mat_chunk, Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.25, 0.25))), Vector3(bx, stub_h + rh * 0.4, rz)), Vector3(bw, rh, _rng.randf_range(0.6, 1.2)))
			# Cornisa rota sobre el muñón.
			add_box("curb", Vector3(side * (FACADE_X - 0.12), stub_h - 0.1, ruin_z), Vector3(0.36, 0.22, ruin_len * 0.72))
		# Zócalo de piedra y cornisa.
		add_box("curb", Vector3(side * (FACADE_X - 0.07), 0.45, zc), Vector3(0.16, 0.9, length - 0.3))
		add_box("curb", Vector3(side * (FACADE_X - 0.10), h - 0.18, zc), Vector3(0.32, 0.28, length + 0.06))


func _add_roof(side: float, z0: float, z1: float, h: float, _ruin: float) -> void:
	var zc := (z0 + z1) * 0.5
	var length := (z1 - z0) + 0.5
	var eave_x := FACADE_X
	var ridge_x := FACADE_X + BUILDING_DEPTH * 0.5
	var rise := 1.35
	var run := ridge_x - eave_x
	var slope := sqrt(run * run + rise * rise)
	var angle := atan2(rise, run)
	# Falda hacia la calle.
	var basis_f := Basis(Vector3(0, 0, 1), side * angle)
	add_box_xf("roof", Transform3D(basis_f, Vector3(side * (eave_x + run * 0.5), h + rise * 0.5 - 0.02, zc)), Vector3(slope, 0.16, length))
	# Falda trasera.
	var basis_b := Basis(Vector3(0, 0, 1), -side * angle)
	add_box_xf("roof", Transform3D(basis_b, Vector3(side * (ridge_x + run * 0.5), h + rise * 0.5 - 0.02, zc)), Vector3(slope, 0.16, length))
	# Cumbrera.
	add_box("roof", Vector3(side * ridge_x, h + rise + 0.02, zc), Vector3(0.34, 0.14, length))
	# Chimeneas.
	for k in range(2):
		var cz := zc + (k - 0.5) * (z1 - z0) * 0.45
		var cx := side * (eave_x + run * (0.55 + 0.25 * k))
		var ch := _rng.randf_range(1.5, 2.1)
		var surface_y := h + rise * (0.55 + 0.25 * k)
		var base_y := surface_y - 0.45
		add_box("brick", Vector3(cx, base_y + ch * 0.5, cz), Vector3(0.62, ch, 0.62))
		add_box("curb", Vector3(cx, base_y + ch, cz), Vector3(0.76, 0.14, 0.76))


func _add_facade_windows(side: float, z0: float, z1: float, h: float, facade_mat: String, style: String, density: float = 1.0) -> void:
	var length := z1 - z0
	var zc := (z0 + z1) * 0.5
	var n_cols := maxi(1, int(length / 2.55))
	var spacing := length / float(n_cols)
	var shutter_mat := "shutter_" + style
	# Puertas en planta baja (1 o 2 según ancho).
	var door_cols: Array = []
	if density >= 0.99:
		var dc := int(n_cols / 2) if n_cols > 2 else 1
		door_cols.append(dc)
		if n_cols >= 5:
			door_cols.append(0)
	for dc in door_cols:
		var dz := z0 + spacing * (float(dc) + 0.5)
		_add_door(side, dz)
	# Ventanas por plantas.
	var floor_y := 3.35
	while floor_y + 0.7 < h - 0.4:
		for c in range(n_cols):
			var wz := z0 + spacing * (float(c) + 0.5)
			if floor_y < 3.6 and _near_any(wz, door_cols, z0, spacing, 1.35):
				continue
			if _rng.randf() > density:
				continue
			# En ruina, algunas ventanas altas quedan al descubierto.
			_add_window(side, wz, floor_y, 1.05, 1.55, shutter_mat, _rng.randf() < 0.22)
		floor_y += 2.55


func _near_any(z: float, cols: Array, z0: float, spacing: float, radius: float) -> bool:
	for c in cols:
		var dz := z0 + spacing * (float(c) + 0.5)
		if absf(z - dz) < radius:
			return true
	return false


func _add_window(side: float, z: float, y: float, w: float, h: float, shutter_mat: String, boarded: bool) -> void:
	var out := -side  # dirección hacia la calle
	var xf := side * FACADE_X
	# Hueco oscuro y cristal.
	add_box("dark", Vector3(xf + out * 0.03, y, z), Vector3(0.08, h + 0.14, w + 0.14), 0.0, 1.0)
	add_box("glass", Vector3(xf + out * 0.075, y, z), Vector3(0.05, h - 0.14, w - 0.14), 0.0, 1.0)
	# Marco de madera.
	add_box("wood_dark", Vector3(xf + out * 0.10, y + h * 0.5, z), Vector3(0.09, 0.09, w + 0.22))
	add_box("wood_dark", Vector3(xf + out * 0.10, y - h * 0.5, z), Vector3(0.09, 0.09, w + 0.22))
	add_box("wood_dark", Vector3(xf + out * 0.10, y, z - w * 0.5), Vector3(0.09, h + 0.1, 0.09))
	add_box("wood_dark", Vector3(xf + out * 0.10, y, z + w * 0.5), Vector3(0.09, h + 0.1, 0.09))
	# Parteluces.
	add_box("wood_dark", Vector3(xf + out * 0.105, y, z), Vector3(0.055, h - 0.12, 0.05))
	add_box("wood_dark", Vector3(xf + out * 0.105, y + 0.12, z), Vector3(0.055, 0.05, w - 0.12))
	# Alféizar y dintel de piedra.
	add_box("concrete", Vector3(xf + out * 0.16, y - h * 0.5 - 0.10, z), Vector3(0.34, 0.11, w + 0.36))
	add_box("curb", Vector3(xf + out * 0.10, y + h * 0.5 + 0.11, z), Vector3(0.2, 0.16, w + 0.32))
	# Contraventanas (algo abiertas, con ligera rotación).
	if _rng.randf() < 0.58:
		var ang := _rng.randf_range(0.08, 0.45)
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = sgn_v
			var sz: float = z + sgn * (w * 0.5 + 0.27)
			add_box_xf(shutter_mat, Transform3D(Basis(Vector3.UP, out * sgn * ang), Vector3(xf + out * (0.13 + 0.12 * sin(ang)), y, sz)), Vector3(0.055, h + 0.08, 0.36))
	if boarded:
		# Ventana tapiada con tablones.
		for k in range(2):
			var py := y + (k - 0.5) * 0.45
			add_box_xf("wood", Transform3D(Basis(Vector3(0, 0, 1), _rng.randf_range(-0.22, 0.22)), Vector3(xf + out * 0.16, py, z)), Vector3(0.05, 0.2, w + 0.3))


func _add_door(side: float, z: float) -> void:
	var out := -side
	var xf := side * FACADE_X
	# Marco de piedra.
	add_box("concrete", Vector3(xf + out * 0.08, 1.28, z - 0.72), Vector3(0.22, 2.56, 0.24))
	add_box("concrete", Vector3(xf + out * 0.08, 1.28, z + 0.72), Vector3(0.22, 2.56, 0.24))
	add_box("concrete", Vector3(xf + out * 0.10, 2.62, z), Vector3(0.26, 0.22, 1.7))
	# Hoja de madera con paneles.
	add_box("wood_dark", Vector3(xf + out * 0.04, 1.2, z), Vector3(0.09, 2.35, 1.22))
	add_box("wood", Vector3(xf + out * 0.09, 1.75, z), Vector3(0.05, 0.86, 0.86))
	add_box("wood", Vector3(xf + out * 0.09, 0.78, z), Vector3(0.05, 0.72, 0.86))
	# Montante superior acristalado.
	add_box("dark", Vector3(xf + out * 0.095, 2.35, z), Vector3(0.06, 0.3, 0.9), 0.0, 1.0)
	add_box("glass", Vector3(xf + out * 0.12, 2.35, z), Vector3(0.04, 0.24, 0.82), 0.0, 1.0)
	# Tirador y escalón.
	add_cyl("metal", Vector3(xf + out * 0.16, 1.1, z + 0.42), 0.035, 0.09, Vector3(0, 0, PI * 0.5))
	add_box("concrete", Vector3(xf + out * 0.33, 0.075, z), Vector3(0.62, 0.15, 1.85))
	# Farolillo sobre la puerta (sin luz dinámica).
	add_box("metal", Vector3(xf + out * 0.2, 2.95, z), Vector3(0.22, 0.06, 0.06))
	add_box("lamp_glass", Vector3(xf + out * 0.32, 2.86, z), Vector3(0.14, 0.2, 0.14))
	add_box("metal", Vector3(xf + out * 0.32, 2.98, z), Vector3(0.18, 0.05, 0.18))


func _build_end_wall() -> void:
	# Fondo de la calle: manzana ruinosa con una PUERTA central que conecta con
	# el siguiente sector (Etapa 10) y torre del reloj.
	var zc := -34.5
	add_box("plaster_damaged", Vector3(-13.4, 4.6, zc), Vector3(17.2, 9.2, 7))
	add_box("plaster_damaged", Vector3(13.4, 4.6, zc), Vector3(17.2, 9.2, 7))
	# Dintel sobre la puerta (el hueco mide 9.6 m).
	add_box("brick_ruin", Vector3(0, 7.7, zc), Vector3(9.6, 3.0, 7))
	add_box("curb", Vector3(0, 6.2, zc + 3.42), Vector3(10.0, 0.45, 0.4))
	add_box("brick_ruin", Vector3(-6.8, 4.8, zc + 3.45), Vector3(3.6, 9.6, 0.25))
	add_box("brick_ruin", Vector3(6.8, 4.4, zc + 3.45), Vector3(3.6, 8.8, 0.25))
	add_box("brick_ruin", Vector3(-14, 4.8, zc + 3.45), Vector3(7, 9.6, 0.25))
	add_box("brick", Vector3(13, 4.2, zc + 3.45), Vector3(8, 8.4, 0.25))
	add_box("roof", Vector3(0, 9.35, zc), Vector3(44.5, 0.35, 7.8))
	# Ventanas del fondo.
	for wz in [-17.0, -11.0, -6.0, 11.0, 16.5]:
		_add_facade_flat_window(wz, 5.6, zc + 3.55)
		_add_facade_flat_window(wz, 2.4, zc + 3.55)
	# Torre del reloj a la izquierda del fondo.
	var tx := -19.0
	var tz := -31.5
	add_box("plaster_grey", Vector3(tx, 8.5, tz), Vector3(5.2, 17.0, 5.2))
	add_box("curb", Vector3(tx, 16.4, tz), Vector3(5.8, 0.5, 5.8))
	add_cyl("roof", Vector3(tx, 16.6, tz), 3.7, 5.2, Vector3.ZERO, true)
	add_cyl("metal", Vector3(tx, 21.6, tz), 0.07, 1.4)
	# Esfera del reloj (mirando a la calle, +Z).
	add_cyl("lamp_glass", Vector3(tx, 13.6, tz + 2.62), 1.25, 0.12, Vector3(PI * 0.5, 0, 0))
	add_box("metal", Vector3(tx, 13.6, tz + 2.72), Vector3(0.12, 1.5, 0.05))
	add_box("metal", Vector3(tx + 0.35, 13.75, tz + 2.72), Vector3(0.85, 0.12, 0.05))
	# Silueta de tejados lejanos.
	for i in range(5):
		var bx := -26.0 + i * 12.5 + _rng.randf_range(-1.5, 1.5)
		var bh := _rng.randf_range(8.0, 13.0)
		add_box("plaster_grey", Vector3(bx, bh * 0.5, -40.0), Vector3(9.0, bh, 6.0), 0.0, 4.0)
		add_cyl("roof", Vector3(bx, bh, -40.0), 4.4, 2.6, Vector3.ZERO, true)
	_collider(Vector3(-17.4, 5, -30.6), Vector3(25.2, 10, 1.0))
	_collider(Vector3(17.4, 5, -30.6), Vector3(25.2, 10, 1.0))


func _add_facade_flat_window(x: float, y: float, z_face: float) -> void:
	add_box("dark", Vector3(x, y, z_face + 0.02), Vector3(1.1, 1.6, 0.08), 0.0, 1.0)
	add_box("glass", Vector3(x, y, z_face + 0.06), Vector3(0.94, 1.44, 0.05), 0.0, 1.0)
	add_box("wood_dark", Vector3(x, y + 0.8, z_face + 0.09), Vector3(1.3, 0.1, 0.08))
	add_box("wood_dark", Vector3(x, y - 0.8, z_face + 0.09), Vector3(1.3, 0.1, 0.08))
	add_box("wood_dark", Vector3(x - 0.58, y, z_face + 0.09), Vector3(0.1, 1.6, 0.08))
	add_box("wood_dark", Vector3(x + 0.58, y, z_face + 0.09), Vector3(0.1, 1.6, 0.08))
	add_box("wood_dark", Vector3(x, y, z_face + 0.09), Vector3(0.06, 1.5, 0.06))
	add_box("concrete", Vector3(x, y - 0.9, z_face + 0.16), Vector3(1.45, 0.12, 0.3))


# ---------------------------------------------------------------------------
# Cobertura y props
# ---------------------------------------------------------------------------

func _build_props() -> void:
	_add_sandbag_wall(Vector3(-2.3, 0.02, -4.4), 4.2, 0.07)
	_add_sandbag_wall(Vector3(2.5, 0.02, -12.6), 4.6, -0.10)
	_add_sandbag_wall(Vector3(-1.9, 0.02, -20.6), 4.4, 0.14)
	_add_sandbag_wall(Vector3(6.3, 0.05, 8.8), 2.8, PI * 0.5, 2)
	_add_barricade(Vector3(4.1, 0.0, -1.6), -0.25)
	_add_barricade(Vector3(-4.2, 0.0, 5.2), 0.18)
	_add_barricade(Vector3(3.9, 0.0, 15.2), 0.3)
	_add_hedgehog(Vector3(5.0, 0.0, -6.6), 0.4)
	_add_hedgehog(Vector3(-5.4, 0.0, -13.6), 1.1)
	_add_hedgehog(Vector3(4.6, 0.0, 6.6), 0.9)
	_add_crates(Vector3(-5.6, 0.0, -8.6), 0.2)
	_add_crates(Vector3(6.1, 0.0, -17.5), -0.15)
	_add_crates(Vector3(-5.9, 0.0, 13.2), 0.35)
	_add_barrel(Vector3(5.9, 0.0, 1.4))
	_add_barrel(Vector3(-5.8, 0.0, -1.8))
	_add_barrel(Vector3(5.7, 0.0, -21.0))
	_add_barrel(Vector3(-2.0, 0.0, 10.4))
	_add_wrecked_truck(Vector3(3.4, 0.02, -8.6), -0.38)
	_add_street_lamp(Vector3(5.85, 0.0, -3.2), -1.0, 0.0)
	_add_street_lamp(Vector3(-5.85, 0.0, 1.8), 1.0, 0.0)
	_add_street_lamp(Vector3(5.85, 0.0, 11.6), -1.0, 0.0)
	_add_street_lamp(Vector3(-5.85, 0.0, -16.2), 1.0, 0.16)


func _add_sandbag_wall(base: Vector3, length: float, yaw: float, rows: int = 3) -> void:
	var basis := Basis(Vector3.UP, yaw)
	for row in range(rows):
		var count := maxi(2, int(length / 0.60) - row)
		var step := length / float(count)
		for i in range(count):
			var lx := -length * 0.5 + step * (float(i) + 0.5) + (0.06 if row % 2 == 1 else 0.0)
			var lz := _rng.randf_range(-0.035, 0.035)
			var lpos := Vector3(lx, 0.15 + float(row) * 0.205, lz)
			var mat := "sandbag" if (i + row) % 3 != 0 else "sandbag_dark"
			add_sandbag(mat, base + basis * lpos, yaw + _rng.randf_range(-0.10, 0.10), 0.62, 0.23, 0.38, _rng.randf_range(-0.05, 0.05))
	_collider(base + Vector3(0, 0.42, 0), Vector3(length - 0.1, 0.84, 0.55), yaw)


func _add_barricade(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	# Caballete de madera: patas en aspa, travesaño superior y tablones cruzados.
	for sgn in [-1.0, 1.0]:
		add_box_xf("wood", Transform3D(b, pos + b * Vector3(sgn * 0.62, 0.55, 0.0)), Vector3(0.11, 1.1, 0.11))
		add_box_xf("wood_dark", Transform3D(b * Basis(Vector3(0, 0, 1), sgn * 0.62), pos + b * Vector3(0.0, 0.62, sgn * 0.34)), Vector3(0.12, 1.55, 0.11))
	add_box("wood", pos + b * Vector3(0.0, 0.95, 0.0), Vector3(1.35, 0.1, 0.12), yaw)
	add_box("wood_dark", pos + b * Vector3(0.0, 0.45, 0.0), Vector3(1.2, 0.09, 0.1), yaw)
	# Tablones clavados en diagonal.
	add_box_xf("wood", Transform3D(b * Basis(Vector3(0, 0, 1), 0.30), pos + b * Vector3(-0.05, 0.78, -0.1)), Vector3(2.1, 0.2, 0.05))
	add_box_xf("wood_dark", Transform3D(b * Basis(Vector3(0, 0, 1), -0.26), pos + b * Vector3(0.05, 0.62, -0.14)), Vector3(2.0, 0.19, 0.05))
	_collider(pos + Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 0.8), yaw)


func _add_hedgehog(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var axes := [Vector3(1.0, 0.0, 0.0), Vector3(-0.5, 0.0, 0.86), Vector3(-0.5, 0.0, -0.86)]
	for ax in axes:
		var axv: Vector3 = ax
		var dir: Vector3 = (b * axv).normalized()
		var rot := Basis(Quaternion(Vector3.UP, dir))
		var center := pos + Vector3(0, 0.55, 0)
		# Perfil de viga en H: alma central + dos pestañas.
		add_box_xf("rust", Transform3D(rot, center), Vector3(0.14, 1.65, 0.14))
		add_box_xf("metal", Transform3D(rot, center + rot * Vector3(0.085, 0, 0)), Vector3(0.035, 1.62, 0.2))
		add_box_xf("metal", Transform3D(rot, center + rot * Vector3(-0.085, 0, 0)), Vector3(0.035, 1.62, 0.2))
	_collider(pos + Vector3(0, 0.6, 0), Vector3(1.4, 1.1, 1.4), yaw)


func _add_crates(pos: Vector3, yaw: float) -> void:
	var sizes := [Vector3(1.0, 0.85, 1.0), Vector3(0.8, 0.7, 0.8), Vector3(0.72, 0.62, 0.72)]
	var offsets := [Vector3.ZERO, Vector3(1.05, 0.0, 0.12), Vector3(0.35, 0.85, 0.1)]
	var b := Basis(Vector3.UP, yaw)
	for i in range(3):
		var s: Vector3 = sizes[i]
		var c := pos + b * (offsets[i] as Vector3) + Vector3(0, s.y * 0.5, 0)
		add_box("wood", c, s, yaw + float(i) * 0.12)
		# Listones oscuros en los bordes.
		for e in [-1.0, 1.0]:
			add_box("wood_dark", c + b * Vector3(0, e * (s.y * 0.5 - 0.045), 0), Vector3(s.x + 0.04, 0.09, s.z + 0.04), yaw)
			add_box("wood_dark", c + b * Vector3(e * (s.x * 0.5 - 0.045), 0, 0), Vector3(0.09, s.y + 0.01, s.z + 0.03), yaw)
	_collider(pos + b * Vector3(0.45, 0.62, 0.05), Vector3(1.9, 1.25, 1.15), yaw)


func _add_barrel(pos: Vector3) -> void:
	add_cyl("rust", pos, 0.30, 0.86)
	add_cyl("rust", pos + Vector3(0, 0.12, 0), 0.315, 0.06)
	add_cyl("rust", pos + Vector3(0, 0.68, 0), 0.315, 0.06)
	add_cyl("metal", pos + Vector3(0, 0.86, 0), 0.28, 0.02)
	_collider(pos + Vector3(0, 0.44, 0), Vector3(0.62, 0.88, 0.62))


func _add_wrecked_truck(pos: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis.from_euler(Vector3(0.03, yaw, 0.055)), pos)
	# Chasis y ejes.
	_box_xf("rust", xf, Vector3(2.15, 0.26, 4.7), Vector3(0, 0.62, 0))
	_box_xf("metal", xf, Vector3(0.14, 0.14, 4.2), Vector3(-0.85, 0.48, 0))
	_box_xf("metal", xf, Vector3(0.14, 0.14, 4.2), Vector3(0.85, 0.48, 0))
	# Cabina y capó.
	_box_xf("metal_green", xf, Vector3(2.0, 1.15, 1.45), Vector3(0, 1.22, -1.35))
	_box_xf("rust", xf, Vector3(2.06, 1.25, 0.22), Vector3(0, 1.24, -2.12))
	_box_xf("metal_green", xf, Vector3(1.86, 0.66, 1.25), Vector3(0, 0.98, -2.78))
	# Capó abierto y motor oscuro.
	_box_xf("metal", xf, Vector3(0.08, 0.72, 0.08), Vector3(-0.74, 1.22, -3.28))
	_box_xf("rust", xf * Transform3D(Basis(Vector3(0, 0, 1), 0.15), Vector3(0.72, 1.3, -3.3)), Vector3(0.82, 0.08, 1.25), Vector3.ZERO)
	_box_xf("dark", xf, Vector3(1.5, 0.24, 0.9), Vector3(0, 1.24, -2.7))
	# Parabrisas enmarcado.
	_box_xf("wood_dark", xf * Transform3D(Basis(Vector3(1, 0, 0), -0.28), Vector3(0, 1.62, -2.02)), Vector3(1.72, 0.72, 0.08), Vector3.ZERO)
	_box_xf("glass", xf * Transform3D(Basis(Vector3(1, 0, 0), -0.28), Vector3(0, 1.63, -2.06)), Vector3(1.52, 0.54, 0.06), Vector3.ZERO)
	# Puerta del conductor abierta a medias.
	_box_xf("metal_green", xf * Transform3D(Basis(Vector3.UP, -0.75), Vector3(-1.42, 1.28, -1.35)), Vector3(0.1, 1.0, 1.15), Vector3.ZERO)
	_box_xf("dark", xf * Transform3D(Basis(Vector3.UP, -0.75), Vector3(-1.37, 1.45, -1.35)), Vector3(0.08, 0.42, 0.72), Vector3.ZERO)
	# Caja trasera con tablones y lona rasgada.
	_box_xf("wood", xf, Vector3(2.1, 0.14, 2.75), Vector3(0, 0.88, 1.05))
	for sx in [-1.0, 1.0]:
		_box_xf("wood", xf, Vector3(0.09, 0.62, 2.75), Vector3(sx * 1.05, 1.22, 1.05))
	_box_xf("wood", xf, Vector3(2.1, 0.62, 0.09), Vector3(0, 1.22, 2.42))
	_box_xf("wood_dark", xf, Vector3(2.1, 0.52, 0.09), Vector3(0, 1.15, -0.32))
	for k in range(4):
		_box_xf("metal", xf, Vector3(0.06, 0.68, 0.06), Vector3(-0.8 + k * 0.53, 1.28, 0.2 + k * 0.5))
	# Ruedas: 3 presentes y un buje sin rueda.
	var wheel_xf := xf * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
	for wz in [-1.7, 1.45]:
		for sx in [-1.0, 1.0]:
			if wz > 0.0 and sx > 0.0:
				# Rueda arrancada: solo buje.
				_box_xf("metal", xf, Vector3(0.26, 0.3, 0.3), Vector3(1.03, 0.52, wz))
			else:
				add_box_xf("rubber", Transform3D(wheel_xf.basis, xf * Vector3(sx * 1.02, 0.42, wz)), Vector3(0.92, 0.32, 0.92))
				add_box_xf("metal", Transform3D(wheel_xf.basis, xf * Vector3(sx * 1.04, 0.42, wz)), Vector3(0.48, 0.34, 0.48))
	# Faro roto.
	_box_xf("dark", xf, Vector3(0.26, 0.24, 0.08), Vector3(-0.68, 1.1, -3.42))
	_box_xf("dark", xf, Vector3(0.26, 0.24, 0.08), Vector3(0.68, 1.1, -3.42))
	_collider(pos + Basis(Vector3.UP, yaw) * Vector3(0.0, 1.1, 0.0), Vector3(2.3, 1.9, 4.9), yaw)


func _box_xf(mat_key: String, xf: Transform3D, size: Vector3, local_pos: Vector3) -> void:
	add_box_xf(mat_key, Transform3D(xf.basis, xf * local_pos), size)


func _add_street_lamp(pos: Vector3, arm_side: float, tilt: float) -> void:
	var b := Basis.from_euler(Vector3(0, 0, tilt))
	var base_xf := Transform3D(b, pos)
	_append_mesh("metal", _template("cyl"), Transform3D(base_xf.basis.scaled(Vector3(0.34, 0.5, 0.34)), base_xf * Vector3(0, 0.25, 0)))
	_append_mesh("metal", _template("cyl"), Transform3D(base_xf.basis.scaled(Vector3(0.12, 4.4, 0.12)), base_xf * Vector3(0, 2.4, 0)))
	# Brazo curvo hacia la calle.
	add_rod("metal", base_xf * Vector3(0, 4.55, 0), base_xf * Vector3(arm_side * 0.85, 4.9, 0), 0.045)
	add_rod("metal", base_xf * Vector3(arm_side * 0.85, 4.9, 0), base_xf * Vector3(arm_side * 1.25, 4.72, 0), 0.04)
	# Farol.
	var lant_pos := base_xf * Vector3(arm_side * 1.25, 4.45, 0)
	add_cyl("metal", lant_pos, 0.16, 0.08)
	add_box("lamp_glass", lant_pos + Vector3(0, 0.10, 0), Vector3(0.22, 0.32, 0.22), 0.0, 1.0)
	add_cyl("metal", lant_pos + Vector3(0, 0.26, 0), 0.19, 0.10, Vector3.ZERO, true)


# ---------------------------------------------------------------------------
# Escombros y ruinas
# ---------------------------------------------------------------------------

func _build_rubble() -> void:
	_add_rubble_heap(Vector3(-7.8, 0.04, 10.2), Vector3(3.2, 1.3, 3.8), 26)
	_add_rubble_heap(Vector3(7.7, 0.04, 12.0), Vector3(3.0, 1.1, 3.2), 22)
	_add_rubble_heap(Vector3(3.8, 0.04, -28.6), Vector3(6.2, 1.9, 3.0), 40)
	_add_rubble_heap(Vector3(-7.6, 0.04, -21.0), Vector3(2.6, 1.0, 3.0), 16)
	_add_rubble_heap(Vector3(2.0, 0.04, 8.6), Vector3(1.8, 0.35, 1.4), 10)
	# Vigas caídas.
	_beam(Vector3(-8.2, 0.25, 9.4), Vector3(-6.4, 1.4, 11.4), 0.11, "wood_dark")
	_beam(Vector3(6.8, 0.2, 11.2), Vector3(8.6, 1.25, 10.2), 0.10, "wood")
	_beam(Vector3(1.8, 0.3, -27.8), Vector3(4.6, 1.6, -29.0), 0.14, "wood_dark")
	_beam(Vector3(5.6, 0.4, -27.6), Vector3(2.9, 2.0, -29.2), 0.12, "wood_dark")
	_collider(Vector3(3.8, 0.45, -28.6), Vector3(9.5, 0.9, 2.6), 0.0)


func _add_rubble_heap(center: Vector3, radii: Vector3, count: int) -> void:
	for i in range(count):
		var a := _rng.randf_range(0.0, TAU)
		var r := sqrt(_rng.randf()) * 0.95
		var lx := cos(a) * r * radii.x * 0.5
		var lz := sin(a) * r * radii.z * 0.5
		var height_factor := 1.0 - r
		var y := radii.y * height_factor * 0.75
		var s := Vector3(_rng.randf_range(0.22, 0.85), _rng.randf_range(0.18, 0.55), _rng.randf_range(0.22, 0.8))
		var mat_pool := ["concrete", "brick_ruin", "plaster_damaged", "soil", "curb"]
		var m: String = mat_pool[_rng.randi() % mat_pool.size()]
		add_box_xf(m, Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0, TAU), _rng.randf_range(-0.5, 0.5))), center + Vector3(lx, y + s.y * 0.3, lz)), s)
	# Polvo fino en la base.
	add_box("soil", center + Vector3(0, 0.035, 0), Vector3(radii.x, 0.06, radii.z), _rng.randf_range(-0.2, 0.2), 2.2)


func _beam(from: Vector3, to: Vector3, thickness: float, mat_key: String) -> void:
	var d := to - from
	var length := d.length()
	var dir := d.normalized()
	var q := Quaternion(Vector3.UP, dir)
	var basis := Basis(q).scaled(Vector3(thickness, length, thickness))
	add_box_xf(mat_key, Transform3D(basis, (from + to) * 0.5), Vector3.ONE)


# ---------------------------------------------------------------------------
# Vegetación
# ---------------------------------------------------------------------------

func _build_vegetation() -> void:
	var trees := [
		Vector3(8.6, 0.0, 23.4), Vector3(-8.7, 0.0, 23.6), Vector3(13.5, 0.0, -29.4),
		Vector3(-7.0, 0.0, 25.6), Vector3(-12.5, 0.0, -29.0), Vector3(8.3, 0.0, -26.0),
	]
	for p in trees:
		_add_tree(p, _rng.randf_range(0.85, 1.2))
	# Arbustos y matojos junto a fachadas y escombros.
	var bushes := [
		Vector3(-8.6, 0.0, 6.4), Vector3(8.3, 0.0, -2.8), Vector3(-8.4, 0.0, -14.6), Vector3(8.5, 0.0, 18.2),
		Vector3(6.6, 0.0, 23.0), Vector3(-6.8, 0.0, 8.8), Vector3(8.2, 0.0, -24.5), Vector3(-8.7, 0.0, 20.8),
	]
	for p in bushes:
		_add_bush(p, _rng.randf_range(0.6, 1.05))


func _add_tree(pos: Vector3, scale_f: float) -> void:
	var h := 3.2 * scale_f
	add_cyl("bark", pos, 0.24 * scale_f, h, Vector3(0, _rng.randf_range(0, 1), 0))
	# Ramas.
	for k in range(3):
		var ang := _rng.randf_range(0, TAU)
		add_rod("bark", pos + Vector3(0, h * 0.62, 0), pos + Vector3(cos(ang) * 1.2 * scale_f, h * 1.05, sin(ang) * 1.2 * scale_f), 0.09 * scale_f)
	# Copa en bloques esféricos low-poly.
	var crown_y := h + 1.4 * scale_f
	var crown_offsets := [Vector3(0, 0.2, 0), Vector3(0.9, -0.35, 0.35), Vector3(-0.8, -0.25, -0.4), Vector3(0.15, -0.6, 0.75), Vector3(-0.3, 0.65, -0.2)]
	for i in range(crown_offsets.size()):
		var o: Vector3 = crown_offsets[i] * scale_f
		var r := (2.0 if i == 0 else 1.45) * scale_f
		add_sphere("foliage" if i % 2 == 0 else "foliage_light", pos + Vector3(0, crown_y, 0) + o, Vector3(r * 2.0, r * 1.5, r * 2.0))


func _add_bush(pos: Vector3, s: float) -> void:
	add_sphere("foliage", pos + Vector3(0, 0.42 * s, 0), Vector3(1.25 * s, 0.85 * s, 1.1 * s))
	add_sphere("foliage_light", pos + Vector3(0.45 * s, 0.5 * s, 0.25 * s), Vector3(0.8 * s, 0.65 * s, 0.8 * s))
	add_box("soil", pos + Vector3(0, 0.03, 0), Vector3(1.4 * s, 0.06, 1.4 * s), _rng.randf_range(0, 1), 2.0)


# ---------------------------------------------------------------------------
# Límites de la calle y ambiente
# ---------------------------------------------------------------------------

func _build_boundaries() -> void:
	_collider(Vector3(-16.6, 4.0, 0.0), Vector3(0.6, 9.0, 70.0))
	_collider(Vector3(16.6, 4.0, 0.0), Vector3(0.6, 9.0, 70.0))
	_collider(Vector3(0.0, 4.0, 27.2), Vector3(40.0, 9.0, 0.6))
	# Edificio de cierre por detrás del jugador (para cuando gira la cámara).
	add_box("plaster_damaged", Vector3(0, 4.3, 30.5), Vector3(38, 8.6, 6.0))
	add_box("roof", Vector3(0, 8.75, 30.5), Vector3(38.5, 0.35, 6.8))
	for wx in [-13.0, -7.0, 0.0, 7.0, 13.0]:
		_add_facade_flat_window(wx, 5.0, 27.48)


## Entorno global del mundo (cielo, niebla, corrección de color y sol).
## Lo llama SectorManager UNA sola vez, no cada sector.
func build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.38, 0.48)
	sm.sky_horizon_color = Color(0.80, 0.74, 0.62)
	sm.ground_horizon_color = Color(0.66, 0.60, 0.50)
	sm.ground_bottom_color = Color(0.20, 0.18, 0.15)
	sm.sky_curve = 0.12
	sm.sun_angle_max = 14.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.63, 0.66)
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.98
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.70, 0.64)
	env.fog_light_energy = 0.8
	env.fog_sun_scatter = 0.15
	env.fog_density = 0.004
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.04
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-36.0, -42.0, 0.0)
	sun.light_color = Color(1.0, 0.91, 0.80)
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 46.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.4
	sun.shadow_blur = 1.4
	add_child(sun)


# ---------------------------------------------------------------------------
# Etapa 10: sectores del mundo
# ---------------------------------------------------------------------------

## Construye la geometría de un tipo de sector. El nodo debe colocarse en el
## centro del sector (SectorConfig.center) antes de llamar a build_kind: toda la
## geometría se genera en coordenadas locales alrededor del origen.
func build_kind(kind: int) -> void:
	if kind == SectorConfig.Kind.VILLAGE:
		build()
		return
	_rng.seed = 1944 + kind * 7919
	_geometry = Node3D.new()
	_geometry.name = "Geometria"
	add_child(_geometry)
	_colliders = StaticBody3D.new()
	_colliders.name = "Colisiones"
	add_child(_colliders)
	_build_materials()
	_sector_ground()
	match kind:
		SectorConfig.Kind.RESIDENTIAL:
			_build_residential()
		SectorConfig.Kind.ROAD:
			_build_road()
		SectorConfig.Kind.FOREST:
			_build_forest()
		SectorConfig.Kind.TRENCHES:
			_build_trenches()
		SectorConfig.Kind.SUPPLY:
			_build_supply()
		SectorConfig.Kind.ENEMY_BASE:
			_build_enemy_base()
		SectorConfig.Kind.INDUSTRIAL:
			_build_industrial()
		SectorConfig.Kind.OBSERVATION:
			_build_observation()
		SectorConfig.Kind.OPEN_FIELD:
			_build_open_field()
		_:
			_build_open_field()
	_commit_geometry()


## Desactiva las colisiones de un sector (al descargarlo) y las reactiva al cargarlo.
func set_collision_enabled(on: bool) -> void:
	if _colliders == null:
		return
	_colliders.collision_layer = 1 if on else 0
	_colliders.collision_mask = 1 if on else 0
	_colliders.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Puntos de aparición de enemigos, en coordenadas LOCALES del sector.
func get_spawn_points() -> Array:
	return spawn_points.duplicate()


## Puntos de suministros, en coordenadas LOCALES del sector.
func get_loot_points() -> Array:
	return loot_points.duplicate()


func _mark_spawn(local_pos: Vector3) -> void:
	spawn_points.append(local_pos)


func _mark_loot(local_pos: Vector3) -> void:
	loot_points.append(local_pos)


func _sector_ground() -> void:
	add_box("dirt", Vector3(0, -0.27, 0), Vector3(SectorConfig.SIZE, 0.5, SectorConfig.SIZE))
	_collider(Vector3(0, -0.35, 0), Vector3(SectorConfig.SIZE, 0.7, SectorConfig.SIZE))


## Ventana en una fachada que mira hacia ±X (dir = -1 mira a -X).
func _window_on_x(face_x: float, dir: float, y: float, z: float, w: float = 1.05, h: float = 1.35) -> void:
	add_box("dark", Vector3(face_x, y, z), Vector3(0.10, h + 0.16, w + 0.16), 0.0, 1.0)
	add_box("glass", Vector3(face_x + dir * 0.03, y, z), Vector3(0.05, h - 0.10, w - 0.10), 0.0, 1.0)
	add_box("wood_dark", Vector3(face_x + dir * 0.07, y + h * 0.5 + 0.07, z), Vector3(0.08, 0.09, w + 0.24))
	add_box("wood_dark", Vector3(face_x + dir * 0.07, y - h * 0.5 - 0.07, z), Vector3(0.08, 0.09, w + 0.24))
	add_box("wood_dark", Vector3(face_x + dir * 0.07, y, z - w * 0.5 - 0.07), Vector3(0.08, h + 0.18, 0.09))
	add_box("wood_dark", Vector3(face_x + dir * 0.07, y, z + w * 0.5 + 0.07), Vector3(0.08, h + 0.18, 0.09))
	add_box("concrete", Vector3(face_x + dir * 0.10, y - h * 0.5 - 0.12, z), Vector3(0.22, 0.10, w + 0.30))


func _fence(from: Vector3, to: Vector3, height: float = 1.1) -> void:
	var d := to - from
	var length := d.length()
	if length < 0.2:
		return
	var posts := maxi(2, int(length / 1.6))
	for i in range(posts + 1):
		var p := from + d * (float(i) / float(posts))
		add_box("wood_dark", p + Vector3(0, height * 0.5, 0), Vector3(0.09, height, 0.09))
	for rail in [0.35, 0.75]:
		var mid := (from + to) * 0.5 + Vector3(0, height * rail, 0)
		add_box_xf("wood", Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())),
			mid), Vector3(0.05, 0.08, length))
	_collider((from + to) * 0.5 + Vector3(0, height * 0.5, 0),
		Vector3(absf(d.x) + 0.12, height, absf(d.z) + 0.12))


# --- Zona residencial -------------------------------------------------------

func _build_residential() -> void:
	add_box("cobble", Vector3(0, 0.012, 0), Vector3(9.0, 0.04, 58.0))
	for side in [-1.0, 1.0]:
		var s: float = side
		add_box("sidewalk", Vector3(s * 6.6, 0.045, 0), Vector3(4.2, 0.09, 58.0))
		for i in range(4):
			var z := -21.0 + float(i) * 14.0
			_add_house(s * 13.4, z, s, i)
		# Cercas entre casas y tendederos.
		for i in range(3):
			var z0 := -28.0 + float(i) * 14.0
			_fence(Vector3(s * 9.6, 0.0, z0), Vector3(s * 9.6, 0.0, z0 + 6.5))
		_add_barrel(Vector3(s * 10.6, 0.0, -6.0))
		_add_barrel(Vector3(s * 10.6, 0.0, 10.0))
		_add_crates(Vector3(s * 10.8, 0.0, -18.0), s * 0.2)
	# Fuente/plaza central al fondo.
	add_cyl("curb", Vector3(0, 0.0, 24.0), 2.2, 0.6)
	add_cyl("glass", Vector3(0, 0.6, 24.0), 1.8, 0.06)
	add_box("soil", Vector3(0, 0.05, 24.0), Vector3(4.6, 0.10, 4.6), 0.0, 2.2)
	_add_hedgehog(Vector3(-3.0, 0.0, 2.0), 0.3)
	_add_hedgehog(Vector3(3.4, 0.0, -12.0), 1.0)
	_add_rubble_heap(Vector3(6.5, 0.04, 20.0), Vector3(2.4, 0.9, 2.6), 12)
	_add_tree(Vector3(-4.0, 0.0, 16.0), 1.0)
	_add_tree(Vector3(4.2, 0.0, -2.0), 0.85)
	for z in [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]:
		_mark_spawn(Vector3(_rng.randf_range(-3.0, 3.0), 0.05, z))
	for p in [Vector3(-10.5, 0.05, -21.0), Vector3(10.4, 0.05, -7.0), Vector3(-10.6, 0.05, 7.0), Vector3(10.5, 0.05, 21.0)]:
		_mark_loot(p)


func _add_house(x: float, z: float, side: float, index: int) -> void:
	var h := 3.6 + float(index % 3) * 0.9
	var w := 7.0
	var d := 9.6
	var ruin := index == 2
	var body_h := h * (0.55 if ruin else 1.0)
	add_box("plaster_damaged" if ruin else ("plaster_warm" if index % 2 == 0 else "plaster_grey"),
		Vector3(x, body_h * 0.5, z), Vector3(w, body_h, d))
	_collider(Vector3(x, body_h * 0.5, z), Vector3(w, body_h, d))
	if not ruin:
		# Tejado a dos aguas.
		for sgn in [-1.0, 1.0]:
			var sg: float = sgn
			add_box_xf("roof", Transform3D(Basis(Vector3(0, 0, 1), sg * 0.38),
				Vector3(x + sg * w * 0.25, h + 0.55, z)), Vector3(w * 0.58, 0.14, d + 0.5))
		add_box("curb", Vector3(x, h + 0.2, z), Vector3(w + 0.3, 0.2, d + 0.3))
	else:
		add_box("brick_ruin", Vector3(x, body_h + 0.3, z), Vector3(w + 0.2, 0.5, d + 0.2))
		for k in range(8):
			add_box_xf("brick_ruin", Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0, TAU), _rng.randf_range(-0.3, 0.3))),
				Vector3(x + _rng.randf_range(-w * 0.4, w * 0.4), body_h + _rng.randf_range(0.2, 1.2), z + _rng.randf_range(-d * 0.4, d * 0.4))),
				Vector3(_rng.randf_range(0.3, 0.9), _rng.randf_range(0.2, 0.5), _rng.randf_range(0.3, 0.8)))
	var face_x := x - side * (w * 0.5)
	var dir := -side
	# Puerta y ventanas hacia la calle.
	add_box("wood_dark", Vector3(face_x + dir * 0.02, 1.05, z + d * 0.18), Vector3(0.10, 2.1, 1.1))
	add_box("concrete", Vector3(face_x + dir * 0.06, 2.25, z + d * 0.18), Vector3(0.16, 0.22, 1.5))
	_window_on_x(face_x, dir, 1.7, z - d * 0.22)
	if not ruin:
		_window_on_x(face_x, dir, 2.9, z - d * 0.22)
		_window_on_x(face_x, dir, 2.9, z + d * 0.18)


# --- Carretera militar ------------------------------------------------------

func _build_road() -> void:
	# Calzada de hormigón agrietada.
	add_box("concrete", Vector3(0, 0.015, 0), Vector3(12.0, 0.05, 58.0))
	add_box("curb", Vector3(-6.3, 0.06, 0), Vector3(0.5, 0.14, 58.0))
	add_box("curb", Vector3(6.3, 0.06, 0), Vector3(0.5, 0.14, 58.0))
	for i in range(14):
		var z := -27.0 + float(i) * 4.0
		add_box("dark", Vector3(_rng.randf_range(-4.5, 4.5), 0.045, z), Vector3(_rng.randf_range(0.5, 2.4), 0.01, 0.06), _rng.randf_range(0, TAU), 1.0)
	# Zanjas laterales.
	for side in [-1.0, 1.0]:
		var s: float = side
		add_box("soil", Vector3(s * 8.6, -0.05, 0), Vector3(3.6, 0.06, 58.0), 0.0, 2.2)
		# Postes telegráficos.
		for i in range(5):
			var z := -24.0 + float(i) * 12.0
			add_cyl("wood_dark", Vector3(s * 9.6, 0.0, z), 0.10, 5.0)
			add_box("wood_dark", Vector3(s * 9.6, 4.7, z), Vector3(1.6, 0.10, 0.10))
			for k in [-0.6, 0.6]:
				add_box("glass", Vector3(s * 9.6 + float(k), 4.9, z), Vector3(0.08, 0.16, 0.08), 0.0, 1.0)
	# Puesto de control con barricadas.
	_add_barricade(Vector3(-2.4, 0.0, -6.0), 0.1)
	_add_barricade(Vector3(3.0, 0.0, -6.6), -0.12)
	_add_sandbag_wall(Vector3(0.0, 0.02, 6.0), 5.0, 0.0)
	_add_sandbag_wall(Vector3(-5.0, 0.02, -18.0), 3.4, PI * 0.5)
	# Vehículos abandonados.
	_add_wrecked_truck(Vector3(4.3, 0.02, 10.0), 0.18)
	_add_wrecked_truck(Vector3(-4.0, 0.02, -16.0), PI - 0.3)
	_add_crates(Vector3(-4.6, 0.0, 8.0), 0.4)
	_add_barrel(Vector3(5.4, 0.0, -10.0))
	_add_barrel(Vector3(4.9, 0.0, -9.2))
	_add_hedgehog(Vector3(0.0, 0.0, -22.0), 0.4)
	_add_street_lamp(Vector3(-6.9, 0.0, 0.0), 1.0, 0.0)
	_add_street_lamp(Vector3(6.9, 0.0, -13.0), -1.0, 0.1)
	for z in [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]:
		_mark_spawn(Vector3(_rng.randf_range(-5.0, 5.0), 0.05, z))
	for p in [Vector3(-4.6, 0.05, 8.4), Vector3(5.2, 0.05, -9.4), Vector3(0.0, 0.05, 6.6), Vector3(-4.2, 0.05, -15.6)]:
		_mark_loot(p)


# --- Bosque -----------------------------------------------------------------

func _build_forest() -> void:
	# Sendero de tierra serpenteante.
	for i in range(12):
		var z := -29.0 + float(i) * 5.0
		add_box("soil", Vector3(sin(float(i) * 0.5) * 3.0, 0.03, z), Vector3(6.0, 0.02, 5.4), 0.0, 2.2)
	# Árboles: rejilla con jitter, dejando libre el sendero central aproximado.
	for i in range(8):
		for j in range(8):
			var x := -27.0 + float(i) * 7.7 + _rng.randf_range(-2.2, 2.2)
			var z := -27.0 + float(j) * 7.7 + _rng.randf_range(-2.2, 2.2)
			if absf(x - sin(z * 0.18) * 3.0) < 4.2:
				continue
			_add_tree(Vector3(x, 0.0, z), _rng.randf_range(0.7, 1.3))
			_collider(Vector3(x, 1.6, z), Vector3(0.55, 3.2, 0.55))
	for i in range(22):
		_add_bush(Vector3(_rng.randf_range(-27.0, 27.0), 0.0, _rng.randf_range(-27.0, 27.0)), _rng.randf_range(0.5, 1.0))
	# Troncos caídos y rocas.
	_beam(Vector3(-12.0, 0.35, 9.0), Vector3(-6.0, 0.9, 13.0), 0.28, "bark")
	_beam(Vector3(14.0, 0.3, -8.0), Vector3(8.0, 0.7, -12.0), 0.24, "bark")
	for i in range(10):
		var p := Vector3(_rng.randf_range(-26.0, 26.0), 0.15, _rng.randf_range(-26.0, 26.0))
		add_sphere("concrete", p, Vector3(_rng.randf_range(0.5, 1.4), _rng.randf_range(0.3, 0.7), _rng.randf_range(0.5, 1.4)))
	# Pozo de tirador y sacos.
	_add_sandbag_wall(Vector3(0.0, 0.02, -4.0), 3.2, 0.4)
	_add_sandbag_wall(Vector3(-8.0, 0.02, -18.0), 2.8, PI * 0.5)
	_add_foxhole(Vector3(6.0, 0.0, 4.0))
	_add_foxhole(Vector3(-4.0, 0.0, -10.0))
	_add_crates(Vector3(-3.5, 0.0, 14.0), 0.2)
	_add_barrel(Vector3(4.2, 0.0, 15.0))
	for z in [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]:
		_mark_spawn(Vector3(sin(z * 0.18) * 3.0 + _rng.randf_range(-2.0, 2.0), 0.05, z))
	for p in [Vector3(-3.2, 0.05, 14.2), Vector3(4.4, 0.05, 15.2), Vector3(0.0, 0.05, -4.0), Vector3(6.2, 0.05, 4.2)]:
		_mark_loot(p)


func _add_foxhole(pos: Vector3) -> void:
	# Foso bajo y parapeto de sacos alrededor.
	add_cyl("soil", pos + Vector3(0, -0.02, 0), 1.8, 0.05, Vector3.ZERO)
	for i in range(6):
		var a := TAU * float(i) / 6.0
		add_sandbag("sandbag", pos + Vector3(cos(a) * 1.7, 0.22, sin(a) * 1.7), a, 0.62, 0.23, 0.38)
		add_sandbag("sandbag_dark", pos + Vector3(cos(a) * 1.6, 0.44, sin(a) * 1.6), a, 0.62, 0.23, 0.38)
	_collider(pos + Vector3(0, 0.3, 0), Vector3(3.4, 0.6, 3.4))


# --- Trincheras -------------------------------------------------------------

func _build_trenches() -> void:
	# Red de trincheras: parapetos de tierra a ambos lados de corredores de 3.6 m.
	_trench_x(0.0, -26.0, 26.0)
	_trench_x(-14.0, -20.0, 20.0)
	_trench_x(14.0, -20.0, 20.0)
	_trench_z(-12.0, -16.0, 16.0)
	_trench_z(12.0, -16.0, 16.0)
	# Puestos de tiro y nidos de ametralladora.
	_add_bunker(Vector3(0.0, 0.0, -16.0), 0.0, true)
	_add_bunker(Vector3(0.0, 0.0, 16.0), PI, true)
	_add_sandbag_wall(Vector3(-20.0, 0.02, -7.0), 4.0, PI * 0.5)
	_add_sandbag_wall(Vector3(20.0, 0.02, 7.0), 4.0, PI * 0.5)
	# Tablones de paso, cajas y alambre.
	for i in range(10):
		var x := -24.0 + float(i) * 5.0
		add_box("wood", Vector3(x, 0.035, _rng.randf_range(-0.6, 0.6)), Vector3(2.2, 0.03, 0.9), _rng.randf_range(-0.2, 0.2))
	_add_crates(Vector3(-22.0, 0.0, -15.0), 0.1)
	_add_crates(Vector3(22.0, 0.0, 15.0), -0.2)
	_add_barrel(Vector3(-23.0, 0.0, 15.0))
	_add_barrel(Vector3(23.0, 0.0, -15.0))
	_add_stretcher(Vector3(8.0, 0.0, 0.0))
	for x in [-20.0, -12.0, -4.0, 4.0, 12.0, 20.0]:
		_mark_spawn(Vector3(x, 0.05, _rng.randf_range(-1.5, 1.5)))
	for p in [Vector3(-22.0, 0.05, -15.0), Vector3(22.0, 0.05, 15.0), Vector3(-23.0, 0.05, 15.0), Vector3(8.0, 0.05, 0.0)]:
		_mark_loot(p)


func _trench_x(z: float, x0: float, x1: float) -> void:
	var mid := (x0 + x1) * 0.5
	var length := x1 - x0
	for side in [-1.0, 1.0]:
		var s: float = side
		add_box("soil", Vector3(mid, 0.6, z + s * 2.4), Vector3(length, 1.2, 1.1))
		_collider(Vector3(mid, 0.6, z + s * 2.4), Vector3(length, 1.2, 1.1))
		_add_sandbag_wall(Vector3(mid, 1.22, z + s * 2.4), length - 0.4, PI * 0.5, 1)
	# Suelo de tablones del corredor.
	add_box("wood", Vector3(mid, 0.02, z), Vector3(length, 0.04, 3.4))


func _trench_z(x: float, z0: float, z1: float) -> void:
	var mid := (z0 + z1) * 0.5
	var length := z1 - z0
	for side in [-1.0, 1.0]:
		var s: float = side
		add_box("soil", Vector3(x + s * 2.4, 0.6, mid), Vector3(1.1, 1.2, length))
		_collider(Vector3(x + s * 2.4, 0.6, mid), Vector3(1.1, 1.2, length))
		_add_sandbag_wall(Vector3(x + s * 2.4, 1.22, mid), length - 0.4, 0.0, 1)
	add_box("wood", Vector3(x, 0.02, mid), Vector3(3.4, 0.04, length))


func _add_stretcher(pos: Vector3) -> void:
	add_box("wood", pos + Vector3(0, 0.22, 0), Vector3(0.7, 0.05, 2.0))
	add_box("plaster_grey", pos + Vector3(0, 0.27, 0), Vector3(0.55, 0.05, 1.8))
	for s in [-1.0, 1.0]:
		add_cyl("wood_dark", pos + Vector3(-0.34, 0.0, float(s) * 0.9), 0.04, 0.24)
		add_cyl("wood_dark", pos + Vector3(0.34, 0.0, float(s) * 0.9), 0.04, 0.24)


# --- Puesto de suministros --------------------------------------------------

func _build_supply() -> void:
	# Zona vallada con tiendas, pilas de cajas y depósitos.
	_fence(Vector3(-20.0, 0.0, -18.0), Vector3(20.0, 0.0, -18.0), 1.6)
	_fence(Vector3(-20.0, 0.0, -18.0), Vector3(-20.0, 0.0, 18.0), 1.6)
	_fence(Vector3(20.0, 0.0, -18.0), Vector3(20.0, 0.0, 18.0), 1.6)
	for i in range(3):
		_add_tent(Vector3(-14.0 + float(i) * 13.0, 0.0, 6.0))
	# Mesas de munición y cajas.
	for i in range(6):
		_add_crates(Vector3(-16.0 + float(i) * 6.4, 0.0, -8.0), _rng.randf_range(-0.3, 0.3))
		_add_barrel(Vector3(-14.0 + float(i) * 6.0, 0.0, -13.0))
	_add_wrecked_truck(Vector3(0.0, 0.02, -14.5), PI * 0.5)
	# Camión de suministros intacto (cabina + caja).
	_add_supply_truck(Vector3(-12.0, 0.0, -2.0), 0.4)
	# Poste con bandera y faroles.
	add_cyl("metal", Vector3(18.0, 0.0, 0.0), 0.07, 6.0)
	add_box("plaster_grey", Vector3(19.2, 5.4, 0.0), Vector3(2.3, 1.4, 0.06))
	_add_street_lamp(Vector3(-19.0, 0.0, 0.0), 1.0, 0.0)
	for z in [-14.0, -8.0, 0.0, 8.0, 14.0]:
		_mark_spawn(Vector3(_rng.randf_range(-6.0, 6.0), 0.05, z))
	for p in [Vector3(-14.0, 0.05, -7.6), Vector3(-7.6, 0.05, -7.6), Vector3(-1.2, 0.05, -7.6), Vector3(4.4, 0.05, -7.6), Vector3(-12.0, 0.05, -13.0)]:
		_mark_loot(p)


func _add_tent(pos: Vector3) -> void:
	# Tienda A-frame de campaña.
	for s in [-1.0, 1.0]:
		var sg: float = s
		add_box_xf("concrete" if sg > 0 else "plaster_grey",
			Transform3D(Basis(Vector3(0, 0, 1), sg * 0.62), pos + Vector3(sg * 1.15, 1.1, 0)),
			Vector3(2.6, 0.06, 4.2))
	add_box("dark", pos + Vector3(0, 1.0, -2.02), Vector3(4.1, 2.0, 0.08), 0.0, 1.0)
	_collider(pos + Vector3(0, 1.0, 0), Vector3(4.2, 2.0, 4.3))
	# Cajas dentro.
	_add_crates_inline(pos + Vector3(0.8, 0.0, 0.6))


func _add_crates_inline(pos: Vector3) -> void:
	add_box("wood", pos + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.7))
	add_box("wood_dark", pos + Vector3(0, 0.62, 0), Vector3(0.94, 0.06, 0.74))


func _add_supply_truck(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	add_box_xf("metal_green", Transform3D(b, pos + b * Vector3(0, 1.0, -1.6)), Vector3(2.0, 1.3, 1.6))
	add_box_xf("glass", Transform3D(b, pos + b * Vector3(0, 1.45, -2.35)), Vector3(1.7, 0.5, 0.06))
	add_box_xf("metal_green", Transform3D(b, pos + b * Vector3(0, 1.25, 0.9)), Vector3(2.2, 2.3, 3.4))
	add_box_xf("wood", Transform3D(b, pos + b * Vector3(0, 0.55, 0.9)), Vector3(2.2, 0.12, 3.4))
	for sx in [-1.0, 1.0]:
		for wz in [-1.7, 1.5]:
			add_box_xf("rubber", Transform3D(b * Basis(Vector3(0, 0, 1), PI * 0.5), pos + b * Vector3(float(sx) * 1.0, 0.45, float(wz))), Vector3(0.9, 0.32, 0.9))
	_collider(pos + Vector3(0, 1.1, 0), Vector3(2.4, 2.2, 6.0), yaw)


# --- Base militar enemiga ---------------------------------------------------

func _build_enemy_base() -> void:
	# Perímetro con alambrada y puerta.
	for i in range(10):
		var x := -25.0 + float(i) * 5.0
		if absf(x) < 4.0:
			continue
		_add_barbed_wire(Vector3(x, 0.0, -20.0), Vector3(x + 5.0, 0.0, -20.0))
	for i in range(8):
		var z := -20.0 + float(i) * 5.0
		_add_barbed_wire(Vector3(-22.0, 0.0, z), Vector3(-22.0, 0.0, z + 5.0))
		_add_barbed_wire(Vector3(22.0, 0.0, z), Vector3(22.0, 0.0, z + 5.0))
	_add_bunker(Vector3(-15.0, 0.0, 0.0), 0.0)
	_add_bunker(Vector3(15.0, 0.0, 0.0), PI)
	_add_watchtower(Vector3(18.0, 0.0, -14.0))
	_add_watchtower(Vector3(-18.0, 0.0, 14.0))
	_add_barracks(Vector3(0.0, 0.0, 12.0), 0.0)
	_add_barracks(Vector3(0.0, 0.0, -10.0), PI)
	_add_supply_truck(Vector3(8.0, 0.0, -4.0), PI * 0.5)
	_add_wrecked_truck(Vector3(-8.0, 0.02, 5.0), 0.3)
	_add_sandbag_wall(Vector3(0.0, 0.02, -18.0), 6.0, 0.0)
	_add_sandbag_wall(Vector3(-10.0, 0.02, 6.0), 3.4, PI * 0.5)
	_add_hedgehog(Vector3(5.0, 0.0, -16.0), 0.2)
	add_cyl("metal", Vector3(0.0, 0.0, 0.0), 0.08, 7.0)
	add_box("dark", Vector3(1.3, 6.2, 0.0), Vector3(2.4, 1.5, 0.05))
	for z in [-16.0, -10.0, -4.0, 2.0, 8.0, 14.0]:
		_mark_spawn(Vector3(_rng.randf_range(-8.0, 8.0), 0.05, z))
	for p in [Vector3(8.0, 0.05, -5.5), Vector3(-8.0, 0.05, 5.6), Vector3(0.0, 0.05, 18.0), Vector3(18.0, 0.05, -12.0)]:
		_mark_loot(p)


func _add_bunker(pos: Vector3, yaw: float, open_top: bool = false) -> void:
	var b := Basis(Vector3.UP, yaw)
	# Muros de hormigón gruesos.
	add_box_xf("concrete", Transform3D(b, pos + b * Vector3(0, 0.9, -2.2)), Vector3(6.4, 1.8, 0.8))
	add_box_xf("concrete", Transform3D(b, pos + b * Vector3(-2.8, 0.9, 0)), Vector3(0.8, 1.8, 4.4))
	add_box_xf("concrete", Transform3D(b, pos + b * Vector3(2.8, 0.9, 0)), Vector3(0.8, 1.8, 4.4))
	add_box_xf("concrete", Transform3D(b, pos + b * Vector3(0, 0.9, 2.2)), Vector3(6.4, 1.8, 0.8))
	if not open_top:
		add_box_xf("concrete", Transform3D(b, pos + b * Vector3(0, 2.0, 0)), Vector3(7.0, 0.5, 5.2))
	# Tronera frontal.
	add_box_xf("dark", Transform3D(b, pos + b * Vector3(0, 1.35, -2.62)), Vector3(3.4, 0.4, 0.1))
	_collider(pos + b * Vector3(0, 0.9, -2.2), Vector3(6.4, 1.8, 0.8), yaw)
	_collider(pos + b * Vector3(-2.8, 0.9, 0), Vector3(0.8, 1.8, 4.4), yaw)
	_collider(pos + b * Vector3(2.8, 0.9, 0), Vector3(0.8, 1.8, 4.4), yaw)
	_collider(pos + b * Vector3(0, 0.9, 2.2), Vector3(6.4, 1.8, 0.8), yaw)
	_add_crates_inline(pos + b * Vector3(-1.4, 0, 0.6))


func _add_watchtower(pos: Vector3) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box("wood_dark", pos + Vector3(float(sx) * 1.4, 3.0, float(sz) * 1.4), Vector3(0.22, 6.0, 0.22))
			# Cruces de refuerzo.
			add_box_xf("wood", Transform3D(Basis(Vector3(0, 0, 1), 0.6), pos + Vector3(float(sx) * 1.4, 2.0, float(sz) * 1.4)), Vector3(0.12, 3.0, 0.12))
	add_box("wood", pos + Vector3(0, 6.0, 0), Vector3(3.6, 0.22, 3.6))
	# Barandilla y techo.
	for s in [-1.0, 1.0]:
		add_box("wood_dark", pos + Vector3(float(s) * 1.7, 6.7, 0), Vector3(0.1, 1.2, 3.4))
		add_box("wood_dark", pos + Vector3(0, 6.7, float(s) * 1.7), Vector3(3.4, 1.2, 0.1))
	add_box_xf("roof", Transform3D(Basis(Vector3(0, 0, 1), 0.12), pos + Vector3(0, 7.5, 0)), Vector3(4.4, 0.16, 4.4))
	# Escalera.
	for i in range(8):
		add_box("wood", pos + Vector3(-1.4, 0.4 + float(i) * 0.72, -2.0 + float(i) * 0.28), Vector3(1.1, 0.08, 0.3))
	_collider(pos + Vector3(0, 3.0, 0), Vector3(3.2, 6.0, 3.2))


func _add_barracks(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	add_box_xf("plaster_green", Transform3D(b, pos + Vector3(0, 1.5, 0)), Vector3(9.0, 3.0, 5.0))
	_collider(pos + Vector3(0, 1.5, 0), Vector3(9.0, 3.0, 5.0), yaw)
	for sgn in [-1.0, 1.0]:
		var sg: float = sgn
		add_box_xf("roof", Transform3D(b * Basis(Vector3(0, 0, 1), sg * 0.4), pos + b * Vector3(sg * 2.2, 3.5, 0)), Vector3(4.9, 0.14, 5.4))
	# Puerta y ventanas.
	add_box_xf("wood_dark", Transform3D(b, pos + b * Vector3(0, 1.0, 2.52)), Vector3(1.2, 2.0, 0.08))
	for x in [-3.0, 3.0]:
		add_box_xf("dark", Transform3D(b, pos + b * Vector3(x, 1.7, 2.52)), Vector3(1.1, 0.9, 0.06))


func _add_barbed_wire(from: Vector3, to: Vector3) -> void:
	add_rod("metal", from + Vector3(0, 0.4, 0), to + Vector3(0, 0.4, 0), 0.015)
	add_rod("metal", from + Vector3(0, 0.8, 0), to + Vector3(0, 0.8, 0), 0.015)
	add_rod("metal", from + Vector3(0, 1.2, 0), to + Vector3(0, 1.2, 0), 0.015)
	var steps := maxi(2, int(from.distance_to(to) / 0.6))
	for i in range(steps):
		var p := from.lerp(to, float(i) / float(steps))
		add_box_xf("metal", Transform3D(Basis.from_euler(Vector3(_rng.randf_range(0, TAU), _rng.randf_range(0, TAU), _rng.randf_range(0, TAU))), p + Vector3(0, 0.8, 0)), Vector3(0.22, 0.02, 0.02))
		if i % 2 == 0:
			add_box("metal", p + Vector3(0, 0.6, 0), Vector3(0.07, 1.2, 0.07))


# --- Zona industrial --------------------------------------------------------

func _build_industrial() -> void:
	_add_factory(Vector3(0.0, 0.0, 2.0))
	# Chimeneas.
	for p in [Vector3(-20.0, 0.0, -16.0), Vector3(-24.0, 0.0, -6.0)]:
		add_cyl("brick", p, 1.4, 14.0)
		add_cyl("curb", p + Vector3(0, 14.0, 0), 1.55, 0.5)
	# Depósitos cilíndricos.
	for i in range(3):
		add_cyl("metal_green", Vector3(16.0 + float(i) * 4.0, 0.0, -14.0), 1.8, 4.0)
		add_cyl("rust", Vector3(16.0 + float(i) * 4.0, 4.0, -14.0), 1.85, 0.2)
	# Tuberías elevadas.
	add_rod("rust", Vector3(-24.0, 3.2, 12.0), Vector3(20.0, 3.2, 12.0), 0.18)
	add_rod("rust", Vector3(-24.0, 3.2, 12.0), Vector3(-24.0, 3.2, -16.0), 0.18)
	for i in range(8):
		add_box("metal", Vector3(-20.0 + float(i) * 5.5, 1.6, 12.0), Vector3(0.16, 3.2, 0.16))
	# Vías del tren.
	for i in range(2):
		add_box("metal", Vector3(0, 0.06, -22.0 + float(i) * 1.5), Vector3(58.0, 0.08, 0.12))
	for i in range(30):
		add_box("wood_dark", Vector3(-29.0 + float(i) * 2.0, 0.03, -21.25), Vector3(0.5, 0.08, 3.0))
	# Vagones volcados y contenedores.
	_add_train_wagon(Vector3(-12.0, 0.0, -20.0), 0.0)
	_add_train_wagon(Vector3(10.0, 0.0, -19.6), 0.15)
	for i in range(4):
		add_box("rust" if i % 2 == 0 else "metal_green", Vector3(22.0, 1.25, 8.0 + float(i) * 3.2), Vector3(2.4, 2.5, 3.0), 0.08 * float(i))
		_collider(Vector3(22.0, 1.25, 8.0 + float(i) * 3.2), Vector3(2.4, 2.5, 3.0))
	_add_crates(Vector3(-18.0, 0.0, 8.0), 0.3)
	_add_barrel(Vector3(-22.0, 0.0, 4.0))
	_add_barrel(Vector3(-21.0, 0.0, 3.2))
	for z in [-20.0, -14.0, -8.0, -2.0, 4.0, 10.0, 16.0]:
		_mark_spawn(Vector3(_rng.randf_range(-8.0, 8.0), 0.05, z))
	for p in [Vector3(-18.0, 0.05, 8.4), Vector3(22.0, 0.05, 5.0), Vector3(-21.5, 0.05, 3.6), Vector3(0.0, 0.05, -8.0)]:
		_mark_loot(p)


func _add_factory(pos: Vector3) -> void:
	var w := 30.0
	var d := 22.0
	var h := 9.0
	# Muros laterales y trasero.
	add_box("concrete", pos + Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.7, h, d))
	_collider(pos + Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.7, h, d))
	add_box("concrete", pos + Vector3(w * 0.5, h * 0.5, 0), Vector3(0.7, h, d))
	_collider(pos + Vector3(w * 0.5, h * 0.5, 0), Vector3(0.7, h, d))
	add_box("brick_ruin", pos + Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.7))
	_collider(pos + Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.7))
	# Fachada con dos huecos de portón.
	for s in [-1.0, 1.0]:
		var sg: float = s
		add_box("concrete", pos + Vector3(sg * 11.0, h * 0.5, d * 0.5), Vector3(8.0, h, 0.7))
		_collider(pos + Vector3(sg * 11.0, h * 0.5, d * 0.5), Vector3(8.0, h, 0.7))
	add_box("concrete", pos + Vector3(0, h * 0.75, d * 0.5), Vector3(14.0, h * 0.5, 0.7))
	# Techo con lucernarios.
	add_box("roof", pos + Vector3(0, h + 0.2, 0), Vector3(w + 1.0, 0.4, d + 1.0))
	for i in range(4):
		add_box("glass", pos + Vector3(-9.0 + float(i) * 6.0, h + 0.45, 0), Vector3(2.8, 0.1, d * 0.7))
	# Estructura interior: pilares, viga puente y maquinaria.
	for i in range(4):
		for s in [-1.0, 1.0]:
			add_box("metal", pos + Vector3(float(s) * 6.0, h * 0.5, -7.0 + float(i) * 5.0), Vector3(0.4, h, 0.4))
	add_box("metal", pos + Vector3(0, h - 0.6, 0), Vector3(w - 1.0, 0.5, 0.5))
	add_box_xf("rust", Transform3D(Basis(Vector3.UP, 0.2), pos + Vector3(-8.0, 1.0, -4.0)), Vector3(4.0, 2.0, 2.4))
	_add_machine(pos + Vector3(4.0, 0.0, -6.0))
	_add_machine(pos + Vector3(9.0, 0.0, -2.0))


func _add_machine(pos: Vector3) -> void:
	add_box("metal", pos + Vector3(0, 0.8, 0), Vector3(2.6, 1.6, 2.0))
	add_box("rust", pos + Vector3(0, 1.7, 0), Vector3(1.8, 0.3, 1.4))
	add_cyl("metal", pos + Vector3(-1.5, 0.0, 0), 0.25, 1.3)
	add_cyl("metal", pos + Vector3(1.5, 0.0, 0.4), 0.2, 1.1)
	_collider(pos + Vector3(0, 0.8, 0), Vector3(2.8, 1.6, 2.2))


func _add_train_wagon(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	add_box_xf("rust", Transform3D(b, pos + Vector3(0, 1.3, 0)), Vector3(2.6, 2.6, 7.0))
	add_box_xf("wood", Transform3D(b, pos + Vector3(0, 2.4, 0)), Vector3(2.8, 0.2, 7.2))
	for s in [-1.0, 1.0]:
		add_box_xf("metal", Transform3D(b, pos + Vector3(float(s) * 1.0, 0.35, 0)), Vector3(0.3, 0.7, 6.4))
	_collider(pos + Vector3(0, 1.3, 0), Vector3(2.8, 2.6, 7.0), yaw)


# --- Puesto de observación ------------------------------------------------

func _build_observation() -> void:
	# Montículo con anillos de tierra y rocas.
	for i in range(4):
		var r := 9.0 - float(i) * 2.0
		add_cyl("soil", Vector3(0, float(i) * 0.35, 0), r, 0.4)
	_collider(Vector3(0, 0.7, 0), Vector3(18.0, 1.4, 18.0))
	# Torre de observación.
	_add_observation_tower(Vector3(0, 1.4, 0))
	# Sacos de arena en el borde del montículo.
	for i in range(10):
		var a := TAU * float(i) / 10.0
		_add_sandbag_wall(Vector3(cos(a) * 8.0, 1.35, sin(a) * 8.0), 3.0, a + PI * 0.5, 1)
	# Materiales: radio, mesa de mapas, cajas.
	add_box("wood", Vector3(4.0, 1.65, -3.0), Vector3(2.4, 0.1, 1.4))
	add_box("dark", Vector3(4.0, 1.72, -3.0), Vector3(2.0, 0.06, 1.1), 0.2, 1.0)
	add_box("metal", Vector3(4.2, 2.0, -3.0), Vector3(0.5, 0.5, 0.4))
	add_rod("metal", Vector3(4.2, 2.2, -3.0), Vector3(5.6, 5.0, -3.4), 0.02)
	add_box("metal_green", Vector3(-5.0, 1.8, 2.0), Vector3(1.2, 0.9, 0.8))
	_add_crates(Vector3(-6.0, 1.4, -4.0), 0.2)
	_add_tent(Vector3(-12.0, 0.0, 8.0))
	for i in range(6):
		_mark_spawn(Vector3(_rng.randf_range(-18.0, 18.0), 0.05, _rng.randf_range(-18.0, 18.0)))
	for p in [Vector3(4.2, 1.8, -3.0), Vector3(-6.0, 1.45, -4.0), Vector3(-12.0, 0.05, 6.0), Vector3(8.0, 0.05, 6.0)]:
		_mark_loot(p)


func _add_observation_tower(pos: Vector3) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box("metal", pos + Vector3(float(sx) * 1.6, 4.0, float(sz) * 1.6), Vector3(0.18, 8.0, 0.18))
	add_box("metal", pos + Vector3(0, 4.0, -1.6), Vector3(3.4, 0.12, 0.12))
	add_box("metal", pos + Vector3(0, 6.0, 1.6), Vector3(3.4, 0.12, 0.12))
	add_box("wood", pos + Vector3(0, 8.0, 0), Vector3(4.2, 0.25, 4.2))
	for s in [-1.0, 1.0]:
		add_box("wood_dark", pos + Vector3(float(s) * 2.0, 8.9, 0), Vector3(0.1, 1.5, 4.0))
		add_box("wood_dark", pos + Vector3(0, 8.9, float(s) * 2.0), Vector3(4.0, 1.5, 0.1))
	add_box_xf("roof", Transform3D(Basis(Vector3(0, 0, 1), 0.14), pos + Vector3(0, 9.8, 0)), Vector3(5.2, 0.16, 5.2))
	# Escalera de servicio.
	for i in range(10):
		add_box("metal", pos + Vector3(2.0, 0.5 + float(i) * 0.78, 0.0), Vector3(0.9, 0.06, 0.28))
	_collider(pos + Vector3(0, 4.0, 0), Vector3(3.6, 8.0, 3.6))


# --- Campo de batalla abierto ---------------------------------------------

func _build_open_field() -> void:
	# Cráteres de artillería.
	for i in range(9):
		_add_crater(Vector3(_rng.randf_range(-24.0, 24.0), 0.0, _rng.randf_range(-24.0, 24.0)), _rng.randf_range(1.8, 4.2))
	# Tanques y vehículos destruidos.
	_add_wrecked_tank(Vector3(-14.0, 0.0, -8.0), 0.4)
	_add_wrecked_tank(Vector3(15.0, 0.0, 10.0), PI - 0.3)
	_add_wrecked_truck(Vector3(4.0, 0.02, -18.0), 0.8)
	# Erizos, alambre y trincheras someras.
	for i in range(8):
		_add_hedgehog(Vector3(_rng.randf_range(-24.0, 24.0), 0.0, _rng.randf_range(-24.0, 24.0)), _rng.randf_range(0, TAU))
	_add_barbed_wire(Vector3(-10.0, 0.0, 20.0), Vector3(10.0, 0.0, 20.0))
	_add_barbed_wire(Vector3(-18.0, 0.0, -20.0), Vector3(6.0, 0.0, -20.0))
	_add_sandbag_wall(Vector3(0.0, 0.02, 4.0), 4.4, 0.1)
	_add_sandbag_wall(Vector3(-6.0, 0.02, -12.0), 3.6, PI * 0.5)
	# Árboles dispersos y matojos.
	for i in range(6):
		_add_tree(Vector3(_rng.randf_range(-26.0, 26.0), 0.0, _rng.randf_range(-26.0, 26.0)), _rng.randf_range(0.7, 1.1))
	for i in range(10):
		_add_bush(Vector3(_rng.randf_range(-27.0, 27.0), 0.0, _rng.randf_range(-27.0, 27.0)), _rng.randf_range(0.5, 0.9))
	_add_crates(Vector3(-2.0, 0.0, 16.0), 0.1)
	_add_barrel(Vector3(1.0, 0.0, 16.5))
	for z in [-22.0, -15.0, -8.0, -1.0, 6.0, 13.0, 20.0]:
		_mark_spawn(Vector3(_rng.randf_range(-10.0, 10.0), 0.05, z))
	for p in [Vector3(-2.0, 0.05, 16.4), Vector3(1.2, 0.05, 16.8), Vector3(-14.0, 0.05, -6.0), Vector3(15.0, 0.05, 12.0)]:
		_mark_loot(p)


func _add_crater(center: Vector3, radius: float) -> void:
	# Fondo hundido oscuro y anillo de tierra removida.
	add_cyl("dark", center + Vector3(0, -0.02, 0), radius * 0.82, 0.05, Vector3.ZERO)
	for i in range(14):
		var a := TAU * float(i) / 14.0 + _rng.randf_range(-0.2, 0.2)
		var r := radius * _rng.randf_range(0.75, 1.05)
		var p := center + Vector3(cos(a) * r, 0.05, sin(a) * r)
		add_box_xf("soil", Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0, TAU), _rng.randf_range(-0.4, 0.4))), p), Vector3(_rng.randf_range(0.5, 1.2), _rng.randf_range(0.15, 0.4), _rng.randf_range(0.5, 1.2)))
	# Restos metálicos.
	if _rng.randf() < 0.6:
		add_box_xf("rust", Transform3D(Basis.from_euler(Vector3(_rng.randf_range(0, TAU), _rng.randf_range(0, TAU), _rng.randf_range(0, TAU))), center + Vector3(0, 0.1, 0)), Vector3(0.6, 0.08, 1.4))


func _add_wrecked_tank(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	add_box_xf("rust", Transform3D(b, pos + b * Vector3(0, 0.75, 0)), Vector3(3.0, 1.1, 5.4))
	add_box_xf("rust", Transform3D(b, pos + b * Vector3(0, 1.5, -0.4)), Vector3(2.0, 0.8, 2.2))
	add_rod("metal", pos + b * Vector3(0, 1.6, -1.4), pos + b * Vector3(0, 1.7, -4.4), 0.09)
	for s in [-1.0, 1.0]:
		var sg: float = s
		add_box_xf("metal", Transform3D(b, pos + b * Vector3(sg * 1.65, 0.45, 0)), Vector3(0.5, 0.9, 5.6))
		for i in range(5):
			add_cyl("metal", pos + b * Vector3(sg * 1.65, 0.32, -2.2 + float(i) * 1.05), 0.34, 0.22, Vector3(PI * 0.5, 0, 0))
	# Torreta abierta y humo de óxido.
	add_box_xf("dark", Transform3D(b, pos + b * Vector3(0, 1.62, -0.4)), Vector3(1.4, 0.16, 1.4))
	_collider(pos + b * Vector3(0, 0.9, 0), Vector3(3.6, 1.8, 5.6), yaw)

