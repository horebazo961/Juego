# WWII Combat: Legacy Edition

FPS 3D independiente de la Segunda Guerra Mundial para **Godot 4.8** (renderizador GL Compatibility).
Pensado para hardware modesto: Radeon R7 M440, Intel HD Graphics 620, 4 GB RAM.

## Estado actual

Rama de desarrollo `feature/etapa-14-realistic-characters`. Base funcional con:

| Sistema | Estado |
|---|---|
| Cámara FPS 360° con respuesta directa al ratón | Funcional |
| Movimiento, salto, agacharse, pausa y reinicio | Funcional |
| Arsenal del jugador (Kar98k, Garand, MP40, M1911, granadas) | Funcional |
| Mundo sectorial de 10 zonas conectadas | Funcional |
| Suministros, inventario y mejoras de armas | Funcional |
| IA con 5 clases, percepción, cobertura y escuadrón | Funcional |
| Audio bélico procedural y recargas sincronizadas | Funcional |
| Personajes GLB con esqueleto, skin y animaciones | Parcial (ver limitaciones) |

## Ejecutar

1. Abre `project.godot` con Godot 4.8.
2. **F5** ejecuta `scenes/main.tscn`.
3. Para inspeccionar el rig procedural: `scenes/tests/rig_preview.tscn` (**F6**).

## Controles

WASD mover · Ratón mirar · Clic disparar · Clic derecho apuntar · R recargar ·
E recoger · G granada · 1-5 arma · Espacio saltar · Ctrl agacharse · Shift correr ·
N siguiente misión · Esc pausa · F5 reiniciar.

## Pruebas

Cada suite es un script de Godot que termina imprimiendo `RESULTADO ...` y devuelve
código de salida 0 si todo pasa:

```text
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/<suite>.gd
```

| Suite | Pruebas |
|---|---|
| `tests/test_etapa_08.gd` | 101 |
| `tests/test_camera_360.gd` | 25 |
| `tests/test_etapa_10.gd` | 79 |
| `tests/test_etapa_11.gd` | 53 |
| `tests/test_etapa_12.gd` | 42 |
| `tests/test_etapa_13.gd` | 44 |
| `tests/test_etapa_14.gd` | 76 |
| **Total** | **420** |

## Estructura

```text
scripts/
  player.gd, enemy.gd, world.gd
  world/     sector_config, sector_manager, level_builder, spawn_manager, mission_manager, loot_manager
  items/     item_db, pickup, inventory
  ai/        enemy_class, squad_coordinator
  weapons/   weapon_system, weapon_models, weapon_stats, grenade_projectile
  audio/     sfx, war_ambience
  character/ humanoid_rig, character_adapter, character_model_db, bone_resolver, first_person_arms
  ui/        hud, game_settings
assets/models/characters/   modelos GLB licenciados (ver README interno)
assets/audio/               reservado para audio con licencia verificada
docs/                       documentación por etapa
tests/                      suites automáticas
tools/                      auditoría de assets
```

## Licencias de activos

Solo modelos con licencia **CC0** (o equivalente que permita uso comercial y modificación).
Registro en `assets/models/characters/README.md` y `docs/AUDIO_ASSET_LICENSES.md`.
Todo el audio es procedural y original del proyecto.

## Limitaciones actuales

- Solo hay un modelo humanoide verificado (Gobkit Rifleman, CC0) para la facción AXIS;
  ALLIED usa el rig procedural de fallback.
- Los GLB solo traen 7 clips (`Idle`, `Walk`, `Run`, `Attack`, `Hit`, `Death`, `Special`):
  los estados `aim`, `crouch`, `crouch_walk`, `sprint`, `reload`, `switch` y `grenade`
  usan el clip más próximo documentado en `docs/ETAPA_14_PERSONAJES_3D_REALISTAS.md`.
- Los brazos en primera persona son una representación geométrica provisional.

## Hardware objetivo

GL Compatibility obligatorio. Medir siempre FPS, tiempo de frame y RAM en el equipo
real antes de dar por alcanzado un objetivo de rendimiento.
