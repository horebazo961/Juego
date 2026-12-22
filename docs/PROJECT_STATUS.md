# Estado del proyecto

Última actualización: 2026-12-22
Rama de trabajo: `feature/etapa-08-correcciones-integracion`
(base `feature/etapa-08-personajes-glb-low-spec` + `2d03a5f` + `200c1b9`)
`main` sin tocar. Sin push realizado.

## Etapa actual

**Etapa 08.1 — Corrección e integración profesional de personajes 3D: COMPLETADA en su alcance.**
El mínimo de Etapa 08 (personaje militar real con malla skinned, esqueleto y animaciones,
integrado en el combate y comprobado en Godot 4.8) queda **VALIDADO** con el Gobkit Rifleman (CC0).
Quedan mejoras **PENDIENTES** (clip `Aim` propio, variantes, animaciones Fire/Reload/Hit).

## Objetivo

Sustituir el rig procedural por personajes humanoides GLB con esqueleto y animaciones reales,
manteniendo `HumanoidRig` como fallback, sin romper el combate, la IA ni el rendimiento.

## Estado por elemento (Etapa 08.1)

| Elemento | Estado |
|---|---|
| Validación estricta de GLB (`Skeleton3D`, `Skin` real, binds y `SkeletonPath` resueltos, clips reproducibles) | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Rechazo con motivo registrado (`get_last_validation_error`) y fallback `HumanoidRig` | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Máquina de estados `DEATH > AIM > RUN > WALK > IDLE` | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Locomoción no sobrescribe AIM; muerte bloquea transiciones | IMPLEMENTADO · PROBADO · VALIDADO |
| Alternativas válidas cuando falta un clip | IMPLEMENTADO · PROBADO · VALIDADO |
| `enemy.gd`: `faction`, `model_glb_path`, `model_scale`, `model_yaw_offset` y catálogo `FACTION_MODELS` | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| `enemy.gd`: fallback procedural si la facción no tiene modelo o la ruta falla | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Soldado GLB Gobkit Rifleman (CC0) en enemigos AXIS | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Pruebas automáticas en Godot 4.8 (`tests/test_etapa_08.gd`, 101/101) | IMPLEMENTADO · PROBADO |
| Previews `character_glb_preview.tscn` y `rig_preview.tscn` sin errores | IMPLEMENTADO · PROBADO |
| Clip `Aim` real en el modelo | PENDIENTE (se usa la alternativa `Idle`) |
| Modelo aliado y variantes (oficial, ametrallador, francotirador…) | PENDIENTE |
| Animaciones `Fire`/`Reload`/`Hit` conectadas al combate | PENDIENTE |
| `AnimationTree` | PENDIENTE |
| Revisión visual a corta distancia del apuntado en `main.tscn` | PENDIENTE |
| Reducir el atlas `512 × 2048` a ≤ 1024 × 1024 | PENDIENTE (decisión de asset) |
| FPS en combate con muchos enemigos y efectos | PENDIENTE de medir |

## Archivos modificados / añadidos en esta etapa

- `scripts/character/character_adapter.gd` — validación estricta + máquina de estados.
- `scripts/enemy.gd` — configuración visual por facción/ruta + apuntado por rango.
- `scripts/character/rig_preview.gd` — corrección de `look_at` antes de `add_child`.
- `scenes/tests/character_glb_preview.gd` / `.tscn` — escala/giro del asset y estado visible.
- `tests/test_etapa_08.gd` — 101 comprobaciones automáticas.
- `tests/benchmark_etapa_08.gd` — medición real de rendimiento.
- `tests/fixtures/*.tscn` — 7 escenas inválidas + 2 válidas de laboratorio.
- `docs/ETAPA_08_PERSONAJES_GLB.md`, `docs/PROJECT_STATUS.md`, `docs/ARCHITECTURE.md`,
  `assets/models/characters/README.md` — documentación.
- `*.gd.uid` — versionados (7 archivos).

## Commits de la rama

| SHA | Descripción |
|---|---|
| `2d03a5f` | feat(etapa-08): soldado GLB CC0 de Gobkit integrado con fallback procedural (heredado) |
| `200c1b9` | docs(arquitectura): arquitectura actual y estado reanudable del proyecto |
| `cff7cc3` | chore(godot): versionar archivos .gd.uid generados por Godot 4.8 |
| `ec01aff` | fix(character): validacion estricta de GLB y maquina de estados de animacion |
| `296ceed` | feat(enemy): ruta GLB configurable por facción con fallback procedural |
| `17cece9` | fix(tests): cámara de rig_preview y estado visible en la preview GLB |
| `b30be76` | test(etapa-08): pruebas en Godot 4.8 de validación, estados, enemigos e integración |
| (este commit) | docs(etapa-08.1): estado, pruebas y rendimiento observado |

