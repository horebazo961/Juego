# Pipeline Blender → GLB → Godot (Etapa 07+)

## Reglas
1. Solo assets con licencia verificada (CC0, CC-BY, propios).
2. No extraer modelos de juegos comerciales.
3. Nombres de hueso canónicos: Hips, Spine, Chest, Neck, Head, Left/Right Shoulder/UpperArm/LowerArm/Hand, Left/Right UpperLeg/LowerLeg/Foot.

## Flujo
1. Blender 4.x, escala 1u=1m, Apply Transforms.
2. Export glTF Binary (.glb) con skinning, Y-up.
3. Colocar en assets/models/.
4. Godot Import Advanced — preservar nombres de hueso.

## Estado
Etapa 07: solo rig procedural. assets/models/ vacío hasta asset licenciado.
