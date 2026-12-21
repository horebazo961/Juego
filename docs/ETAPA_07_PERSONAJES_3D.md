# Etapa 07 — Sistema de Personajes 3D Articulados

## Estado
Implementado en rama `feature/etapa-07-personajes-3d`.

## Componentes

### HumanoidRig (`scripts/character/humanoid_rig.gd`)
- `class_name HumanoidRig`
- Construye en runtime un `Skeleton3D` con jerarquía humanoid.
- Adjunta mallas primitivas con `BoneAttachment3D`.
- Facción ALLIED / AXIS.
- API: update_locomotion, set_animation_state, play_aim_pose, get_skeleton.

### CharacterAdapter (`scripts/character/character_adapter.gd`)
- Desacopla CharacterBody3D del visual.
- setup / sync_locomotion / play_death.

### Enemy (modificado)
- CharacterAdapter + IA/LOS/daño de Etapa 6 conservados.

### Player
- Sin cambio de combate (FPS).

## Prueba
1. F5 main.tscn — enemigos articulados.
2. F6 scenes/tests/rig_preview.tscn — Axis walk vs Allied idle.

## Compatibilidad
Godot 4.3+ / 4.8, GL Compatibility. Sin addons.
