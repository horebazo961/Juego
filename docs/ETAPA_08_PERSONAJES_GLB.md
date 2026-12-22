# Etapa 08 — Personajes 3D GLB (Low-Spec) — Estado tras Etapa 08.1

Rama de trabajo: `feature/etapa-08-correcciones-integracion`
(base `feature/etapa-08-personajes-glb-low-spec` + `2d03a5f` con el soldado GLB + `200c1b9` de documentación).
Motor: **Godot 4.8**, renderizador **GL Compatibility**.

## Leyenda de estados

- **IMPLEMENTADO**: existe código o recurso en el repositorio.
- **INTEGRADO**: está conectado al juego o a la escena que lo usa (no solo al archivo de pruebas).
- **PROBADO**: se ejecutó en Godot 4.8 y se observó el resultado.
- **VALIDADO**: pasó los criterios de aceptación definidos para esta etapa.
- **PENDIENTE**: todavía no está terminado.

## Resumen por elemento

| Elemento | Estado |
|---|---|
| Validación estricta de GLB en `CharacterAdapter` | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Fallback automático a `HumanoidRig` con motivo registrado | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Máquina de estados `DEATH > AIM > RUN > WALK > IDLE` | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Alternativas cuando falta un clip (`idle/walk/run/aim/death`) | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Ruta GLB configurable por facción en `enemy.gd` | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Soldado GLB militar real (Gobkit Rifleman, CC0) | IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO |
| Pruebas automáticas en Godot (`tests/test_etapa_08.gd`) | IMPLEMENTADO · PROBADO (101/101) |
| Clip `Aim` real en el modelo | PENDIENTE (Rifleman no trae clip de apuntado; se usa la alternativa `Idle`) |
| Modelo aliado y más variantes (oficial, ametrallador…) | PENDIENTE |
| Animaciones `Fire`/`Reload`/`Hit` en el juego | PENDIENTE (los clips existen en el GLB, sin integrar todavía) |
| `AnimationTree` | PENDIENTE (hoy se usa `AnimationPlayer` directo) |
| Revisión visual a corta distancia del apuntado en `main.tscn` | PENDIENTE (sí verificado en la escena de vista previa y en pruebas) |
| Medición de FPS en combate con muchos enemigos y efectos | PENDIENTE |

---

## 1. CharacterAdapter — validación estricta

**IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO.**

Un GLB/escena solo se acepta si supera **todas** estas comprobaciones (el fallo se registra
con `push_warning`, queda disponible en `get_last_validation_error()` y activa `HumanoidRig`):

1. La ruta existe y carga como `PackedScene`; la raíz es `Node3D`.
2. Existe al menos un `Skeleton3D`.
3. Existe al menos un `MeshInstance3D` con **Skin real** (`skin != null` y `bind_count > 0`).
   **Ya no se acepta una malla suelta por estar junto al esqueleto.**
4. El `SkeletonPath` de la malla resuelve a un `Skeleton3D` y ese esqueleto tiene huesos.
5. Todos los binds del `Skin` resuelven a huesos del esqueleto (por índice o por nombre).
6. Existe un `AnimationPlayer` cuyo `root_node` resuelve.
7. Hay al menos un clip de locomoción aprovechable (`idle`, `walk` o `run`), con duración > 0
   y al menos una pista.
8. El clip se reproduce de verdad (`play()`, `is_playing()`, `current_animation`).

La instancia se añade al árbol antes de validar para que los `NodePath` relativos se resuelvan
igual que en el juego. Si falla cualquier paso se quita del árbol y se libera.

### Rechazos probados (fixtures en `tests/fixtures/`)

| Caso | Motivo registrado |
|---|---|
| `invalid_no_skeleton.tscn` | `no contiene Skeleton3D` |
| `invalid_no_skin.tscn` (malla hija del esqueleto, sin Skin) | `malla sin Skin (no se acepta una malla suelta junto al esqueleto)` |
| `invalid_bad_skeleton_path.tscn` | `el SkeletonPath de la malla (../NoExiste) no resuelve a un Skeleton3D` |
| `invalid_unresolved_bind.tscn` | `los binds del Skin no resuelven a huesos del Skeleton3D` |
| `invalid_no_animation_player.tscn` | `no contiene AnimationPlayer` |
| `invalid_no_usable_clips.tscn` (solo clip `Attack`) | `sin clips de locomoción reproducibles (idle/walk/run)` |
| Ruta inexistente `NoExiste.glb` | `archivo GLB no encontrado` |

## 2. Máquina de estados de animación

**IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO.**

