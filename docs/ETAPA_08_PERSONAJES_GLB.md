# Etapa 08 — Personajes 3D GLB (Low-Spec)

## Estado
Infraestructura implementada en rama `feature/etapa-08-personajes-glb-low-spec`.
Fallback 100 % funcional a HumanoidRig (Etapa 07).

## Objetivo
Preparar el sistema para recibir modelos humanoides GLB con Skeleton3D + AnimationPlayer
manteniendo el hardware de 4 GB / Intel HD 620 + Radeon R7 M440 y GL Compatibility.

## Cambios clave

### CharacterAdapter (scripts/character/character_adapter.gd)
- Nuevo parámetro opcional `glb_scene_path` / `preferred_glb_path`.
- Si el recurso existe → instancia PackedScene y busca AnimationPlayer.
- Si no existe o falla → HumanoidRig procedural (comportamiento idéntico a Etapa 07).
- Métodos públicos conservados: `setup`, `sync_locomotion`, `play_aim`, `play_death`, `get_rig`.
- Nueva consulta: `is_using_glb()`.
- Animaciones mínimas mapeadas: idle / walk / death (nombres flexibles).

### Enemy / Player
- Sin cambios obligatorios. Enemy sigue llamando `adapter.setup(self, HumanoidRig.Faction.AXIS)`.
- Para probar un GLB concreto: pasar el path como 4º argumento o asignar `adapter.glb_scene_path`.

### Colisiones e IA
- Intactas. Los colliders siguen siendo CapsuleShape3D independientes de la malla visual.

## Uso de un modelo GLB

1. Colocar el archivo en `assets/models/` (ver README de esa carpeta).
2. En el código del enemy (o de un test):
   ```gdscript
   adapter.setup(self, HumanoidRig.Faction.AXIS, 1.0, "res://assets/models/mi_soldado.glb")
   ```
3. El GLB debe contener al menos Skeleton3D + AnimationPlayer con clips que contengan "idle", "walk" y "death" (case-insensitive).

## Recursos 3D recomendados (licencia verificada)

| Recurso | Autor | URL | Licencia | Notas low-spec |
|---------|-------|-----|----------|----------------|
| Free Low-Poly Characters CC0 | Vuena | https://github.com/Vuena/free-low-poly-characters-cc0 | CC0 | 2.5k–4.6k tris, idle/walk/death, Mixamo bones, ideal |
| WW2 Panzergrenadier 2k | britdawgmasterfunk | https://sketchfab.com/3d-models/ww2-panzergrenadier-2k-cc0-6a104431bcb8400080b79446ec019696 | CC0 (Sketchfab) | ~27k tris, rig Mixamo, PBR 2k — reducir texturas |
| Military RTS Character 1 | britdawgmasterfunk | https://sketchfab.com/3d-models/military-rts-character-1-cc0-908065a7006443b29edca30276750a6d | CC0 | 10k tris, LOD, adecuado |

**Regla:** solo CC0 o licencia que permita uso comercial + modificación. Documentar siempre autor, URL y modificaciones.

## Limitaciones actuales (declaradas)
- No se ha embebido ningún binario GLB en el repositorio (tamaño + verificación de licencia).
- Animaciones de aim/fire/reload/hit/crouch aún no mapeadas en el path GLB (solo idle/walk/death).
- AnimationTree no introducido todavía (se añadirá cuando haya un modelo de referencia validado).
- No se midió FPS real en este entorno (Godot 4.8 no ejecutado aquí).

## Criterios de aceptación pendientes de máquina local
- [ ] Importar un GLB CC0 en Godot 4.8 (GL Compatibility).
- [ ] Verificar que enemy usa el GLB cuando el path existe.
- [ ] Verificar fallback a HumanoidRig cuando el path no existe.
- [ ] Colisiones y LOS siguen funcionando.
- [ ] Muerte reproduce animación y emite señal.
- [ ] Medir FPS / RAM en 960×540 con 4–8 enemigos.

## Siguiente paso recomendado
1. Descargar 1–2 modelos de la tabla (preferir free-low-poly-characters-cc0 por triángulo count).
2. Colocar en `assets/models/`.
3. Probar en `scenes/tests/rig_preview.tscn` o main.
4. Solo entonces ampliar animaciones y facciones diferenciadas.
