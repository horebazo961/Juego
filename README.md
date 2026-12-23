# WWII Combat: Legacy Edition

FPS 3D independiente de la Segunda Guerra Mundial para **Godot 4.8** (renderizador GL Compatibility).
Pensado para hardware modesto: Radeon R7 M440, Intel HD Graphics 620, 4 GB RAM.

## Estado actual

Rama de desarrollo `feature/etapa-17-open-world-survival`. Base funcional con:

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
| Integración de personajes con combate, armas y cámara | Funcional (Etapa 15) |
| Modo supervivencia postapocalíptico (10 supervivientes, mutantes, necesidades, fabricación, puntuación) | Jugable v1 (Etapa 16) |
| Mundo abierto: loot contextual por POI, audio interactivo y sistema acústico para la IA | Funcional (Etapa 17) |
| IA autónoma de supervivientes: percepción visual/acústica, memoria, cobertura, alianzas | Funcional (Etapa 17) |
| Catálogo de 15 variantes de personaje 3D producidas con Blender | Funcional (Etapa 18) |
| Infección con cadena, traición, inventario interactivo y contrato multijugador | Funcional (Etapa 19) |
| Combate desarmado, loot contextual y arranque sin armas estilo DayZ | Funcional (Etapa 20) |

## Ejecutar

1. Abre `project.godot` con Godot 4.8.
2. **F5** ejecuta `scenes/survival.tscn`: el **modo supervivencia** es la entrada principal,
   con menú y selector de duración (30/45/60 min).
3. Desde ese menú, **CAMPAÑA WWII (MODO CLÁSICO)** abre la campaña original
   (`scenes/main.tscn`), también conservada en la rama `legacy-wwii-campaign`.
4. Desde la campaña, **F9** vuelve al modo supervivencia.
5. Para inspeccionar el rig procedural: `scenes/tests/rig_preview.tscn` (**F6**).

## Controles

WASD mover · Ratón mirar · Clic disparar · Clic derecho apuntar · R recargar ·
E recoger · G granada · 1-5 arma · Espacio saltar · Ctrl agacharse · Shift correr ·
N siguiente misión · Esc pausa · F5 reiniciar · F9 modo supervivencia.

En el modo supervivencia: Z beber · X comer · C curar · V medicina ·
I inventario · K fabricar · T interactuar con otro superviviente.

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
| `tests/test_etapa_15.gd` | 54 |
| `tests/test_etapa_16.gd` | 82 |
| `tests/test_etapa_17.gd` | 79 |
| `tests/test_etapa_18.gd` | 15 |
| `tests/test_etapa_19.gd` | 88 |
| `tests/test_etapa_20.gd` | 41 |
| **Total** | **775** |

## Estructura

```text
scripts/
  player.gd, enemy.gd, world.gd
  world/     sector_config, sector_manager, level_builder, spawn_manager, mission_manager, loot_manager
  items/     item_db, pickup, inventory
  ai/        enemy_class, squad_coordinator
  weapons/   weapon_system, weapon_models, weapon_stats, grenade_projectile
  audio/     sfx, war_ambience, audio_manager
  character/ humanoid_rig, character_adapter, character_model_db, bone_resolver, first_person_arms, player_body
  survival/  config, item_db, inventario, necesidades, relaciones, generador de mundo, NPC/IA,
             mutantes, entorno/clima, fabricación, modificaciones, puntuación, partida, HUD,
             escena y sistema acústico compartido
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

- Solo hay un modelo humanoide verificado (Gobkit Rifleman, CC0): lo usan los enemigos AXIS
  y, provisionalmente, el cuerpo del jugador (oculto a su propia cámara). ALLIED usa el
  rig procedural de fallback.
- El modelo Gobkit tiene un estilo de cómic (cabeza grande): el aspecto "de caricatura" es
  del propio modelo CC0, no del sistema de animación.
- Los GLB solo traen 7 clips (`Idle`, `Walk`, `Run`, `Attack`, `Hit`, `Death`, `Special`):
  los estados `aim`, `crouch`, `crouch_walk`, `sprint`, `reload`, `switch` y `grenade`
  usan el clip más próximo documentado en `docs/ETAPA_15_INFORME_FINAL.md`.
- Las manos en primera persona son parte del modelo del arma; la manga que las une al
  borde de la pantalla es geometría provisional (sin skinning).
- Las zonas de impacto se calculan por altura (cabeza/torso/piernas) sobre la cápsula de
  colisión: no hay hitboxes por hueso.
- Modo supervivencia v1: un jugador humano + 9 NPC (no es multijugador online). El
  inventario de supervivencia del jugador convive con el arsenal FPS existente; las
  armas-artefacto modificables se gestionan en el inventario, no sustituyen al
  `WeaponSystem`. Sin modelos propios de mutante ni de NPC aliado.
- El informe completo de la Etapa 16 está en `docs/ETAPA_16_INFORME_FINAL.md`.
- Modo mundo abierto (Etapa 17): el mundo reutiliza la geometría de los 10 sectores y lo
  procedural por semilla es el contenido (POIs, loot, contaminación, clima, apariciones).
  No hay multijugador online (un jugador humano + 9 NPC), ni guardado desde menú, ni fauna.
  El informe completo está en `docs/ETAPA_17_INFORME_FINAL.md`.
- Personajes 3D (Etapa 18): 15 variantes GLB en `assets/characters/` producidas con Blender
  a partir del único modelo CC0 verificado; conservan el rig de 13 huesos y los 7 clips.
  No son «AAA»: el detalle es limitado por el activo base y el esqueleto. Sus fuentes
  `.blend` están en `assets/characters/source/` (ignoradas por Godot). El informe completo
  está en `docs/ETAPA_18_INFORME_FINAL.md`.
- Supervivencia avanzada (Etapa 19): el jugador empieza sin recursos, los NPC pueden
  aliarse y traicionar con causa registrada, la infección se transmite en cadena
  (NPC → mutante → NPC) y el inventario es interactivo. La preparación multijugador es
  SOLO un contrato de red (`NetworkContract`): no hay online real. Informe en
  `docs/ETAPA_19_INFORME_FINAL.md` y arquitectura en `docs/ETAPA_19_ARQUITECTURA.md`.
- Experiencia DayZ (Etapa 20): ningún superviviente humano empieza armado, combate
  cuerpo a cuerpo con alcance y stamina, loot contextual con armas raras, E abre el
  inventario interactivo y el arma de referencia tiene UV y animaciones reales.
  Los personajes siguen siendo variantes de un único modelo CC0 (no AAA).
  Informe en `docs/ETAPA_20_INFORME_FINAL.md`.

## Hardware objetivo

GL Compatibility obligatorio. Medir siempre FPS, tiempo de frame y RAM en el equipo
real antes de dar por alcanzado un objetivo de rendimiento.
