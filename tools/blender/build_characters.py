"""Producción de personajes de la Etapa 18 con Blender 4.5 (headless).

Parte del único GLB humanoide verificado del proyecto (Gobkit Rifleman, CC0),
conserva su esqueleto de 13 huesos y sus 7 clips NLA, y produce variantes REALES:
proporciones corregidas, ropa/equipo como geometría añadida y mutantes deformados.

No usa Higgsfield (no está disponible). No descarga arte externo.

Uso:
  blender.exe --background --factory-startup --python tools/blender/build_characters.py

Salidas:
  assets/characters/{player,survivors,military,mutants}/*.glb
  assets/characters/source/*.blend   (fuente editable, con .gdignore)
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = r"C:\Users\DELL\Videos\Juego"
_PARENT = None
## Cajas de referencia guardadas antes de borrar geometría (mutantes).
_SAVED = {}
BASE = os.path.join(ROOT, "assets", "models", "characters", "Rifleman.glb")
OUT = os.path.join(ROOT, "assets", "characters")
SOURCE = os.path.join(OUT, "source")

HEAD = "tzrz4t"
NECK = "zpukqj"
CHEST = "ftrkpq"
SPINE = "c5525q"
HIPS = "zpbcev"
HAND_L = "bnnhc3"
HAND_R = "z3xpss"
FOREARM_L = "c6tqam"
FOREARM_R = "qgbu65"
UPPER_L = "s5wsn8"
UPPER_R = "jfznnn"

# ---------------------------------------------------------------------------
# Paleta de materiales (PBR básicos, sin texturas externas)
# ---------------------------------------------------------------------------
MATERIALS = {
    "tela_verde":   ((0.16, 0.20, 0.15, 1), 0.92, 0.0),
    "tela_marron":  ((0.22, 0.16, 0.11, 1), 0.94, 0.0),
    "tela_gris":    ((0.20, 0.20, 0.19, 1), 0.92, 0.0),
    "tela_azul":    ((0.12, 0.15, 0.20, 1), 0.92, 0.0),
    "tela_blanca":  ((0.72, 0.70, 0.64, 1), 0.90, 0.0),
    "cuero":        ((0.10, 0.075, 0.05, 1), 0.70, 0.0),
    "metal":        ((0.30, 0.31, 0.32, 1), 0.35, 0.9),
    "goma":         ((0.03, 0.03, 0.03, 1), 0.55, 0.0),
    "medico":       ((0.78, 0.76, 0.70, 1), 0.85, 0.0),
    "sangre":       ((0.32, 0.03, 0.02, 1), 0.75, 0.0),
    "hazard":       ((0.55, 0.48, 0.08, 1), 0.75, 0.0),
    "piel_mutante": ((0.24, 0.18, 0.14, 1), 0.85, 0.0),
    "hueso":        ((0.62, 0.58, 0.46, 1), 0.70, 0.0),
    "lente":        ((0.05, 0.08, 0.09, 1), 0.15, 0.7),
}


def material(key: str):
    name = "MAT_" + key
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    color, rough, metal = MATERIALS[key]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return mat


# ---------------------------------------------------------------------------
# Base
# ---------------------------------------------------------------------------
def load_base():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=BASE)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere")
    return arm, mesh


def deform_layers(bm):
    return bm.verts.layers.deform.active


def weights_of(vert, layer, group_index):
    dv = vert[layer]
    return dv[group_index] if group_index in dv else 0.0


def bone_bounds(mesh, bone, threshold=0.35):
    """Caja (min, max) de los vértices influidos por un hueso, en espacio de malla."""
    vg = mesh.vertex_groups[bone].index
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for v in mesh.data.vertices:
        for g in v.groups:
            if g.group == vg and g.weight > threshold:
                lo = Vector((min(lo.x, v.co.x), min(lo.y, v.co.y), min(lo.z, v.co.z)))
                hi = Vector((max(hi.x, v.co.x), max(hi.y, v.co.y), max(hi.z, v.co.z)))
                break
    if lo.x > hi.x:
        return Vector((0, 0, 0)), Vector((0, 0, 0))
    return lo, hi


def bounds_or_saved(mesh, bone, threshold=0.35):
    lo, hi = bone_bounds(mesh, bone, threshold)
    if (hi - lo).length < 1e-6 and bone in _SAVED:
        return _SAVED[bone]
    return lo, hi


def edit_mesh(mesh, fn):
    """Edita la malla con bmesh y la sustituye por un datablock NUEVO.

    El exportador glTF de Blender 4.5 ignora los cambios hechos in situ sobre un
    datablock ya evaluado; asignar una malla nueva fuerza la reevaluación.
    """
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    layer = deform_layers(bm)
    bm.verts.ensure_lookup_table()
    fn(bm, layer)
    names = [vg.name for vg in mesh.vertex_groups]
    new_mesh = bpy.data.meshes.new(mesh.data.name + "_v")
    for mat in mesh.data.materials:
        new_mesh.materials.append(mat)
    bm.to_mesh(new_mesh)
    bm.free()
    mesh.data = new_mesh
    # Al sustituir el datablock se pierden los NOMBRES de los grupos de vértices
    # (los pesos siguen en el deform layer): se recrean en el mismo orden.
    if len(mesh.vertex_groups) == 0:
        for name in names:
            mesh.vertex_groups.new(name=name)


def scale_head(mesh, arm, factor):
    origin = arm.data.bones[HEAD].head_local
    idx = mesh.vertex_groups[HEAD].index

    def fn(bm, layer):
        for v in bm.verts:
            if weights_of(v, layer, idx) > 0.5:
                v.co = origin + (v.co - origin) * factor

    edit_mesh(mesh, fn)


def remove_region(mesh, bones, threshold=0.5):
    """Elimina la geometría influida por esos huesos (cabeza/manos del base)."""
    idxs = [mesh.vertex_groups[b].index for b in bones if b in mesh.vertex_groups]

    def fn(bm, layer):
        doomed = [v for v in bm.verts if any(weights_of(v, layer, i) > threshold for i in idxs)]
        if doomed:
            bmesh.ops.delete(bm, geom=doomed, context="VERTS")

    edit_mesh(mesh, fn)


def mutate(mesh, arm, hunch=0.0, arms=1.0, torso=1.0, head=1.0, legs=1.0):
    """Deformaciones del mutante conservando pesos y huesos."""
    head_origin = arm.data.bones[HEAD].head_local
    hip_origin = arm.data.bones[HIPS].head_local
    chest_origin = arm.data.bones[CHEST].head_local
    w = {name: mesh.vertex_groups[name].index for name in
         [HEAD, CHEST, SPINE, HIPS, HAND_L, HAND_R, FOREARM_L, FOREARM_R, UPPER_L, UPPER_R]}

    def fn(bm, layer):
        for v in bm.verts:
            co = v.co.copy()
            if weights_of(v, layer, w[HEAD]) > 0.5:
                co = head_origin + (co - head_origin) * head
            arm_w = max(weights_of(v, layer, w[HAND_L]), weights_of(v, layer, w[HAND_R]),
                        weights_of(v, layer, w[FOREARM_L]), weights_of(v, layer, w[FOREARM_R]),
                        weights_of(v, layer, w[UPPER_L]), weights_of(v, layer, w[UPPER_R]))
            if arm_w > 0.3:
                shoulder = chest_origin
                co.y = shoulder.y + (co.y - shoulder.y) * arms
                co.x = shoulder.x + (co.x - shoulder.x) * (0.5 + arms * 0.5)
            torso_w = max(weights_of(v, layer, w[CHEST]), weights_of(v, layer, w[SPINE]))
            if torso_w > 0.3:
                co.x = chest_origin.x + (co.x - chest_origin.x) * torso
                co.z = chest_origin.z + (co.z - chest_origin.z) * torso
            leg_w = weights_of(v, layer, w[HIPS])
            if leg_w > 0.5:
                co.y = hip_origin.y + (co.y - hip_origin.y) * legs
            # Joroba: rotar el tren superior desde la cadera hacia delante (+Z).
            if co.y > hip_origin.y + 1.0 and hunch != 0.0:
                dy = co.y - hip_origin.y
                dz = co.z - hip_origin.z
                a = math.radians(hunch)
                co.y = hip_origin.y + dy * math.cos(a) - dz * math.sin(a)
                co.z = hip_origin.z + dy * math.sin(a) + dz * math.cos(a)
            v.co = co

    edit_mesh(mesh, fn)


# ---------------------------------------------------------------------------
# Accesorios
# ---------------------------------------------------------------------------
def add_prim(kind, name, loc, scale, mat_key, bone, rot=(0, 0, 0), bevel=0.0, subdiv=0, segments=10, parent=None):
    if kind == "box":
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    elif kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=max(6, segments // 2),
                                            radius=0.5, location=(0, 0, 0))
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=0.5, depth=1.0, location=(0, 0, 0))
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(vertices=segments, radius1=0.5, radius2=0.0, depth=1.0, location=(0, 0, 0))
    else:
        raise ValueError(kind)
    obj = bpy.context.object
    obj.name = name
    # El accesorio vive en el MISMO espacio local que el cuerpo (que cuelga de
    # una armadura con escala 0.01): se emparenta antes de colocar.
    if parent is None:
        parent = _PARENT
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.location = loc
    obj.rotation_euler = rot
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if subdiv:
        mod = obj.modifiers.new("sub", "SUBSURF")
        mod.levels = subdiv
        mod.render_levels = subdiv
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if bevel > 0.0:
        mod = obj.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(material(mat_key))
    vg = obj.vertex_groups.new(name=bone)
    vg.add([v.index for v in obj.data.vertices], 1.0, "REPLACE")
    return obj


def gear(name, mesh, arm):
    """Devuelve la lista de objetos del accesorio `name` para esta malla."""
    global _PARENT
    _PARENT = mesh
    objs = []
    head_lo, head_hi = bounds_or_saved(mesh, HEAD)
    head_c = (head_lo + head_hi) * 0.5
    head_s = head_hi - head_lo
    chest_lo, chest_hi = bounds_or_saved(mesh, CHEST)
    chest_c = (chest_lo + chest_hi) * 0.5
    chest_s = chest_hi - chest_lo
    hip_lo, hip_hi = bounds_or_saved(mesh, HIPS)
    hip_c = (hip_lo + hip_hi) * 0.5

    if name == "backpack":
        z = chest_lo.z - 0.55
        objs.append(add_prim("box", "Mochila", Vector((0, chest_c.y, z)), Vector((2.4, 3.0, 1.1)), "tela_marron", SPINE, bevel=0.18))
        objs.append(add_prim("box", "MochilaBolsa", Vector((0, chest_c.y - 1.2, z - 0.15)), Vector((1.6, 1.0, 0.7)), "tela_verde", SPINE, bevel=0.12))
        objs.append(add_prim("cyl", "MochilaRollo", Vector((0, chest_hi.y + 0.1, z)), Vector((0.45, 0.45, 2.0)), "tela_gris", SPINE, rot=(0, math.pi / 2, 0)))
    elif name == "backpack_big":
        z = chest_lo.z - 0.8
        objs.append(add_prim("box", "MochilaGrande", Vector((0, chest_c.y, z)), Vector((2.8, 3.8, 1.5)), "tela_verde", SPINE, bevel=0.2))
        objs.append(add_prim("box", "MochilaBolsillo", Vector((0, chest_c.y - 1.0, z - 0.4)), Vector((2.0, 1.6, 0.6)), "tela_marron", SPINE, bevel=0.12))
        objs.append(add_prim("cyl", "SacoDormir", Vector((0, chest_hi.y + 0.2, z + 0.1)), Vector((0.5, 0.5, 2.2)), "tela_gris", SPINE, rot=(0, math.pi / 2, 0)))
    elif name == "vest":
        objs.append(add_prim("box", "Chaleco", Vector((0, chest_c.y, chest_c.z)), Vector((2.2, 2.6, 1.5)), "tela_verde", CHEST, bevel=0.15))
        for i in range(3):
            objs.append(add_prim("box", "ChalecoBolsillo%d" % i, Vector((-0.7 + i * 0.7, chest_c.y - 0.6, chest_c.z + 0.8)), Vector((0.65, 0.8, 0.3)), "tela_marron", CHEST, bevel=0.06))
    elif name == "helmet":
        objs.append(add_prim("sphere", "Casco", Vector((0, head_hi.y - head_s.y * 0.22, head_c.z)), Vector((head_s.x * 1.15, head_s.y * 0.55, head_s.z * 1.15)), "tela_verde", HEAD, segments=14))
        objs.append(add_prim("box", "CascoBorde", Vector((0, head_hi.y - head_s.y * 0.40, head_c.z + head_s.z * 0.1)), Vector((head_s.x * 1.12, 0.12, head_s.z * 0.8)), "tela_gris", HEAD, bevel=0.04))
    elif name == "cap":
        objs.append(add_prim("sphere", "Gorra", Vector((0, head_hi.y - head_s.y * 0.14, head_c.z)), Vector((head_s.x * 1.1, head_s.y * 0.5, head_s.z * 1.1)), "tela_azul", HEAD, segments=12))
        objs.append(add_prim("box", "Visera", Vector((0, head_hi.y - head_s.y * 0.28, head_c.z + head_s.z * 0.62)), Vector((head_s.x * 1.0, 0.09, head_s.z * 0.55)), "tela_azul", HEAD, bevel=0.03))
    elif name == "hood":
        objs.append(add_prim("sphere", "Capucha", Vector((0, head_c.y + 0.1, head_c.z - head_s.z * 0.6)), Vector((head_s.x * 1.3, head_s.y * 1.15, head_s.z * 1.25)), "tela_gris", HEAD, segments=12))
        objs.append(add_prim("cyl", "CuelloCapucha", Vector((0, chest_hi.y + 0.2, chest_c.z - 0.1)), Vector((1.8, 1.8, 0.6)), "tela_gris", CHEST, segments=12))
    elif name == "gas_mask":
        objs.append(add_prim("sphere", "Mascara", Vector((0, head_c.y - 0.15, head_c.z + head_s.z * 0.45)), Vector((head_s.x * 0.7, head_s.y * 0.45, head_s.z * 0.55)), "goma", HEAD, segments=12))
        for side in (-1, 1):
            objs.append(add_prim("cyl", "Filtro%d" % side, Vector((side * head_s.x * 0.42, head_c.y - 0.25, head_c.z + head_s.z * 0.55)), Vector((0.35, 0.35, 0.35)), "metal", HEAD, rot=(0, math.pi / 2, 0)))
        objs.append(add_prim("box", "Visor", Vector((0, head_c.y + 0.2, head_c.z + head_s.z * 0.72)), Vector((head_s.x * 0.55, 0.18, 0.08)), "lente", HEAD))
    elif name == "medical_bag":
        objs.append(add_prim("box", "BolsaMedica", Vector((hip_c.x + 1.2, hip_c.y + 0.3, hip_hi.z + 0.35)), Vector((1.3, 1.5, 0.8)), "medico", HIPS, bevel=0.1))
        objs.append(add_prim("box", "Cruz1", Vector((hip_c.x + 1.2, hip_c.y + 0.3, hip_hi.z + 0.78)), Vector((0.45, 0.12, 0.06)), "sangre", HIPS))
        objs.append(add_prim("box", "Cruz2", Vector((hip_c.x + 1.2, hip_c.y + 0.3, hip_hi.z + 0.78)), Vector((0.12, 0.45, 0.06)), "sangre", HIPS))
        objs.append(add_prim("box", "BrazaMedica", Vector((-1.0, chest_c.y + 0.2, chest_c.z + chest_s.z * 0.5)), Vector((0.9, 0.5, 0.15)), "medico", CHEST, bevel=0.03))
    elif name == "tool_belt":
        objs.append(add_prim("cyl", "Cinturon", Vector((0, hip_c.y + 0.5, hip_c.z)), Vector((2.6, 2.6, 0.35)), "cuero", HIPS, segments=16))
        for i, x in enumerate((-1.1, 0.0, 1.1)):
            objs.append(add_prim("box", "Herramienta%d" % i, Vector((x, hip_c.y + 0.35, hip_hi.z + 0.3)), Vector((0.45, 0.7, 0.3)), "metal", HIPS, bevel=0.04))
    elif name == "satchel":
        objs.append(add_prim("box", "Cartera", Vector((-1.1, hip_c.y + 0.3, hip_hi.z + 0.35)), Vector((1.4, 1.6, 0.7)), "cuero", HIPS, bevel=0.1))
        objs.append(add_prim("box", "CorreaCartera", Vector((-0.55, chest_c.y, chest_c.z + chest_s.z * 0.55)), Vector((0.18, 2.6, 0.12)), "cuero", CHEST))
    elif name == "scarf":
        objs.append(add_prim("cyl", "Bufanda", Vector((0, chest_hi.y + 0.1, chest_c.z)), Vector((1.5, 1.5, 0.5)), "tela_marron", CHEST, segments=14))
    elif name == "goggles":
        for side in (-1, 1):
            objs.append(add_prim("cyl", "Gafa%d" % side, Vector((side * head_s.x * 0.28, head_c.y + 0.25, head_c.z + head_s.z * 0.66)), Vector((0.4, 0.4, 0.14)), "lente", HEAD, rot=(math.pi / 2, 0, 0)))
    elif name == "flashlight":
        objs.append(add_prim("cyl", "Linterna", Vector((0.9, chest_c.y, chest_c.z + chest_s.z * 0.6)), Vector((0.22, 0.22, 0.8)), "metal", CHEST, rot=(math.pi / 2, 0, 0)))
    elif name == "straw_hat":
        objs.append(add_prim("cyl", "SombreroAla", Vector((0, head_hi.y - 0.2, head_c.z)), Vector((head_s.x * 1.0, head_s.x * 1.0, 0.07)), "hueso", HEAD, segments=16))
        objs.append(add_prim("cone", "SombreroCopa", Vector((0, head_hi.y + 0.15, head_c.z)), Vector((head_s.x * 0.5, head_s.x * 0.5, 0.35)), "hueso", HEAD, segments=16))
    elif name == "mutant_head":
        objs.append(add_prim("cyl", "CuelloMutante", Vector((0, head_c.y - head_s.y * 0.45, head_c.z)), Vector((1.1, 1.1, 1.4)), "piel_mutante", HEAD, segments=10))
        objs.append(add_prim("sphere", "CabezaMutante", Vector((0, head_c.y + head_s.y * 0.05, head_c.z + head_s.z * 0.08)), Vector((head_s.x * 1.1, head_s.y * 1.0, head_s.z * 1.15)), "piel_mutante", HEAD, segments=12))
        objs.append(add_prim("sphere", "Mandibula", Vector((0, head_c.y - head_s.y * 0.28, head_c.z + head_s.z * 0.45)), Vector((head_s.x * 0.6, head_s.y * 0.3, head_s.z * 0.5)), "piel_mutante", HEAD, segments=10))
        for side in (-1, 1):
            objs.append(add_prim("sphere", "Ojo%d" % side, Vector((side * head_s.x * 0.27, head_c.y + head_s.y * 0.12, head_c.z + head_s.z * 0.55)), Vector((0.22, 0.22, 0.14)), "lente", HEAD, segments=8))
            objs.append(add_prim("cone", "Cuerno%d" % side, Vector((side * head_s.x * 0.4, head_c.y + head_s.y * 0.45, head_c.z - head_s.z * 0.1)), Vector((0.22, 0.22, 0.8)), "hueso", HEAD, rot=(0, side * 0.5, 0), segments=6))
        for i in range(4):
            objs.append(add_prim("cone", "Diente%d" % i, Vector(((i - 1.5) * head_s.x * 0.13, head_c.y - head_s.y * 0.3, head_c.z + head_s.z * 0.55)), Vector((0.07, 0.07, 0.18)), "hueso", HEAD, segments=5))
    elif name == "spikes_back":
        for i in range(5):
            y = chest_lo.y + 0.8 + i * 0.9
            x = -0.8 if i % 2 == 0 else 0.8
            objs.append(add_prim("cone", "Espina%d" % i, Vector((x, y, chest_lo.z - 0.2)), Vector((0.35, 0.35, 1.1)), "hueso", CHEST, rot=(-math.pi / 2.4, 0, 0), segments=7))
        objs.append(add_prim("cone", "EspinaCabeza", Vector((0, head_hi.y - 0.3, head_c.z - 0.35)), Vector((0.3, 0.3, 0.9)), "hueso", HEAD, rot=(-math.pi / 2, 0, 0), segments=7))
    elif name == "claws":
        for hand, sign in ((HAND_L, -1), (HAND_R, 1)):
            lo, hi = bounds_or_saved(mesh, hand)
            c = (lo + hi) * 0.5
            objs.append(add_prim("cyl", "Muneca%s" % hand, Vector((c.x, c.y, c.z)), Vector((0.55, 0.55, 0.6)), "piel_mutante", hand, segments=8))
            for i in range(3):
                objs.append(add_prim("cone", "Garra%s%d" % (hand, i), Vector((c.x + sign * 0.15, c.y - 0.25, c.z + (i - 1) * 0.22)),
                                     Vector((0.16, 0.16, 0.85)), "hueso", hand, rot=(math.pi / 2, 0, 0), segments=6))
    elif name == "armor_plates":
        objs.append(add_prim("box", "PlacaHombroIzq", Vector((chest_s.x * 0.62, chest_hi.y - 0.3, chest_c.z)), Vector((1.2, 1.0, 1.6)), "metal", CHEST, bevel=0.08))
        objs.append(add_prim("box", "PlacaHombroDer", Vector((-chest_s.x * 0.62, chest_hi.y - 0.3, chest_c.z)), Vector((1.2, 1.0, 1.6)), "metal", CHEST, bevel=0.08))
        objs.append(add_prim("box", "PlacaPecho", Vector((0, chest_c.y, chest_c.z + chest_s.z * 0.52)), Vector((1.6, 1.4, 0.25)), "metal", CHEST, bevel=0.06))
    elif name == "lesions":
        for i in range(4):
            y = chest_lo.y + 1.0 + i * 0.7
            x = 0.5 if i % 2 == 0 else -0.5
            objs.append(add_prim("sphere", "Lesion%d" % i, Vector((x, y, chest_c.z + chest_s.z * 0.5)), Vector((0.5, 0.4, 0.2)), "sangre", CHEST, segments=8))
    return objs


# ---------------------------------------------------------------------------
# Variantes
# ---------------------------------------------------------------------------
# head: corrección de proporción de cabeza; gear: accesorios;
# tint: (hue, saturación, valor) aplicado al atlas del cuerpo; bulk: ensanche.
VARIANTS = {
    "player":   {"dir": "player", "head": 0.45, "tint": (0.06, 1.0, 0.95), "gear": ["backpack", "vest", "cap"], "bulk": 1.02},
    "urban":    {"dir": "survivors", "head": 0.45, "tint": (0.0, 0.85, 0.9), "gear": ["backpack", "hood"], "bulk": 1.0},
    "explorer": {"dir": "survivors", "head": 0.44, "tint": (0.12, 0.9, 0.95), "gear": ["backpack_big", "cap", "goggles"], "bulk": 0.98},
    "medic":    {"dir": "survivors", "head": 0.46, "tint": (0.55, 0.55, 1.05), "gear": ["medical_bag", "vest"], "bulk": 1.0},
    "mechanic": {"dir": "survivors", "head": 0.45, "tint": (0.02, 0.7, 0.8), "gear": ["tool_belt", "cap"], "bulk": 1.06},
    "hunter":   {"dir": "survivors", "head": 0.45, "tint": (0.22, 0.9, 0.85), "gear": ["hood", "satchel", "scarf"], "bulk": 1.0},
    "trader":   {"dir": "survivors", "head": 0.46, "tint": (0.75, 1.1, 1.0), "gear": ["satchel", "scarf", "cap"], "bulk": 1.0},
    "rural":    {"dir": "survivors", "head": 0.45, "tint": (0.18, 0.75, 0.9), "gear": ["straw_hat", "backpack"], "bulk": 1.0},
    "soldier":  {"dir": "military", "head": 0.46, "tint": (0.25, 0.8, 0.85), "gear": ["helmet", "vest", "backpack"], "bulk": 1.08},
    "scout":    {"dir": "military", "head": 0.45, "tint": (0.2, 0.7, 0.9), "gear": ["helmet", "goggles", "backpack_big"], "bulk": 1.0},
    "security": {"dir": "military", "head": 0.45, "tint": (0.6, 0.6, 0.9), "gear": ["cap", "vest", "flashlight"], "bulk": 1.05},
    "facility": {"dir": "military", "head": 0.47, "tint": (0.14, 0.5, 1.1), "gear": ["gas_mask", "vest", "backpack"], "bulk": 1.0},
}

MUTANTS = {
    "deteriorated": {"hunch": 22.0, "arms": 1.22, "torso": 1.05, "head": 0.72, "legs": 0.95,
                     "tint": (0.2, 0.35, 0.5), "gear": ["lesions", "spikes_back"], "scale": 1.0},
    "agile":        {"hunch": 16.0, "arms": 1.38, "torso": 0.88, "head": 0.78, "legs": 1.12,
                     "tint": (0.95, 0.55, 0.55), "gear": ["claws", "spikes_back"], "scale": 0.92},
    "heavy":        {"hunch": 8.0, "arms": 1.18, "torso": 1.42, "head": 0.88, "legs": 1.0,
                     "tint": (0.1, 0.25, 0.55), "gear": ["armor_plates", "lesions"], "scale": 1.18},
}


## Rugosidad y metalicidad por variante: da variedad PBR real (tela mate, cuero
## gastado, metal del equipo) en lugar de un único material para todos.
PBR_BY_VARIANT = {
    "player": (0.88, 0.05), "urban": (0.85, 0.08), "explorer": (0.82, 0.10),
    "medic": (0.80, 0.05), "mechanic": (0.78, 0.12), "hunter": (0.85, 0.05),
    "trader": (0.83, 0.06), "rural": (0.90, 0.03), "soldier": (0.75, 0.15),
    "security": (0.80, 0.08), "scout": (0.82, 0.07), "facility": (0.70, 0.20),
    "deteriorated": (0.80, 0.10), "agile": (0.70, 0.25), "heavy": (0.65, 0.35),
}
## Modulación de color por desgaste: (factor de valor, tinte de suciedad).
WEAR_BY_VARIANT = {
    "player": (0.96, (1.00, 0.98, 0.95)), "urban": (0.92, (0.95, 0.94, 0.90)),
    "explorer": (0.90, (0.94, 0.92, 0.86)), "medic": (0.97, (1.00, 0.99, 0.97)),
    "mechanic": (0.84, (0.88, 0.84, 0.74)), "hunter": (0.90, (0.92, 0.90, 0.84)),
    "trader": (0.93, (0.97, 0.95, 0.90)), "rural": (0.95, (0.99, 0.97, 0.92)),
    "soldier": (0.86, (0.90, 0.88, 0.82)), "security": (0.90, (0.95, 0.94, 0.90)),
    "scout": (0.88, (0.92, 0.90, 0.84)), "facility": (0.82, (0.86, 0.84, 0.80)),
    "deteriorated": (0.72, (0.78, 0.66, 0.58)), "agile": (0.68, (0.72, 0.58, 0.52)),
    "heavy": (0.62, (0.64, 0.50, 0.44)),
}


def tint_body(mesh, hue, sat, val, variant_id=""):
    mat = mesh.data.materials[0]
    new_mat = mat.copy()
    new_mat.name = "MAT_cuerpo_%d" % int(abs(hue * 1000 + sat * 100 + val * 10))
    nodes = new_mat.node_tree.nodes
    links = new_mat.node_tree.links
    tex = next(n for n in nodes if n.type == "TEX_IMAGE")
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    hsv = nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Hue"].default_value = hue
    hsv.inputs["Saturation"].default_value = sat
    hsv.inputs["Value"].default_value = val
    links.new(tex.outputs["Color"], hsv.inputs["Color"])
    links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
    # Variedad PBR y desgaste por personaje (verificado: no altera huesos ni clips).
    var_r, var_m = PBR_BY_VARIANT.get(variant_id, (0.85, 0.0))
    bsdf.inputs["Roughness"].default_value = var_r
    bsdf.inputs["Metallic"].default_value = var_m
    wear_val, wear_tint = WEAR_BY_VARIANT.get(variant_id, (1.0, (1.0, 1.0, 1.0)))
    if variant_id != "":
        worn = nodes.new("ShaderNodeMixRGB")
        worn.blend_type = "MULTIPLY"
        worn.inputs["Fac"].default_value = 1.0 - wear_val
        worn.inputs["Color2"].default_value = (wear_tint[0], wear_tint[1], wear_tint[2], 1.0)
        links.new(hsv.outputs["Color"], worn.inputs["Color1"])
        links.new(worn.outputs["Color"], bsdf.inputs["Base Color"])
    mesh.data.materials[0] = new_mat


def finalize(mesh, arm, accessories, out_path):
    if accessories:
        bpy.ops.object.select_all(action="DESELECT")
        for o in accessories:
            o.select_set(True)
        mesh.select_set(True)
        bpy.context.view_layer.objects.active = mesh
        bpy.ops.object.join()
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_yup=True,
    )


def save_source(name, out_dir):
    os.makedirs(SOURCE, exist_ok=True)
    try:
        bpy.ops.file.pack_all()
    except Exception as exc:  # noqa: BLE001 - la fuente se guarda igual
        print("AVISO pack_all:", exc)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCE, name + ".blend"), check_existing=False)


def build_human(key, cfg):
    arm, mesh = load_base()
    scale_head(mesh, arm, float(cfg["head"]))
    if float(cfg.get("bulk", 1.0)) != 1.0:
        factor = float(cfg["bulk"])
        pivot = arm.data.bones[HIPS].head_local

        def fn(bm, layer):
            for v in bm.verts:
                v.co.x = pivot.x + (v.co.x - pivot.x) * factor
                v.co.z = pivot.z + (v.co.z - pivot.z) * factor
        edit_mesh(mesh, fn)
    hue, sat, val = cfg["tint"]
    tint_body(mesh, hue, sat, val, variant_id=key)
    accessories = []
    for g in cfg["gear"]:
        accessories += gear(g, mesh, arm)
    out_path = os.path.join(OUT, cfg["dir"], key + ".glb")
    save_source(key, cfg["dir"])
    finalize(mesh, arm, accessories, out_path)
    print("VARIANTE", key, "->", out_path, os.path.getsize(out_path), "bytes")


def build_mutant(key, cfg):
    arm, mesh = load_base()
    # Referencias ANTES de borrar: las manos (y el arma sujeta) se sustituyen por garras.
    _SAVED.clear()
    _SAVED[HAND_L] = bone_bounds(mesh, HAND_L)
    _SAVED[HAND_R] = bone_bounds(mesh, HAND_R)
    remove_region(mesh, [HAND_L, HAND_R], 0.3)
    mutate(mesh, arm, hunch=cfg["hunch"], arms=cfg["arms"], torso=cfg["torso"],
           head=cfg["head"], legs=cfg["legs"])
    hue, sat, val = cfg["tint"]
    tint_body(mesh, hue, sat, val, variant_id=key)
    accessories = []
    for g in cfg["gear"]:
        accessories += gear(g, mesh, arm)
    out_path = os.path.join(OUT, "mutants", key + ".glb")
    save_source("mutant_" + key, "mutants")
    finalize(mesh, arm, accessories, out_path)
    print("MUTANTE", key, "->", out_path, os.path.getsize(out_path), "bytes")


def main() -> None:
    import sys
    only = None
    if "--" in sys.argv:
        only = set(sys.argv[sys.argv.index("--") + 1:])
    for key, cfg in VARIANTS.items():
        if only is None or key in only:
            build_human(key, cfg)
    for key, cfg in MUTANTS.items():
        if only is None or key in only:
            build_mutant(key, cfg)
    print("PRODUCCION COMPLETA")


main()
