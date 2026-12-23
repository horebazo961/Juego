# Etapa 16 — Supervivencia postapocalíptica: informe final

Rama: `feature/etapa-16-postapocalyptic-survival`, creada desde `c230904`
(HEAD de la Etapa 15). `main` no se ha modificado.

---

## 1. Resumen de la implementación

Se ha añadido un **modo de juego nuevo** completo sobre el proyecto existente:
una primera versión jugable de FPS de supervivencia postapocalíptica en la que
un jugador humano y nueve NPC compiten por sobrevivir en un mundo hostil.

- Partida de 30, 45 (por defecto) o 60 minutos, con estados
  `MAIN_MENU → WORLD_GENERATION → MATCH_START → ACTIVE_MATCH → FINAL_SURVIVAL →
  MATCH_RESULTS → RETURN_TO_MENU`.
- Diez supervivientes con el **mismo sistema de datos** (jugador y NPC):
  identidad, necesidades, inventario, personalidad dinámica, memoria, relaciones
  y objetivos.
- Mundo generado por **semilla reproducible** con recursos, zonas contaminadas,
  territorios mutantes y posiciones iniciales; validación física de posiciones.
- IA de NPC basada en necesidades, percepción limitada, memoria, relaciones y
  evaluación de riesgo; **simulación jerárquica** por distancia.
- Tres arquetipos mutantes con territorio, persecución, retirada y grupo.
- Entorno dinámico: ciclo día/noche, clima, temperatura y radiación que afectan
  al juego.
- Inventario con límite de peso y origen auditado, fabricación, modificaciones
  de armas, puntuación con historial y resolución de victoria.
- HUD con barras, temporizador, contadores, peligro, entorno, menú, inventario,
  fabricación y resultados.

## 2. Arquitectura anterior y nueva

**Anterior (Etapas 10–15):** campaña WWII con mundo sectorial de 10 zonas,
jugador FPS (`player.gd`), IA de enemigos por clases, adaptadores de personajes
GLB y HUD.

**Nueva (Etapa 16), sin romper lo anterior:**

```text
survival.tscn (SurvivalWorld)
 ├─ SurvivalHUD        menú, barras, inventario, fabricación, resultados
 └─ SurvivalMatch      máquina de estados y temporizador
     └─ MundoDeSupervivencia
         ├─ player.gd + SurvivalPlayerLink   (jugador = superviviente 0)
         ├─ SectorManager (+ observadores NPC)
         ├─ EnvironmentManager → WeatherSystem
         ├─ SurvivorManager → 9 × SurvivorNPC → NPCDecisionSystem
         ├─ MutantManager → MutantEntity
         └─ LootRegistry → SurvivalPickup

Datos compartidos: SurvivorData → SurvivalNeeds + InventoryComponent
Servicios: RelationshipSystem, ScoringSystem, CraftingSystem, WeaponModSystem, SurvivalNav
```

La campaña original conserva su escena y su flujo: `main.tscn` sigue siendo la
escena principal y el nuevo modo se abre con **F9** o ejecutando `survival.tscn`.

## 3. Archivos creados

- `scripts/survival/`: `survival_config.gd`, `survival_item_db.gd`,
  `inventory_component.gd`, `survival_needs.gd`, `relationship_system.gd`,
  `survivor_data.gd`, `world_generator.gd`, `environment_manager.gd`,
  `weather_system.gd`, `survival_nav.gd`, `npc_decision.gd`, `survivor_npc.gd`,
  `survivor_manager.gd`, `mutant_entity.gd`, `mutant_manager.gd`,
  `loot_registry.gd`, `survival_pickup.gd`, `crafting_system.gd`,
  `weapon_mod_system.gd`, `scoring_system.gd`, `match_manager.gd`,
  `survival_player.gd`, `survival_hud.gd`, `survival_world.gd` (+ `.uid`).
- `scenes/survival.tscn`.
- `tests/test_etapa_16.gd` (+ `.uid`).
- `tools/capture_etapa16.gd`, `tools/benchmark_etapa16.gd`,
  `tools/full_match_etapa16.gd`, `tools/smoke_etapa16.gd` (+ `.uid`).
