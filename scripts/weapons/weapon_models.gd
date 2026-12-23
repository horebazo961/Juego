class_name WeaponModels
extends RefCounted
## Modelos procedurales de armas FPS de WWII Combat (Etapa 08.2).
## Siluetas reconocibles construidas con primitivas y materiales compartidos
## (sin texturas externas ni recursos duplicados). Convención local:
##   -Z = hacia delante (cañón), +Y = arriba, +X = derecha.
## Cada arma devuelve un diccionario con su raíz, piezas animables y anclas de vista.

const KAR98K := "kar98k"
const GARAND := "garand"
const MP40 := "mp40"
const PISTOL := "pistol"
const GRENADE := "grenade"

static var _materials: Dictionary = {}
const WOOD_TEX := "res://assets/textures/world/wood_planks.jpg"


static func _apply_wood_grain(m: StandardMaterial3D, tint: Color, tile: float) -> void:
	# Reutiliza la madera CC0 de Poly Haven (ya usada en el escenario) con proyección
	# triplanar: da veta real a las culatas sin texturas nuevas ni materiales duplicados.
	m.albedo_texture = load(WOOD_TEX)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(tile, tile, tile)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.58


static func _mat(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.7
	match key:
		"wood":
			_apply_wood_grain(m, Color(0.56, 0.38, 0.25), 2.6)
		"wood_light":
			_apply_wood_grain(m, Color(0.76, 0.58, 0.40), 2.4)
		"wood_dark":
			_apply_wood_grain(m, Color(0.30, 0.21, 0.15), 2.8)
		"steel":
			m.albedo_color = Color(0.085, 0.09, 0.10)
			m.metallic = 0.75
			m.roughness = 0.36
		"steel_worn":
			m.albedo_color = Color(0.24, 0.24, 0.23)
			m.metallic = 0.7
			m.roughness = 0.42
		"black":
			m.albedo_color = Color(0.035, 0.036, 0.04)
			m.metallic = 0.45
			m.roughness = 0.48
		"brass":
			m.albedo_color = Color(0.72, 0.55, 0.22)
			m.metallic = 0.85
			m.roughness = 0.32
		"glove":
			m.albedo_color = Color(0.21, 0.18, 0.12)
			m.roughness = 0.92
		"glove_light":
			m.albedo_color = Color(0.30, 0.26, 0.17)
			m.roughness = 0.92
		"sleeve":
			m.albedo_color = Color(0.19, 0.21, 0.14)
			m.roughness = 0.95
		"flash":
			m.albedo_color = Color(1.0, 0.80, 0.38, 0.92)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color(1.0, 0.62, 0.18)
			m.emission_energy_multiplier = 3.5
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_:
			m.albedo_color = Color(0.5, 0.5, 0.5)
	_materials[key] = m
	return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: String, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _mat(mat)
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: String, rot_deg: Vector3 = Vector3.ZERO, top_radius: float = -1.0, segments: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _mat(mat)
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, pos: Vector3, radius: float, mat: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.position = pos
	mi.material_override = _mat(mat)
	parent.add_child(mi)
	return mi


static func _limb(parent: Node3D, from: Vector3, to: Vector3, radius: float, mat: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius * 0.86
	cm.height = from.distance_to(to)
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.position = (from + to) * 0.5
	var dir := (to - from).normalized()
	if dir.length() > 0.01:
		mi.quaternion = Quaternion(Vector3.UP, dir)
	mi.material_override = _mat(mat)
	parent.add_child(mi)
	return mi


## Mano enguantada + antebrazo. Devuelve el nodo de la mano (pivote en la muñeca).
static func _hand(parent: Node3D, wrist: Vector3, side: float, forearm_dir: Vector3, mat_palm: String = "glove") -> Node3D:
	var hand := Node3D.new()
	hand.name = "ManoDerecha" if side > 0.0 else "ManoIzquierda"
	hand.position = wrist
	parent.add_child(hand)
	_box(hand, Vector3(0, 0.012, -0.03), Vector3(0.055, 0.062, 0.085), mat_palm)
	_box(hand, Vector3(-side * 0.032, 0.03, -0.045), Vector3(0.022, 0.026, 0.05), mat_palm, Vector3(0, 0, -side * 20.0))
	_box(hand, Vector3(side * 0.028, 0.038, -0.04), Vector3(0.018, 0.022, 0.06), mat_palm, Vector3(0, 0, side * 14.0))
	_limb(hand, Vector3(side * 0.01, -0.02, 0.02), forearm_dir, 0.028, "sleeve")
	_cyl(hand, Vector3(side * 0.01, -0.015, 0.015), 0.031, 0.03, "sleeve", Vector3(78.0, 0.0, 0.0), -1.0, 8)
	return hand


## Estrella plana de 8 puntas para el fogonazo (más legible que una esfera).
static func _make_flash_mesh(long_r: float, short_r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector2] = []
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var r := long_r if i % 2 == 0 else short_r
		points.append(Vector2(cos(a), sin(a)) * r)
	for i in range(8):
		var p0: Vector2 = points[i]
		var p1: Vector2 = points[(i + 1) % 8]
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(0.5 + p0.x * 4.0, 0.5 + p0.y * 4.0))
		st.add_vertex(Vector3(p0.x, p0.y, 0.0))
		st.set_uv(Vector2(0.5 + p1.x * 4.0, 0.5 + p1.y * 4.0))
		st.add_vertex(Vector3(p1.x, p1.y, 0.0))
	return st.commit()


static func _muzzle_nodes(root: Node3D, pos: Vector3) -> Dictionary:
	var flash := MeshInstance3D.new()
	flash.mesh = _make_flash_mesh(0.15, 0.048)
	flash.material_override = _mat("flash")
	flash.position = pos + Vector3(0, 0, -0.06)
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flash)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.30)
	light.omni_range = 4.5
	light.light_energy = 0.0
	light.position = pos + Vector3(0, 0.02, -0.08)
	light.shadow_enabled = false
	root.add_child(light)
	return {"flash": flash, "light": light}