## Pruebas ejecutadas

```text
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_08.gd
→ RESULTADO ETAPA 08.1: 101 pasadas, 0 fallidas (exit 0)
```

```text
Godot_v4.8-stable_win64_console.exe --path . --script res://tests/benchmark_etapa_08.gd
→ main.tscn, 4 enemigos GLB, 1280×720, GL Compatibility, VSync off:
   10,53 ms/frame · 95,0 FPS · 116 draw calls · 42.166 primitivas · 152 nodos
   60,3 MB RAM estática · 27,3 MB VRAM
```

- `main.tscn` headless: 4 × `GLB aceptado`, sin errores de script.
- `character_glb_preview.tscn` y `rig_preview.tscn`: sin errores.
- Render real (`--write-movie`): el soldado GLB aparece a escala humana en el escenario.

Detalle completo de casos en `docs/ETAPA_08_PERSONAJES_GLB.md`.

## Problemas corregidos

1. El `CharacterAdapter` aceptaba una malla por estar junto al esqueleto; ahora exige `Skin` real,
   binds resueltos y `SkeletonPath` válido.
2. No se comprobaba que el clip pudiera reproducirse; ahora se prueba `play()` antes de aceptar.
3. La locomoción sobrescribía el apuntado en el frame siguiente; ahora AIM tiene prioridad.
4. La muerte no bloqueaba transiciones posteriores ni evitaba dobles señales; ahora sí.
5. Los clips importados con `LOOP_NONE` no se repetían; ahora idle/walk/run/aim son lineales.
6. `glb_instance` no quedaba asignado tras la validación (detectado por las pruebas); corregido.
7. `character_glb_preview` mostraba el Rifleman sin escala/giro; corregido en la escena.
8. `rig_preview.gd` llamaba a `look_at` antes de `add_child`; corregido.
9. `enemy.gd` tenía la ruta GLB rígida y sin opción por facción; ahora es configurable con catálogo.

## Problemas pendientes

1. Rifleman no trae clip `Aim`: el estado AIM usa `Idle` como alternativa visual.
   Opciones: crear un clip de apuntado en Blender o mapear un clip existente (`Attack`/`Special`).
2. No hay modelo aliado ni variantes alemanas (oficial, ametrallador…). El pack Gobkit Vol. 4
   (CC0) contiene 8 personajes con rig compartido.
3. La textura del Rifleman es un atlas `512 × 2048`; supera los 1024 px de alto.
4. `world.gd` sigue concentrando nivel, HUD, misiones y spawns.
5. El benchmark mide la primera misión en idle; faltan mediciones en combate intensivo.

## Decisiones técnicas

- Mantener GL Compatibility; no cambiar a Forward+ sin demostración de ventaja en el hardware objetivo.
- Validación en el árbol (antes de aceptar) para que `SkeletonPath` y `root_node` se resuelvan como en juego.
- `CharacterAdapter` sigue siendo el único punto de entrada visual; el combate no conoce malla ni esqueleto.
- Los clips GLB se configuran en bucle sobre el recurso compartido (sin duplicar recursos).
- `FACTION_MODELS.ALLIED` usa ruta vacía para no referenciar archivos inexistentes.
- No mergear ni subir a `main` sin autorización del desarrollador.

## Trabajo pendiente en otras ramas locales

- `local/jugabilidad-nave-ui` (`cafe99c`): tercera persona con `SpringArm3D`, nave espacial con
  dogfight, menú principal, pausa, opciones persistentes, checkpoints, feedback de combate y
  sonidos procedurales. Sin mergear; requiere decisión de integración.
- `feature/etapa-08-glb-soldado` (`2d03a5f`): ancestro de la rama actual; puede considerarse integrada.

## Siguiente tarea exacta

Revisión visual a corta distancia en `main.tscn` del apuntado y la orientación del Rifleman
(colocar al jugador cerca de un enemigo y comprobar que mira y apunta al jugador) y, a
continuación, incorporar una variante alemana del mismo pack Gobkit para misiones avanzadas
(o un modelo aliado cuando exista un asset CC0 verificado). Con el mínimo de Etapa 08 validado,
la Etapa 09 (armamento 3D y sistema FPS) queda desbloqueada si el desarrollador decide priorizarla.
