# Pipeline Blender → GLB → Godot (Etapa 07 / 08+)

## Reglas
1. Solo assets con licencia verificada (CC0, CC-BY con permiso comercial, o propios).
2. No extraer modelos de juegos comerciales.
3. Nombres de hueso preferidos (compatibles con Mixamo / SkeletonProfileHumanoid):
   Hips, Spine, Chest, Neck, Head,
   LeftShoulder, LeftUpperArm, LeftLowerArm, LeftHand,
   RightShoulder, RightUpperArm, RightLowerArm, RightHand,
   LeftUpperLeg, LeftLowerLeg, LeftFoot,
   RightUpperLeg, RightLowerLeg, RightFoot.

## Flujo
1. Blender 4.x, escala 1u = 1 m, Apply All Transforms.
2. Export → glTF 2.0 Binary (.glb):
   - Include: Selected Objects + Animations + Skinning.
   - Transform: +Y Up.
   - Geometry: Apply Modifiers.
3. Colocar el .glb en `assets/models/`.
4. Godot 4.8 → Import Advanced:
   - Skeleton3D → Bone Map (opcional, SkeletonProfileHumanoid).
   - Animation → Compression si el hardware es limitado.
   - Preservar nombres de hueso.

## Estado
- Etapa 07: solo rig procedural.
- Etapa 08: CharacterAdapter listo para cargar cualquier PackedScene GLB; fallback automático a HumanoidRig.
- assets/models/ vacío hasta que se añada el primer asset licenciado y validado.