static func build(kind: String) -> Dictionary:
	match kind:
		KAR98K:
			return _build_kar98k()
		GARAND:
			return _build_garand()
		MP40:
			return _build_mp40()
		PISTOL:
			return _build_pistol()
		GRENADE:
			return _build_grenade()
	return _build_kar98k()


# --- Kar98k: fusil de cerrojo alemán, culata y guardamanos de madera, cañón largo ---
static func _build_kar98k() -> Dictionary:
	var root := Node3D.new()
	root.name = "Kar98k"
	var body := Node3D.new()
	body.name = "Cuerpo"
	root.add_child(body)

	# Culata y guardamanos de madera.
	_box(body, Vector3(0, -0.045, 0.40), Vector3(0.058, 0.125, 0.30), "wood")
	_box(body, Vector3(0, 0.005, 0.25), Vector3(0.05, 0.05, 0.10), "wood", Vector3(8, 0, 0))
	_box(body, Vector3(0, -0.045, 0.205), Vector3(0.05, 0.082, 0.18), "wood")
	_box(body, Vector3(0, -0.022, -0.32), Vector3(0.054, 0.068, 0.72), "wood")
	_box(body, Vector3(0, 0.03, -0.30), Vector3(0.046, 0.036, 0.46), "wood_light")
	_box(body, Vector3(0, -0.045, 0.555), Vector3(0.064, 0.138, 0.022), "steel")
	# Banda de culata y refuerzos metálicos.
	_box(body, Vector3(0, -0.03, 0.30), Vector3(0.062, 0.092, 0.02), "steel_worn")
	_box(body, Vector3(0, -0.018, -0.12), Vector3(0.062, 0.078, 0.024), "steel_worn")
	_box(body, Vector3(0, -0.012, -0.42), Vector3(0.062, 0.07, 0.024), "steel_worn")
	# Cajón de mecanismos.
	_box(body, Vector3(0, 0.018, 0.055), Vector3(0.048, 0.058, 0.25), "steel")
	_box(body, Vector3(0, 0.002, -0.10), Vector3(0.05, 0.05, 0.07), "steel_worn")
	# Cerrojo animable (se desplaza en +Z al recargar/disparar).
	var bolt := Node3D.new()
	bolt.name = "Cerrojo"
	bolt.position = Vector3(0.026, 0.035, 0.07)
	body.add_child(bolt)
	_cyl(bolt, Vector3.ZERO, 0.015, 0.115, "steel_worn", Vector3(90, 0, 0), -1.0, 10)
	_limb(bolt, Vector3(0.008, 0.0, 0.02), Vector3(0.075, -0.022, 0.02), 0.009, "steel")
	_sphere(bolt, Vector3(0.08, -0.026, 0.02), 0.018, "steel")
	# Alza y punto de mira.
	_box(body, Vector3(0, 0.062, -0.13), Vector3(0.032, 0.022, 0.10), "steel")
	_box(body, Vector3(0, 0.078, -0.095), Vector3(0.026, 0.014, 0.016), "steel")
	_box(body, Vector3(0, 0.068, -0.70), Vector3(0.014, 0.04, 0.02), "steel")
	_box(body, Vector3(-0.014, 0.075, -0.70), Vector3(0.006, 0.03, 0.02), "steel")
	_box(body, Vector3(0.014, 0.075, -0.70), Vector3(0.006, 0.03, 0.02), "steel")
	# Cañón y boca.
	_cyl(body, Vector3(0, 0.038, -0.42), 0.0125, 0.62, "steel", Vector3(90, 0, 0), -1.0, 10)
	_cyl(body, Vector3(0, 0.038, -0.735), 0.017, 0.04, "steel", Vector3(90, 0, 0), -1.0, 10)
	_cyl(body, Vector3(0, -0.03, -0.50), 0.005, 0.42, "steel_worn", Vector3(90, 0, 0), -1.0, 6)
	# Correa lateral.
	_box(body, Vector3(-0.036, -0.055, -0.12), Vector3(0.008, 0.024, 0.52), "wood_dark", Vector3(0, 0, 4))
	# Manos.
	var right := _hand(root, Vector3(0.004, -0.075, 0.185), 1.0, Vector3(0.12, -0.20, 0.42), "glove")
	var left := _hand(root, Vector3(-0.004, -0.062, -0.30), -1.0, Vector3(-0.16, -0.22, 0.10), "glove")
	var muzzle := Vector3(0, 0.038, -0.76)
	var fx := _muzzle_nodes(root, muzzle)
	return {
		"root": root, "body": body, "bolt": bolt, "mag": null, "clip": null, "slide": null,
		"left_hand": left, "right_hand": right,
		"left_rest": left.position, "right_rest": right.position,
		"muzzle": muzzle, "flash": fx.flash, "light": fx.light,
		"base_pos": Vector3(0.24, -0.235, -0.58), "ads_pos": Vector3(0.0, -0.068, -0.62),
		"eject": Vector3(0.04, 0.05, 0.05),
	}