- `docs/ETAPA_16_INFORME_FINAL.md`.
- `docs/capturas/etapa16/*.jpg` (6 capturas).

## 4. Archivos modificados

- `scripts/player.gd`: propiedad `survival_link`, interacción delegada y guarda
  de las teclas numéricas cuando hay un panel abierto.
- `scripts/world/sector_manager.gd`: observadores adicionales opcionales (los
  sectores de NPC cercanos también se cargan). Sin observadores se comporta igual.
- `scripts/world.gd`: **F9** abre el modo supervivencia.
- `README.md`: estado, controles, pruebas (554) y limitaciones.

## 5. Archivos conservados

Toda la campaña: `scenes/main.tscn`, `world.gd` (salvo F9), misión, oleadas,
`enemy.gd`, `weapon_system.gd`, `character_adapter.gd`, HUD de campaña y sus
suites de pruebas. No se ha eliminado ningún sistema funcional.

## 6. Funcionalidades terminadas

- Menú con selección de duración y flujo completo de partida.
- Generación por semilla guardada y reproducible; validación de suelo/espacio.
- 10 supervivientes (1 jugador + 9 NPC) con inventarios independientes.
- Necesidades: hambre, sed, energía, sueño, temperatura, salud, hemorragia,
  infección, radiación, estrés, miedo, con estados legibles.
- Inventario por peso, 12 categorías, origen auditado, consumo, equipo y munición.
- Recogida con E, consumo rápido (Z/X/C/V), intercambio con T.
- Fabricación con materiales y herramienta; modificaciones de armas con ranuras
  y compatibilidad.
- IA de supervivientes con percepción limitada, memoria, relaciones, comercio,
  robo, ataque, ayuda y huida.
- Mutantes con tres arquetipos, territorio, percepción, persecución, retirada,
  grupo y jerarquía.
- Entorno y clima funcionales (día/noche, lluvia, niebla, temperatura, radiación).
- Puntuación por eventos auditables con separación mapa/supervivientes.
- Temporizador, eliminación, fase final, clasificación, ganador y resultados.
- Reinicio sin arrastrar estado; vuelta al menú.
- LOD de simulación jerárquica.

## 7. Funcionalidades parciales

- **Mundo procedural**: la geometría reutiliza los 10 sectores existentes; lo
  procedural por semilla es el contenido (recursos, contaminación, territorios,
  aparición, clima, hora). No se genera malla urbana nueva.
- **Edificios explorables**: se recorren los sectores y algunas ruinas, pero las
  casas del Residential son en gran parte volúmenes sólidos con fachada.
- **Mutantes**: comportamiento completo, pero sin modelo de mutante propio
  (usan el GLB humanoide escalado) y sin sistema de hambre propio.
- **Armas de supervivencia**: existen inventario, munición y modificaciones, pero
  el jugador dispara con el `WeaponSystem` FPS de la campaña; las armas-artefacto
  no sustituyen al arsenal FPS.
- **Multijugador**: solo interfaces y estados serializables; no hay red.
- **Clima**: afecta a la simulación (visibilidad, temperatura, niebla) pero no
  hay partículas de lluvia.

## 8. Funcionalidades pendientes

- Servidor autoritativo y sincronización multijugador real.
- Modelos específicos de mutante y de NPC aliado.
- Guardado persistente de partida.
- Interiores de edificios dedicados (hospital, cuartel).
- UI completa de comercio (hoy intercambio automático con T).
- Ecosistema mutante ampliado (hambre, crecimiento, jerarquía profunda).
- Incendios y eventos ambientales.

## 9. Pruebas ejecutadas y resultados reales

Ejecutadas con Godot 4.8 (headless, `--fixed-fps 60`):

