# Arquitectura del proyecto

Estado documentado: rama `feature/etapa-08-correcciones-integracion` (base Etapa 08 + Etapa 08.1).
Motor: **Godot 4.8**, renderizador **GL Compatibility** (no Forward+).

## 1. Estructura de carpetas

```
project.godot              Configuración del proyecto (escena inicial: scenes/main.tscn)
scenes/
  main.tscn                Escena del juego: un único nodo World (Node3D) con world.gd
  tests/
    rig_preview.tscn       Vista previa del rig procedural
    character_glb_preview.tscn  Validación de carga GLB vs fallback
    character_glb_preview.gd
scripts/
  world.gd                 Nivel, HUD, misiones, spawns y orquestación
  player.gd                Jugador (CharacterBody3D)
  enemy.gd                 Enemigo (CharacterBody3D + IA) con configuración visual por facción
  character/
    humanoid_rig.gd        Esqueleto procedural + animaciones (fallback)
    character_adapter.gd   Puente entidad de combate ↔ representación visual + máquina de estados
    rig_preview.gd
assets/
  models/                  Modelos GLB (hoy: characters/Rifleman.glb, CC0 de Gobkit)
tests/
  test_etapa_08.gd         Pruebas automáticas en Godot 4.8 (101 comprobaciones)
  benchmark_etapa_08.gd    Medición real de rendimiento con ventana
  fixtures/                Escenas válidas/inválidas para las pruebas del adaptador
docs/
  ARCHITECTURE.md          Este documento
  PROJECT_STATUS.md        Estado reanudable del proyecto
  ETAPA_07_PERSONAJES_3D.md
  ETAPA_08_PERSONAJES_GLB.md
  BLENDER_GLB_PIPELINE.md
  history/                 Documentación antigua
```

## 2. Responsabilidades de cada sistema

| Sistema | Fichero | Responsabilidad |
|---|---|---|
| World | `scripts/world.gd` | Construye entorno y nivel en código, crea el HUD, gestiona misiones y oleadas, instancia jugador y enemigos |
| Player | `scripts/player.gd` | Movimiento FPS, cámara, arma visual, disparo por raycast, salud y munición |
| Enemy | `scripts/enemy.gd` | IA de persecución/LOS, apuntado por rango, ataque, salud, señal `eliminated`; resuelve el modelo visual por facción (catálogo o ruta explícita) |
| CharacterAdapter | `scripts/character/character_adapter.gd` | Valida el GLB, elige GLB o rig procedural, unifica la API de animación y aplica prioridades de estado |
| HumanoidRig | `scripts/character/humanoid_rig.gd` | Skeleton3D procedural, meshes con BoneAttachment3D, estados de animación |
| Rig preview | `scripts/character/rig_preview.gd` | Escena de inspección del rig |
| Tests | `tests/` | Pruebas automáticas y benchmark; no forman parte del juego |

Regla de arquitectura: **la lógica de combate no conoce la malla ni el esqueleto**.
Enemy y Player hablan con `CharacterAdapter` (o con su propia cámara), nunca con
`Skeleton3D` directamente.

## 3. Flujo de ejecución

1. Godot abre `scenes/main.tscn`.
2. `World._ready()` ejecuta en orden: `_environment()` → `_level()` → crea `player` →
   `_hud()` → `_start_mission(0)`.
3. `_start_mission()` instancia enemigos (`enemy.gd`), conecta `eliminated` y actualiza
   los objetivos del HUD.
4. `Enemy._ready()` resuelve su configuración visual (`model_glb_path` o catálogo
   `FACTION_MODELS[faction]`) y llama a `adapter.setup(...)`. El adaptador:
   - instancia el GLB en el árbol y lo valida (Skeleton3D, Skin real con binds resueltos,
     SkeletonPath resuelto, AnimationPlayer con root_node válido, clip reproducibles);
   - si falla, lo libera, registra el motivo y activa `HumanoidRig` procedural;
   - si pasa, configura los bucles y arranca en `idle`.
5. Cada físico, `Enemy._physics_process()` llama a `adapter.play_aim(ve_objetivo)` y
   `adapter.sync_locomotion(...)`. La máquina de estados aplica `DEATH > AIM > RUN > WALK > IDLE`
   y, si falta un clip, usa la cadena de alternativas.
6. Al morir un enemigo, el adaptador reproduce `death` (una vez), bloquea nuevas transiciones
   y emite `death_animation_finished`; el enemigo emite `eliminated` y se libera.
7. Al llegar a cero enemigos, la misión se marca completa y `N` avanza a la siguiente.

## 4. Señales

| Emisor | Señal | Consumidor |
|---|---|---|
| `player.gd` | `health_changed(value)` | `world.gd` (HUD) |
| `player.gd` | `ammo_changed(current, reserve)` | `world.gd` (HUD) |
| `player.gd` | `died` | `world.gd` (mensaje de derrota) |
| `enemy.gd` | `eliminated` | `world.gd` (progreso de misión) |
| `character_adapter.gd` | `death_animation_finished` | `enemy.gd` |

## 5. Recursos compartidos

- `HumanoidRig.Faction` (ALLIED / AXIS) define colores de fallback y la entrada del catálogo de modelos.
- `CharacterAdapter.setup(body, faction, scale, preferred_glb_path)` es el punto de
  entrada único para cambiar la representación visual.
- `Enemy.FACTION_MODELS` es el catálogo de modelos GLB por facción (ruta, escala, giro).
- Los recursos del GLB (malla, material, animaciones) se comparten entre enemigos del mismo
  `PackedScene`; solo se configura el `loop_mode` de las animaciones, sin duplicarlas.
- No hay autoloads ni singletons: el estado de partida vive en `World`.

## 6. Dependencias

- Solo Godot 4.8 estándar. Sin addons ni plugins.
- No hay dependencias externas de Python, Node ni bases de datos.

## 7. Pruebas

```text
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_08.gd
Godot_v4.8-stable_win64_console.exe --path . --script res://tests/benchmark_etapa_08.gd
```

Las pruebas usan `CharacterAdapter` real, los fixtures de `tests/fixtures/`, `enemy.gd` y
`scenes/main.tscn`; no son mocks.

## 8. Convenciones

- Interfaz y documentos en español; identificadores en inglés o español según el
  fichero existente (no renombrar por gusto).
- Commits con conventional commits: `feat(...)`, `fix(...)`, `docs(...)`, `test(...)`.
- `world.gd` usa indentación de 4 espacios; el resto de scripts, tabuladores.
- Los `.gd.uid` generados por Godot 4.4+ forman parte del proyecto y están versionados.
- Toda funcionalidad nueva debe comprobarse en Godot 4.8 antes de darse por terminada.

## 9. Limitaciones conocidas

- `world.gd` concentra demasiadas responsabilidades (nivel, HUD, misiones, spawns).
- El Rifleman GLB no tiene clip `Aim`; el estado AIM usa `Idle` como alternativa.
- No hay modelo aliado todavía: `Faction.ALLIED` usa el rig procedural.
- Sin `AnimationTree` ni animaciones de disparo/recarga conectadas.
- Sin sistema de audio en esta rama (solo en la rama local de jugabilidad).
- Sin menús ni pausa en esta rama (solo en la rama local de jugabilidad).
- Un único mapa de arena; sin navegación (`NavigationAgent3D`) ni coberturas.