# --- M1 Garand: fusil semiautomático USA, cilindro de gases, peine en bloque ---
static func _build_garand() -> Dictionary:
	var root := Node3D.new()
	root.name = "M1_Garand"
	var body := Node3D.new()
	body.name = "Cuerpo"
	root.add_child(body)

	# Madera (arce claro).
	_box(body, Vector3(0, -0.048, 0.41), Vector3(0.06, 0.13, 0.30), "wood_light")
	_box(body, Vector3(0, 0.002, 0.25), Vector3(0.052, 0.05, 0.11), "wood_light", Vector3(8, 0, 0))
	_box(body, Vector3(0, -0.048, 0.20), Vector3(0.052, 0.085, 0.18), "wood_light")
	_box(body, Vector3(0, -0.024, -0.31), Vector3(0.06, 0.074, 0.72), "wood_light")
	_box(body, Vector3(0, 0.034, -0.27), Vector3(0.05, 0.04, 0.42), "wood")
	_box(body, Vector3(0, -0.048, 0.565), Vector3(0.066, 0.14, 0.022), "steel_worn")
	# Cajón de mecanismos y cerrojo/varilla de carga (animable).
	_box(body, Vector3(0, 0.02, 0.055), Vector3(0.054, 0.066, 0.27), "steel_worn")
	_box(body, Vector3(0, 0.004, -0.11), Vector3(0.056, 0.056, 0.08), "steel")
	var bolt := Node3D.new()
	bolt.name = "Cerrojo"
	bolt.position = Vector3(0.04, 0.022, 0.0)
	body.add_child(bolt)
	_cyl(bolt, Vector3(0, 0, -0.22), 0.01, 0.50, "steel_worn", Vector3(90, 0, 0), -1.0, 8)
	_box(bolt, Vector3(0.014, 0.012, 0.035), Vector3(0.02, 0.022, 0.055), "steel")
	# Alza de dioptrías y punto de mira con orejeras.
	_box(body, Vector3(0, 0.072, -0.06), Vector3(0.04, 0.026, 0.05), "steel")
	_cyl(body, Vector3(0, 0.082, -0.06), 0.013, 0.03, "steel", Vector3(0, 0, 90), -1.0, 8)
	_box(body, Vector3(0, 0.07, -0.685), Vector3(0.016, 0.052, 0.022), "steel")
	_box(body, Vector3(-0.015, 0.082, -0.685), Vector3(0.006, 0.036, 0.026), "steel")
	_box(body, Vector3(0.015, 0.082, -0.685), Vector3(0.006, 0.036, 0.026), "steel")
	# Cañón, cilindro de gases y boca.
	_cyl(body, Vector3(0, 0.04, -0.43), 0.013, 0.58, "steel", Vector3(90, 0, 0), -1.0, 10)
	_cyl(body, Vector3(0, 0.006, -0.50), 0.018, 0.34, "steel", Vector3(90, 0, 0), -1.0, 10)
	_box(body, Vector3(0, 0.006, -0.675), Vector3(0.036, 0.036, 0.03), "steel_worn")
	_box(body, Vector3(0, -0.014, -0.60), Vector3(0.034, 0.03, 0.06), "steel_worn")
	# Peine en bloque (solo visible durante la recarga).
	var clip := Node3D.new()
	clip.name = "Peine"
	clip.position = Vector3(0, 0.095, 0.02)
	body.add_child(clip)
	_box(clip, Vector3.ZERO, Vector3(0.034, 0.062, 0.05), "brass")
	_box(clip, Vector3(0, 0.032, 0), Vector3(0.04, 0.01, 0.055), "steel_worn")
	clip.visible = false
	# Correa.
	_box(body, Vector3(-0.038, -0.06, -0.10), Vector3(0.008, 0.024, 0.50), "wood_dark", Vector3(0, 0, 4))
	# Manos.
	var right := _hand(root, Vector3(0.004, -0.078, 0.18), 1.0, Vector3(0.12, -0.20, 0.42), "glove")
	var left := _hand(root, Vector3(-0.004, -0.064, -0.28), -1.0, Vector3(-0.16, -0.22, 0.10), "glove")
	var muzzle := Vector3(0, 0.04, -0.74)
	var fx := _muzzle_nodes(root, muzzle)
	return {
		"root": root, "body": body, "bolt": bolt, "mag": null, "clip": clip, "slide": null,
		"left_hand": left, "right_hand": right,
		"left_rest": left.position, "right_rest": right.position,
		"muzzle": muzzle, "flash": fx.flash, "light": fx.light,
		"base_pos": Vector3(0.24, -0.235, -0.59), "ads_pos": Vector3(0.0, -0.071, -0.60),
		"eject": Vector3(0.04, 0.06, 0.05),
	}


