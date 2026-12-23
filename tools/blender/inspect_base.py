"""Inspección del GLB base dentro de Blender (Etapa 18).

Uso:
  blender.exe --background --factory-startup --python tools/blender/inspect_base.py

Imprime objetos, mallas, materiales, imágenes, huesos y acciones reales.
No modifica ni exporta nada.
"""
import bpy

GLB = r"C:\Users\DELL\Videos\Juego\assets\models\characters\Rifleman.glb"


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB)
    print("=== OBJETOS ===")
    for obj in bpy.data.objects:
        print(f"{obj.type:10s} {obj.name:24s} padre={obj.parent.name if obj.parent else '-'} escala={tuple(round(v, 4) for v in obj.scale)}")
        if obj.type == "MESH":
            me = obj.data
            print(f"           verts={len(me.vertices)} caras={len(me.polygons)} uv={len(me.uv_layers)} materiales={[m.name if m else None for m in me.materials]}")
            print(f"           dimensiones={tuple(round(v, 5) for v in obj.dimensions)}")
            for mod in obj.modifiers:
                print(f"           modificador: {mod.type} {mod.name}")
            if obj.vertex_groups:
                print(f"           grupos de vértices: {len(obj.vertex_groups)}")
    print("=== ARMATURAS ===")
    for arm in [o for o in bpy.data.objects if o.type == "ARMATURE"]:
        print(f"{arm.name}: {len(arm.data.bones)} huesos")
        for b in arm.data.bones:
            print(f"   {b.name:10s} padre={b.parent.name if b.parent else '-':10s} head={tuple(round(v, 5) for v in b.head_local)}")
    print("=== ACCIONES ===")
    for action in bpy.data.actions:
        print(f"{action.name}: {action.frame_range[0]:.0f}..{action.frame_range[1]:.0f} fcurves={len(action.fcurves)}")
    print("=== MATERIALES / IMÁGENES ===")
    for mat in bpy.data.materials:
        print("material:", mat.name, "nodos:", [n.type for n in mat.node_tree.nodes] if mat.use_nodes else "-")
    for img in bpy.data.images:
        print("imagen:", img.name, img.size[:], img.file_format)


main()
