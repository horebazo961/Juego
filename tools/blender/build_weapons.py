"""Arma completa de referencia (Etapa 20) con Blender 4.5 headless.

Construye un rifle de superviviente con piezas diferenciadas, UV reales,
materiales PBR y tres animaciones de manipulación exportadas en GLB:
  - Recarga   (el cargador sale, baja y vuelve)
  - Disparo   (retroceso del conjunto)
  - Inspeccion (giro del arma para revisarla)

Uso:
  blender.exe --background --factory-startup --python tools/blender/build_weapons.py
"""
import math
import os

import bpy
from mathutils import Vector

ROOT = r"C:\Users\DELL\Videos\Juego"
OUT_DIR = os.path.join(ROOT, "assets", "weapons")
SOURCE = os.path.join(OUT_DIR, "source")


def material(name, color, rough, metal):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return mat


def box(name, loc, size, mat, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    return obj


def cyl(name, loc, radius, depth, mat, rot=(0, 0, 0), segments=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=radius, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.data.materials.append(mat)
    return obj


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    return obj


def uv_unwrap(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def keyframe(obj, frame, loc=None, rot=None):
    if loc is not None:
        obj.location = loc
        obj.keyframe_insert("location", frame=frame)
    if rot is not None:
        obj.rotation_euler = rot
        obj.keyframe_insert("rotation_euler", frame=frame)


def make_action(obj, name, frames):
    """frames: [(frame, loc, rot)] → acción + pista NLA con el mismo nombre."""
    if obj.animation_data is None:
        obj.animation_data_create()
    action = bpy.data.actions.new(name)
    obj.animation_data.action = action
    for frame, loc, rot in frames:
        keyframe(obj, frame, loc, rot)
    track = obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(action.frame_range[0]), action)
    strip.name = name
    obj.animation_data.action = None
    return action


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(SOURCE, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    metal = material("MAT_arma_metal", (0.13, 0.13, 0.14, 1), 0.38, 0.9)
    wood = material("MAT_arma_madera", (0.19, 0.11, 0.06, 1), 0.75, 0.0)
    polymer = material("MAT_arma_polimero", (0.05, 0.05, 0.05, 1), 0.85, 0.0)
    glass = material("MAT_arma_optica", (0.02, 0.06, 0.07, 1), 0.12, 0.7)

    body_parts = []
    # Cañón (a lo largo de -Z, que es el frente del juego).
    body_parts.append(cyl("Canon", Vector((0, 0.06, -1.05)), 0.022, 1.15, metal, rot=(math.pi / 2, 0, 0)))
    body_parts.append(cyl("Bocacha", Vector((0, 0.06, -1.65)), 0.032, 0.12, metal, rot=(math.pi / 2, 0, 0)))
    body_parts.append(box("Receptor", Vector((0, 0.05, -0.25)), Vector((0.11, 0.16, 0.62)), metal, bevel=0.012))
    body_parts.append(box("Guardamanos", Vector((0, 0.02, -0.86)), Vector((0.09, 0.11, 0.5)), polymer, bevel=0.01))
    body_parts.append(box("Culata", Vector((0, 0.0, 0.35)), Vector((0.09, 0.13, 0.55)), wood, bevel=0.02))
    body_parts.append(box("Cantonera", Vector((0, -0.01, 0.63)), Vector((0.1, 0.17, 0.06)), polymer, bevel=0.01))
    body_parts.append(box("Pistolete", Vector((0, -0.04, 0.04)), Vector((0.07, 0.1, 0.22)), polymer, bevel=0.012))
    body_parts.append(box("MiraBase", Vector((0, 0.14, -0.3)), Vector((0.05, 0.04, 0.2)), metal, bevel=0.006))
    body_parts.append(cyl("MiraTubo", Vector((0, 0.18, -0.3)), 0.035, 0.18, metal, rot=(math.pi / 2, 0, 0), segments=14))
    body_parts.append(cyl("MiraLente", Vector((0, 0.18, -0.4)), 0.03, 0.02, glass, rot=(math.pi / 2, 0, 0), segments=14))
    body_parts.append(box("Correa", Vector((0.01, -0.02, -0.55)), Vector((0.02, 0.14, 0.3)), polymer))
    rifle = join(body_parts, "RifleSuperviviente")

    # Cargador como pieza SEPARADA (se anima al recargar).
    mag = join([
        box("CargadorA", Vector((0, -0.02, -0.28)), Vector((0.07, 0.09, 0.2)), metal, bevel=0.008),
        box("CargadorB", Vector((0, -0.05, -0.4)), Vector((0.07, 0.08, 0.12)), metal, bevel=0.008),
    ], "Cargador")
    mag.parent = rifle
    mag.matrix_parent_inverse = rifle.matrix_world.inverted()

    uv_unwrap(rifle)
    uv_unwrap(mag)

    # Origen en la empuñadura (punto de agarre de la mano).
    bpy.context.scene.cursor.location = Vector((0, -0.04, 0.04))
    for obj in (rifle, mag):
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

    rest_mag = Vector((0, -0.03, -0.34))
    make_action(mag, "Recarga", [
        (1, rest_mag, None),
        (10, rest_mag + Vector((0, -0.12, 0.22)), None),
        (20, rest_mag + Vector((0, -0.20, 0.10)), None),
        (30, rest_mag + Vector((0, 0.03, 0.05)), None),
        (40, rest_mag, None),
    ])
    make_action(rifle, "Disparo", [
        (1, Vector((0, 0, 0)), Vector((0, 0, 0))),
        (3, Vector((0, 0.01, 0.05)), Vector((-0.06, 0, 0))),
        (7, Vector((0, 0.004, 0.02)), Vector((-0.02, 0, 0))),
        (12, Vector((0, 0, 0)), Vector((0, 0, 0))),
    ])
    make_action(rifle, "Inspeccion", [
        (1, Vector((0, 0, 0)), Vector((0, 0, 0))),
        (20, Vector((0, 0.02, 0.04)), Vector((0, 0.9, 0.35))),
        (45, Vector((0, 0, 0)), Vector((0, 0, 0))),
    ])

    out = os.path.join(OUT_DIR, "survivor_rifle.glb")
    bpy.ops.object.select_all(action="DESELECT")
    rifle.select_set(True)
    mag.select_set(True)
    bpy.context.view_layer.objects.active = rifle
    bpy.ops.export_scene.gltf(
        filepath=out, export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="NLA_TRACKS", export_yup=True,
        export_skins=True,
    )
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCE, "survivor_rifle.blend"), check_existing=False)
    print("ARMA EXPORTADA:", out, os.path.getsize(out), "bytes",
          "verts:", sum(len(o.data.vertices) for o in (rifle, mag)),
          "materiales:", len(rifle.data.materials) + len(mag.data.materials),
          "uv:", len(rifle.data.uv_layers),
          "acciones:", [a.name for a in bpy.data.actions])


main()