# --- MP40: subfusil alemán de tubo, culata plegable, cargador largo ---
static func _build_mp40() -> Dictionary:
	var root := Node3D.new()
	root.name = "MP40"
	var body := Node3D.new()
	body.name = "Cuerpo"
	root.add_child(body)

	# Tubo de mecanismos y cañón.
	_cyl(body, Vector3(0, 0.032, -0.02), 0.024, 0.38, "black", Vector3(90, 0, 0), -1.0, 12)
	_cyl(body, Vector3(0, 0.032, -0.255), 0.027, 0.035, "steel_worn", Vector3(90, 0, 0), -1.0, 12)
	_cyl(body, Vector3(0, 0.032, -0.36), 0.012, 0.24, "steel", Vector3(90, 0, 0), -1.0, 10)
	_cyl(body, Vector3(0, 0.032, -0.475), 0.016, 0.03, "steel", Vector3(90, 0, 0), -1.0, 10)
	# Parte inferior, pistolete y guardamonte.
	_box(body, Vector3(0, -0.012, -0.02), Vector3(0.044, 0.05, 0.30), "black")
	_box(body, Vector3(0, -0.10, 0.10), Vector3(0.04, 0.135, 0.06), "black", Vector3(-18, 0, 0))
	_box(body, Vector3(0, -0.085, 0.103), Vector3(0.044, 0.085, 0.042), "wood_dark", Vector3(-18, 0, 0))
	_box(body, Vector3(0, -0.062, 0.035), Vector3(0.026, 0.01, 0.07), "steel_worn")
	_box(body, Vector3(0, -0.05, 0.045), Vector3(0.012, 0.026, 0.012), "steel", Vector3(18, 0, 0))
	# Boca de carga y palanca.
	_box(body, Vector3(0.024, 0.045, 0.04), Vector3(0.008, 0.014, 0.09), "steel")
	_box(body, Vector3(0.032, 0.05, 0.08), Vector3(0.022, 0.016, 0.02), "steel_worn")
	# Punto de mira y alza.
	_box(body, Vector3(0, 0.068, -0.44), Vector3(0.03, 0.035, 0.026), "black")
	_box(body, Vector3(0, 0.088, -0.44), Vector3(0.014, 0.018, 0.03), "steel")
	_box(body, Vector3(0, 0.067, 0.075), Vector3(0.028, 0.028, 0.03), "black")
	# Culata plegable desplegada (dos varillas + placa).
	_cyl(body, Vector3(-0.028, 0.035, 0.30), 0.007, 0.36, "steel_worn", Vector3(90, 0, 0), -1.0, 8)
	_cyl(body, Vector3(0.028, -0.005, 0.30), 0.007, 0.36, "steel_worn", Vector3(90, 0, 0), -1.0, 8)
	_box(body, Vector3(0, 0.012, 0.475), Vector3(0.072, 0.115, 0.02), "black")
	# Punto de anclaje de la correa.
	_cyl(body, Vector3(0.026, 0.03, -0.18), 0.014, 0.012, "steel_worn", Vector3(0, 0, 90), -1.0, 8)
	# Cargador recto (pieza animable).
	var mag := Node3D.new()
	mag.name = "Cargador"
	mag.position = Vector3(0, -0.02, -0.14)
	body.add_child(mag)
	_box(mag, Vector3(0, -0.175, 0), Vector3(0.03, 0.27, 0.048), "steel", Vector3(3, 0, 0))
	_box(mag, Vector3(0, -0.305, -0.008), Vector3(0.034, 0.025, 0.052), "steel_worn")
	_box(body, Vector3(0, -0.072, -0.14), Vector3(0.046, 0.1, 0.065), "black")
	# Manos.
	var right := _hand(root, Vector3(0.004, -0.098, 0.125), 1.0, Vector3(0.12, -0.20, 0.40), "glove")
	var left := _hand(root, Vector3(-0.004, -0.085, -0.14), -1.0, Vector3(-0.15, -0.20, 0.16), "glove")
	var muzzle := Vector3(0, 0.032, -0.50)
	var fx := _muzzle_nodes(root, muzzle)
	return {
		"root": root, "body": body, "bolt": null, "mag": mag, "clip": null, "slide": null,
		"left_hand": left, "right_hand": right,
		"left_rest": left.position, "right_rest": right.position,
		"muzzle": muzzle, "flash": fx.flash, "light": fx.light,
		"base_pos": Vector3(0.22, -0.205, -0.47), "ads_pos": Vector3(0.0, -0.060, -0.46),
		"eject": Vector3(0.04, 0.05, 0.03),
	}


