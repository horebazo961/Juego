"""Primera arma completa de validación (Etapa 19) con Blender 4.5 headless.

Construye un rifle de superviviente con piezas reales (cañón, cuerpo, culata,
cargador, mira, empuñadura) y materiales PBR, y lo exporta en GLB para Godot.

Uso:
  blender.exe --background --factory-startup --python tools/blender/build_weapons.py
"""
import math
import os

import bpy
from mathutils import Vector

ROOT = r"C:\Users\DELL\Videos\Juego"
OUT_DIR = os.path.join(ROOT, "assets", "weapons")
## Las fuentes .blend viven en una carpeta con .gdignore: Godot no debe
## intentar importarlas (necesitaría Blender configurado y puede borrarlas).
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


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(SOURCE, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    metal = material("MAT_arma_metal", (0.13, 0.13, 0.14, 1), 0.38, 0.9)
    wood = material("MAT_arma_madera", (0.19, 0.11, 0.06, 1), 0.75, 0.0)
    polymer = material("MAT_arma_polimero", (0.05, 0.05, 0.05, 1), 0.85, 0.0)
    glass = material("MAT_arma_optica", (0.02, 0.06, 0.07, 1), 0.12, 0.7)

    parts = []
    # Cañón (a lo largo de -Z, que es el frente del juego).
    parts.append(cyl("Canon", Vector((0, 0.06, -1.05)), 0.022, 1.15, metal, rot=(math.pi / 2, 0, 0)))
    parts.append(cyl("Bocacha", Vector((0, 0.06, -1.65)), 0.032, 0.12, metal, rot=(math.pi / 2, 0, 0)))
    # Cuerpo / receptor.
    parts.append(box("Receptor", Vector((0, 0.05, -0.25)), Vector((0.11, 0.16, 0.62)), metal, bevel=0.012))
    # Guardamanos.
    parts.append(box("Guardamanos", Vector((0, 0.02, -0.86)), Vector((0.09, 0.11, 0.5)), polymer, bevel=0.01))
    # Culata.
    parts.append(box("Culata", Vector((0, 0.0, 0.35)), Vector((0.09, 0.13, 0.55)), wood, bevel=0.02))
    parts.append(box("Cantonera", Vector((0, -0.01, 0.63)), Vector((0.1, 0.17, 0.06)), polymer, bevel=0.01))
    # Pistolete.
    parts.append(box("Pistolete", Vector((0, -0.04, 0.04)), Vector((0.07, 0.1, 0.22)), polymer, bevel=0.012))
    # Cargador curvo aproximado con dos cajas.
    parts.append(box("Cargador1", Vector((0, -0.02, -0.28)), Vector((0.07, 0.09, 0.2)), metal, bevel=0.008))
    parts.append(box("Cargador2", Vector((0, -0.05, -0.4)), Vector((0.07, 0.08, 0.12)), metal, bevel=0.008))
    # Mira de punto.
    parts.append(box("MiraBase", Vector((0, 0.14, -0.3)), Vector((0.05, 0.04, 0.2)), metal, bevel=0.006))
    parts.append(cyl("MiraTubo", Vector((0, 0.18, -0.3)), 0.035, 0.18, metal, rot=(math.pi / 2, 0, 0), segments=14))
    parts.append(cyl("MiraLente", Vector((0, 0.18, -0.4)), 0.03, 0.02, glass, rot=(math.pi / 2, 0, 0), segments=14))
    # Correa.
    parts.append(box("Correa", Vector((0.01, -0.02, -0.55)), Vector((0.02, 0.14, 0.3)), polymer))

    # Unir todo en una sola malla (menos draw calls).
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    rifle = bpy.context.object
    rifle.name = "RifleSuperviviente"

    # Origen en la empuñadura (punto de agarre de la mano).
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = Vector((0, -0.04, 0.04))

    out = os.path.join(OUT_DIR, "survivor_rifle.glb")
    bpy.ops.object.select_all(action="DESELECT")
    rifle.select_set(True)
    bpy.context.view_layer.objects.active = rifle
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                             export_animations=False, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCE, "survivor_rifle.blend"), check_existing=False)
    print("ARMA EXPORTADA:", out, os.path.getsize(out), "bytes",
          "verts:", len(rifle.data.vertices), "caras:", len(rifle.data.polygons),
          "materiales:", len(rifle.data.materials))


main()