| Suite | Resultado |
|---|---|
| `test_etapa_08` | 101/101 |
| `test_camera_360` | 25/25 |
| `test_etapa_10` | 79/79 |
| `test_etapa_11` | 53/53 |
| `test_etapa_12` | 42/42 |
| `test_etapa_13` | 44/44 |
| `test_etapa_14` | 76/76 |
| `test_etapa_15` | 54/54 |
| **`test_etapa_16` (nueva)** | **80/80** |
| **Total** | **554 pruebas, 0 fallos** |

`test_etapa_16` cubre los 20 puntos pedidos: generación, semilla, 10
supervivientes, 9 NPC, inventarios independientes, consumo, necesidades,
recogida, transferencia y robo, fabricación, modificaciones, daño/muerte,
eliminación, temporizador, puntuación, victoria, percepción/persecución mutante,
cambios ambientales, reinicio y cambio de escena.

**Partida completa** (`tools/full_match_etapa16.gd`, 45 min): terminó en
`RESULTADOS` tras 1 674 s simulados (27,9 min; quedó un único superviviente),
en 5,6 s reales, semilla `4066407596`, 145 eventos de puntuación, ganador
`Jugador` con 270 puntos (supervivencia). **OK.**

**Pruebas visuales**: sí se ejecutaron capturando frames renderizados reales y
revisándolos (§12). Lo que se verificó: menú, partida en primera persona con
HUD, NPC y mutante en escena, inventario, fabricación y resultados.

## 10. Errores encontrados y soluciones

| Error | Solución |
|---|---|
| `match` usado como nombre de variable (palabra reservada) | Renombrado a `game` / `match_ref`. |
| Errores de inferencia de tipos (`:=` sobre valores dinámicos) | Tipos explícitos (`String`, `SurvivorData`, `PhysicsDirectSpaceState3D`…). |
| Todos los recursos rechazados en la validación | La cápsula de prueba se centraba bajo el suelo; ahora se centra a 0,95 m. |
| Línea de visión siempre bloqueada contra el propio objetivo | `_can_see()` acepta el impacto si es la entidad objetivo. |
| Mutantes que no detectaban en prueba | La prueba forzaba el mutante de espaldas por la patrulla; se hace percepción determinista orientada. |
| `_place_player_at_spawn` diferido tras liberar la partida | Se revalida el jugador después de los `await`. |
| Fuga de nodos en caché estática de modelos | `clear_caches()` libera los nodos y se llama al cerrar el mundo o el modo. |
| Puntos de aparición entre edificios / en zona yerma | Aparición sobre la calle del sector y jugador en una de las tres primeras zonas. |

## 11. Benchmark del hardware disponible

Medido en equipo real con **AMD Radeon R7 M440**, 1280×720, GL Compatibility,
vsync desactivado (`tools/benchmark_etapa16.gd`):

| Medida | Resultado |
|---|---|
| FPS medios (300 frames) | **55,5 FPS** (18,02 ms) |
| Peor frame | **203,7 ms** (pico por carga perezosa de sector/compilación) |
| Arranque de partida | 1 525 ms |
| Memoria estática | 105 MB |
| Objetos en escena | 3 344 |
| Supervivientes vivos / NPC cerca-media | 10 / 2 |
| Mutantes activos / recursos activos | 4 / 36 |
| Entidades animadas aprox. / decisiones IA/s | 6 / 14 |

**No es una garantía de 30 FPS constantes**: la media supera el objetivo, pero el
peor frame demuestra tirones al cargar sector. Hace falta una sola pasada; la
varianza del equipo es alta y así se documenta.

## 12. Evidencias visuales

En `docs/capturas/etapa16/` (revisadas como imagen):

| Captura | Contenido observado |
|---|---|
| `01_menu.jpg` | Menú con título, selector 30/45/60 y botón de inicio. |
| `02_partida.jpg` | Primera persona en la carretera, HUD completo, recurso visible. |
| `03_personajes.jpg` | NPC y mutante en escena + aviso de peligro. |
| `04_inventario.jpg` | Panel de inventario con peso, categorías y origen. |
| `05_fabricacion.jpg` | Recetas con materiales y estado (faltan). |
| `06_resultados.jpg` | Clasificación de los diez con puntuación y desglose. |