# --- Pistola M1911: corredera, armazón, empuñadura con cachas de madera ---
static func _build_pistol() -> Dictionary:
	var root := Node3D.new()
	root.name = "M1911"
	var body := Node3D.new()
	body.name = "Cuerpo"
	root.add_child(body)

	# Corredera animable (retrocede al disparar).
	var slide := Node3D.new()
	slide.name = "Corredera"
	body.add_child(slide)
	_box(slide, Vector3(0, 0.035, -0.055), Vector3(0.034, 0.038, 0.215), "steel")
	_box(slide, Vector3(0, 0.057, -0.15), Vector3(0.008, 0.012, 0.02), "steel_worn")
	_box(slide, Vector3(0, 0.057, 0.035), Vector3(0.022, 0.012, 0.016), "steel_worn")
	for i in range(5):
		_box(slide, Vector3(0.018, 0.035, 0.0 + i * 0.012), Vector3(0.004, 0.03, 0.006), "steel_worn")
	_cyl(slide, Vector3(0, 0.035, -0.165), 0.008, 0.028, "steel_worn", Vector3(90, 0, 0), -1.0, 8)
	# Armazón.
	_box(body, Vector3(0, 0.008, -0.045), Vector3(0.032, 0.03, 0.19), "steel_worn")
	_box(body, Vector3(0, -0.012, -0.125), Vector3(0.03, 0.016, 0.04), "steel")
	_box(body, Vector3(0, -0.036, 0.0), Vector3(0.022, 0.01, 0.065), "steel")
	_box(body, Vector3(0, -0.022, 0.012), Vector3(0.01, 0.028, 0.012), "steel", Vector3(16, 0, 0))
	# Empuñadura inclinada con cachas de madera.
	_box(body, Vector3(0, -0.062, 0.062), Vector3(0.032, 0.118, 0.062), "steel_worn", Vector3(-15, 0, 0))
	_box(body, Vector3(-0.018, -0.062, 0.062), Vector3(0.006, 0.092, 0.046), "wood_dark", Vector3(-15, 0, 0))
	_box(body, Vector3(0.018, -0.062, 0.062), Vector3(0.006, 0.092, 0.046), "wood_dark", Vector3(-15, 0, 0))
	# Martillo.
	_box(body, Vector3(0, 0.045, 0.062), Vector3(0.012, 0.03, 0.016), "steel", Vector3(-24, 0, 0))
	# Cargador (pieza animable).
	var mag := Node3D.new()
	mag.name = "Cargador"
	mag.position = Vector3(0, -0.062, 0.062)
	body.add_child(mag)
	_box(mag, Vector3(0, 0.0, 0.0), Vector3(0.022, 0.108, 0.038), "steel", Vector3(-15, 0, 0))
	_box(mag, Vector3(0, -0.058, -0.015), Vector3(0.03, 0.012, 0.046), "steel_worn", Vector3(-15, 0, 0))
	mag.visible = false
	# Manos: derecha en la empuñadura, izquierda sujetando por debajo.
	var right := _hand(root, Vector3(0.004, -0.085, 0.085), 1.0, Vector3(0.12, -0.22, 0.34), "glove")
	var left := _hand(root, Vector3(-0.03, -0.075, 0.015), -1.0, Vector3(-0.16, -0.22, 0.16), "glove")
	var muzzle := Vector3(0, 0.035, -0.185)
	var fx := _muzzle_nodes(root, muzzle)
	return {
		"root": root, "body": body, "bolt": null, "mag": mag, "clip": null, "slide": slide,
		"left_hand": left, "right_hand": right,
		"left_rest": left.position, "right_rest": right.position,
		"muzzle": muzzle, "flash": fx.flash, "light": fx.light,
		"base_pos": Vector3(0.16, -0.17, -0.48), "ads_pos": Vector3(0.0, -0.049, -0.56),
		"eject": Vector3(0.03, 0.055, 0.02),
	}