Prioridades dentro de `CharacterAdapter`:

```
DEATH (4) > AIM (3) > RUN (2) > WALK (1) > IDLE (0)
```

- `DEATH` bloquea cualquier transición posterior (aim, walk, run, idle e incluso otro `play_death`).
- Mientras `_aiming` es verdadero, la locomoción **no** sobrescribe `AIM`; se sigue calculando
  el estado de locomoción para aplicarlo al soltar el apuntado.
- Umbrales de locomoción: caminar con velocidad > 0,2 m/s; correr con > 4,5 m/s y en suelo.
- No se reinicia un clip si ya se está reproduciendo el mismo clip lógico (evita cortes cada frame).
- API pública conservada: `setup`, `sync_locomotion`, `play_aim`, `play_death`, `get_rig`,
  `is_using_glb`, `get_available_clips`.
- Diagnóstico nuevo: `get_last_validation_error`, `get_available_animations`, `get_state_name`,
  `get_current_clip`, `is_aiming`, `is_dead`, `get_state_priority`.

### Alternativas cuando falta un clip

| Estado lógico | Cadena de alternativas |
|---|---|
| `idle` | idle → walk → run |
| `walk` | walk → run → idle |
| `run` | run → walk → idle |
| `aim` | aim → idle → walk → run |
| `death` | death (sin clip: conserva la pose y espera una duración segura antes de emitir la señal) |

El mapeo de nombres acepta los nombres habituales (`Idle`, `Walk`, `Run`, `Aim`, `Death` y alias
como `Running`, `die`, `rifle_aim`…), con coincidencia exacta prioritaria y luego por palabra.

### Bucles

Los clips glTF de Godot se importan con `loop_mode = LOOP_NONE`. Al aceptar un modelo,
`idle/walk/run/aim` se configuran en `LOOP_LINEAR` y `death` en `LOOP_NONE` (se reproduce una vez
y mantiene el último fotograma). Se modifica el recurso `Animation` compartido, sin duplicarlo.

## 3. Integración en Enemy

**IMPLEMENTADO · INTEGRADO · PROBADO.**

`scripts/enemy.gd` expone:

| Propiedad | Uso |
|---|---|
| `faction` (`HumanoidRig.Faction`) | Elige el modelo del catálogo y los colores del fallback |
| `model_glb_path` (`@export_file("*.glb")`) | Ruta GLB explícita; vacía = catálogo de la facción |
| `model_scale`, `model_yaw_offset` | Ajustes cuando se usa una ruta explícita |

Catálogo `FACTION_MODELS`:

| Facción | Modelo | Escala / giro | Resultado |
|---|---|---|---|
| `AXIS` | `res://assets/models/characters/Rifleman.glb` | ×13 / 180° | GLB activo |
| `ALLIED` | ruta vacía | — | Fallback procedural (no se apunta a archivos inexistentes) |

Comportamiento de combate conservado (señal `eliminated`, `take_damage`, `health`, ataque,
línea de visión). El enemigo apunta (`play_aim(true)`) cuando ve al jugador a ≤ 8 m, camina hacia
él entre 8 y 25 m y mira hacia el jugador mientras lo ve. Al morir, `play_death()` reproduce
`Death` y al terminar emite `death_animation_finished` → `eliminated`.

## 4. Personaje real incorporado (Gobkit Rifleman, CC0)

**IMPLEMENTADO · INTEGRADO · PROBADO · VALIDADO.**

| Campo | Valor medido en Godot 4.8 |
|---|---|
| Archivo | `assets/models/characters/Rifleman.glb` (534.200 bytes) |
| Autor / licencia | Gobkit — CC0 1.0 |
| Esqueleto | `Skeleton3D` con 13 huesos |
| Malla | 1 `MeshInstance3D` con `Skin` de 13 binds por nombre, todos resueltos |
| `SkeletonPath` | `..` → resuelto al `Skeleton3D` |
| Geometría | 3.272 triángulos, 1 superficie, 1 material |
| Textura | atlas `512 × 2048` (1.048.576 px, equivalente en píxeles a 1024²) |
| Clips en el GLB | Attack, Death, Hit, Idle, Run, Special, Walk |
| Clips mapeados | `idle→Idle`, `walk→Walk`, `run→Run`, `death→Death` |
| Clip faltante | `aim` → alternativa `Idle` |
| Ajustes en juego | `glb_scale = 13.0`, `glb_yaw_offset = PI` |

Registro completo del asset en `assets/models/characters/README.md`.

## 5. Pruebas ejecutadas (Godot 4.8)

Comando:

```text
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_08.gd
```

