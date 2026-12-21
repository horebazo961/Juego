# Arquitectura del proyecto

Estado documentado: rama `docs/arquitectura-y-estado` (base `feature/etapa-08-personajes-glb-low-spec`).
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
  enemy.gd                 Enemigo (CharacterBody3D + IA)
  character/
    humanoid_rig.gd        Esqueleto procedural + animaciones
    character_adapter.gd   Puente entidad de combate ↔ representación visual
    rig_preview.gd
assets/
  models/                  Reservado para modelos GLB (hoy solo README)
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
| Enemy | `scripts/enemy.gd` | IA de persecución/LOS, ataque, salud, señal `eliminated` |
| CharacterAdapter | `scripts/character/character_adapter.gd` | Elige GLB o rig procedural, valida el GLB y unifica la API de animación |
| HumanoidRig | `scripts/character/humanoid_rig.gd` | Skeleton3D procedural, meshes con BoneAttachment3D, estados de animación |
| Rig preview | `scripts/character/rig_preview.gd` | Escena de inspección del rig |

Regla de arquitectura: **la lógica de combate no conoce la malla ni el esqueleto**.
Enemy y Player hablan con `CharacterAdapter` (o con su propia cámara), nunca con
`Skeleton3D` directamente.

## 3. Flujo de ejecución

1. Godot abre `scenes/main.tscn`.
2. `World._ready()` ejecuta en orden: `_environment()` → `_level()` → crea `player` →
   `_hud()` → `_start_mission(0)`.
3. `_start_mission()` instancia enemigos (`enemy.gd`), conecta `eliminated` y actualiza
   los objetivos del HUD.
4. Cada enemigo crea su `CharacterAdapter`, que intenta GLB y, si no es válido, activa
   `HumanoidRig` procedural.
5. Al morir un enemigo, el adaptador termina su animación de muerte y emite
   `death_animation_finished`; el enemigo emite `eliminated` y se libera.
6. Al llegar a cero enemigos, la misión se marca completa y `N` avanza a la siguiente.

## 4. Señales

| Emisor | Señal | Consumidor |
|---|---|---|
| `player.gd` | `health_changed(value)` | `world.gd` (HUD) |
| `player.gd` | `ammo_changed(current, reserve)` | `world.gd` (HUD) |
| `player.gd` | `died` | `world.gd` (mensaje de derrota) |
| `enemy.gd` | `eliminated` | `world.gd` (progreso de misión) |
| `character_adapter.gd` | `death_animation_finished` | `enemy.gd` |

## 5. Recursos compartidos

- `HumanoidRig.Faction` (ALLIED / AXIS) define colores de uniforme.
- `CharacterAdapter.setup(body, faction, scale, preferred_glb_path)` es el punto de
  entrada único para cambiar la representación visual.
- No hay autoloads ni singletons: el estado de partida vive en `World`.

## 6. Dependencias

- Solo Godot 4.8 estándar. Sin addons ni plugins.
- No hay dependencias externas de Python, Node ni bases de datos.

## 7. Convenciones

- Interfaz y documentos en español; identificadores en inglés o español según el
  fichero existente (no renombrar por gusto).
- Commits con conventional commits: `feat(...)`, `fix(...)`, `docs(...)`.
- `world.gd` usa indentación de 4 espacios; el resto de scripts, tabuladores.
- Los `.gd.uid` generados por Godot 4.4+ forman parte del proyecto y deben versionarse.
- Toda funcionalidad nueva debe comprobarse en Godot 4.8 antes de darse por terminada.

## 8. Limitaciones conocidas

- `world.gd` concentra demasiadas responsabilidades (nivel, HUD, misiones, spawns).
- El personaje visible es un rig procedural de cajas: no hay skinning real todavía.
- Sin sistema de audio en esta rama (solo en la rama local de jugabilidad).
- Sin menús ni pausa en esta rama (solo en la rama local de jugabilidad).
- Un único mapa de arena; sin navegación (`NavigationAgent3D`) ni coberturas.
- No hay tests automáticos de GDScript; la verificación es ejecución en el motor.