# --- Granada de mango (Stielhandgranate): mango de madera y cabeza metálica ---
static func _build_grenade(with_hands: bool = true) -> Dictionary:
	var root := Node3D.new()
	root.name = "GranadaMango"
	var body := Node3D.new()
	body.name = "Cuerpo"
	root.add_child(body)
	_cyl(body, Vector3(0, -0.045, 0), 0.017, 0.27, "wood_light", Vector3.ZERO, -1.0, 8)
	_cyl(body, Vector3(0, 0.09, 0), 0.04, 0.115, "steel_worn", Vector3.ZERO, 0.036, 12)
	_cyl(body, Vector3(0, 0.152, 0), 0.028, 0.022, "steel", Vector3.ZERO, -1.0, 10)
	_box(body, Vector3(0, 0.0, 0), Vector3(0.036, 0.012, 0.036), "steel", Vector3.ZERO)
	_cyl(body, Vector3(0.025, 0.16, 0), 0.005, 0.08, "wood_light", Vector3(0, 0, -52), -1.0, 6)
	_cyl(body, Vector3(0.058, 0.168, 0), 0.014, 0.006, "steel", Vector3(90, 0, 0), -1.0, 8)
	var right: Node3D = null
	var left: Node3D = null
	if with_hands:
		right = _hand(root, Vector3(0.004, -0.14, 0.0), 1.0, Vector3(0.12, -0.24, 0.34), "glove")
		left = _hand(root, Vector3(-0.02, -0.10, 0.02), -1.0, Vector3(-0.18, -0.24, 0.14), "glove")
	var flash := MeshInstance3D.new()
	flash.visible = false
	root.add_child(flash)
	var light := OmniLight3D.new()
	light.light_energy = 0.0
	root.add_child(light)
	return {
		"root": root, "body": body, "bolt": null, "mag": null, "clip": null, "slide": null,
		"left_hand": left, "right_hand": right,
		"left_rest": left.position if left else Vector3.ZERO, "right_rest": right.position if right else Vector3.ZERO,
		"muzzle": Vector3.ZERO, "flash": flash, "light": light,
		"base_pos": Vector3(0.24, -0.25, -0.50), "ads_pos": Vector3(0.2, -0.25, -0.44),
		"eject": Vector3.ZERO,
	}


## Modelo suelto de granada para el proyectil lanzado (sin manos).
static func build_grenade_projectile() -> Node3D:
	var data := _build_grenade(false)
	var root: Node3D = data.root
	root.rotation_degrees = Vector3(0, 0, 90)
	return root