Resultado: **101 pasadas, 0 fallidas**, código de salida **0**.

| Bloque | Qué comprueba |
|---|---|
| Sin GLB | fallback `HumanoidRig`, estados idle/walk/run/aim y bloqueo de AIM por locomoción |
| GLB Rifleman válido | 13 huesos, Skin de 13 binds, `SkeletonPath` resuelto, clips mapeados, bucle, escala ×13 y giro 180° |
| GLB inválidos | los 7 casos de la tabla anterior se rechazan, registran motivo y liberan la instancia |
| Fixture con los 5 clips | `walk→Walk`, `run→Run`, `run`, `aim→Aim` real, AIM gana a RUN, prioridades |
| Locomoción | idle/walk/run/idle, en el aire no camina |
| Apuntado | AIM no es sobrescrito por WALK ni RUN; al soltar vuelve a la locomoción actual |
| Clips faltantes | modelo solo con `Idle`: run/aim usan `Idle` como alternativa; muerte sin clip emite señal |
| Muerte | `Death`, bloqueo total de transiciones y señal `death_animation_finished` una sola vez |
| Enemigo configurable | AXIS→Rifleman, ALLIED→fallback, ruta inválida→fallback con motivo, ruta válida→GLB |
| Combate con enemigo real | a 10 m `walk/Walk`, a ≤ 8 m `aim`, `take_damage(100)` → `Death`, `eliminated` y liberación |
| Integración `main.tscn` | 4 enemigos, los 4 con GLB, idle inicial, muerte → `remaining` 4→3 y enemigo liberado |

Otras verificaciones ejecutadas:

- `main.tscn` headless (`--quit-after 120`): 4 × `GLB aceptado`, sin errores de script.
- `character_glb_preview.tscn`: `GLB ACTIVO`, clips `idle/walk/run/death`.
- `rig_preview.tscn`: sin errores tras corregir `look_at` antes de `add_child`.
- Renderizado real con `--write-movie`: preview a 1,50 ms/frame CPU y 1,85 ms/frame GPU;
  `main.tscn` muestra al soldado GLB en el escenario.

Avisos conocidos (no bloqueantes):

- Al importar el GLB, Godot emite `Sparse indices buffer view size did not exactly match the expected size`;
  el modelo carga, se anima y se renderiza bien.
- El fixture inválido `invalid_unresolved_bind.tscn` provoca a propósito el error de Godot
  `Skin bind #0 contains named bind ... but Skeleton3D has no bone by that name` durante la prueba.

## 6. Rendimiento observado

`tests/benchmark_etapa_08.gd` sobre `main.tscn` (primera misión, 4 enemigos GLB), ventana 1280×720,
GL Compatibility, VSync desactivado, 60 frames de calentamiento + 240 medidos, en este equipo
(AMD Radeon R7 M440):

| Métrica | Valor observado |
|---|---|
| Frame time medio | 10,53 ms |
| FPS medio | 95,0 |
| Draw calls | 116 |
| Primitivas | 42.166 |
| Objetos | 212 |
| Nodos | 152 |
| Memoria estática | 60,3 MB |
| VRAM | 27,3 MB |

Notas: es una sola ejecución, con los enemigos en idle al inicio de la misión y sin combate
intenso; no es una garantía de rendimiento en misiones avanzadas.

Presupuesto del asset: 3.272 triángulos (objetivo 8.000–15.000), 1 material compartido y un atlas
de 1 MP. La textura mide `512 × 2048`: cumple el presupuesto de píxeles pero supera los 1024 px
de alto; **PENDIENTE** decidir si se recorta/reduce el atlas a ≤ 1024 × 1024.

## 7. Cómo probar

1. Vista aislada: abrir `scenes/tests/character_glb_preview.tscn` → F6. Teclas: `1` aim,
   `2` soltar aim, `3` death. La etiqueta muestra estado lógico y clip real.
2. Juego: `scenes/main.tscn` → F5.
3. Pruebas automáticas: comando de la sección 5.
4. Benchmark: `Godot_v4.8-stable_win64_console.exe --path . --script res://tests/benchmark_etapa_08.gd`.

## 8. Criterio de finalización de Etapa 08

El criterio mínimo —existir un personaje humanoide con malla skinned real, esqueleto y
animaciones, integrado en el escenario de combate y comprobado en Godot 4.8— está **VALIDADO**
con el Gobkit Rifleman (CC0). El clip `Aim` propio y las variantes quedan como mejora **PENDIENTE**
(ver resumen); el apuntado ya funciona mediante la alternativa válida `Idle`.