## 13. Limitaciones conocidas

- Un solo modelo humanoide verificado (Gobkit Rifleman CC0) para NPC, mutantes y
  cuerpo del jugador; los mutantes se distinguen por escala, no por malla propia.
- El mundo reutiliza la geometría de 10 sectores; la variedad por semilla es de
  contenido, no de trazado urbano.
- El arsenal FPS del jugador y el inventario de supervivencia son sistemas
  paralelos; las modificaciones de armas afectan a los artefactos del inventario.
- La simulación lejana de NPC es aproximada (sin física ni colisiones).
- Sin partículas de lluvia; el clima es funcional.
- Sin guardado persistente.
- Sin multijugador online.

## 14. Riesgos técnicos

- **Tirones** al construir sectores (peor frame de ~200 ms). Mitigación futura:
  precarga escalonada o reparto de la construcción en varios frames.
- **Memoria y CPU** con 9 NPC GLB + hasta 8 mutantes + 10 sectores en equipos de
  4 GB. El LOD jerárquico lo limita, pero debe vigilarse.
- Navegación sin navmesh: los waypoints por sectores pueden requerir desatasco
  en zonas con edificios; el NPC ya incluye un desvío lateral.
- Dependencia del único GLB verificado.

## 15. Instrucciones para ejecutar el nuevo modo

1. Abrir `project.godot` con Godot 4.8.
2. **F5**: campaña. Dentro, **F9** abre la supervivencia.
   O directamente **F6** sobre `scenes/survival.tscn`.
3. Elegir duración (30/45/60) → **INICIAR PARTIDA**.
4. Controles: WASD/ratón, clic disparar, E recoger, Z beber, X comer, C curar,
   V medicina, I inventario, K fabricar, T interactuar, Esc liberar ratón.
5. Pruebas: `Godot --headless --path . --fixed-fps 60 --script res://tests/test_etapa_16.gd`
6. Herramientas: `tools/capture_etapa16.gd` (capturas), `tools/benchmark_etapa16.gd`
   (rendimiento), `tools/full_match_etapa16.gd` (partida completa simulada).

## 16. Recomendaciones para la Fase 17

1. **Streaming sin tirones**: construir sectores en varios frames o precargar la
   zona de la partida antes de empezar.
2. **Modelos propios** de mutante y de NPC aliado; variantes de uniforme.
3. **Interiores reales** para hospital, cuartel y almacenes (habitaciones,
   puertas, contenedores cerrados).
4. **Guardado** de partida y ajustes de duración.
5. **Multijugador autoritativo** sobre los estados ya serializables
   (`to_state/from_state` de inventario, necesidades, puntuación y entorno):
   servidor autoritativo, replicación, validación de acciones, latencia y
   anti-trampas.
6. **UI de comercio** y de modificaciones de armas.
7. **Ecosistema mutante** con hambre, crecimiento y jerarquías profundas.
8. Medir de nuevo en el hardware objetivo y optimizar las mallas animadas
   (LOD de malla, no solo de animación).

## 17. Commit y rama utilizados

Rama: `feature/etapa-16-postapocalyptic-survival` (no fusionada en `main`).

| SHA | Contenido |
|---|---|
| `f40d6b2` | Base: datos, inventario, necesidades y relaciones |
| `22ae214` | Mundo procedural con semilla, navegación, entorno y clima |
| `0d76bac` | IA de supervivientes, mutantes y simulación jerárquica |
| `8ad4477` | Fabricación, modificaciones, puntuación y orquestador |
| `c4f585d` | HUD, escena del modo y entrada desde la campaña |
| `3470154` | Suite completa y herramientas de evidencia |
| (este informe) | Documentación, README y capturas |

Pull Request hacia `main` (sin fusionar), al subir la rama:
`https://github.com/horebazo961/Juego/pull/new/feature/etapa-16-postapocalyptic-survival`

El equipo no tiene la CLI `gh`, así que la PR se abre desde esa URL.
