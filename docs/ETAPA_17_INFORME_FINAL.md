# ETAPA 17 — INFORME FINAL
## Mundo abierto de supervivencia, IA autónoma y audio interactivo

- **Rama:** `feature/etapa-17-open-world-survival`
- **Commit de referencia (base):** `de829c7` (main, fin de la Etapa 16)
- **Motor:** Godot 4.8-stable, renderizador **GL Compatibility**, ventana 1280×720
- **Hardware de referencia:** AMD Radeon R7 M440, Intel HD Graphics 620, 4 GB RAM, SSD
- **Ejecución:** entrada principal `res://scenes/survival.tscn` → **SUPERVIVENCIA — MUNDO ABIERTO**

---

## 1. Estado inicial del repositorio (auditoría)

Antes de modificar nada se inspeccionó el proyecto completo y se ejecutaron las suites existentes.

**Estado real comprobado**

- Godot 4.8-stable (`config/features = ("4.8", "GL Compatibility")`), no una versión supuesta.
- Etapa 16 completa y jugable: partida de supervivencia con 10 supervivientes, IA básica, mutantes,
  entorno/clima, inventario, fabricación, modificaciones de armas, puntuación y resultados.
- Regresión inicial: **556 pruebas, 0 fallos** (08: 101, cámara: 25, 10: 79, 11: 53, 12: 42,
  13: 44, 14: 76, 15: 54, 16: 82).
- `main` en `de829c7`; la campaña WWII clásica se conserva en la rama `legacy-wwii-campaign` (`c230904`).

**Sistemas reutilizables**

| Sistema | Archivo | Uso en la Etapa 17 |
|---|---|---|
| Jugador FPS, cámara 360°, movimiento | `scripts/player.gd` | Base del jugador de supervivencia |
| Armas, dispersión, retroceso, recarga | `scripts/weapons/weapon_system.gd` | Combate; se añadió perfil interior/exterior |
| Sectores y carga por streaming | `scripts/world/sector_manager.gd`, `sector_config.gd` | Geometría del mundo abierto (10 zonas) |
| Configuración de zonas de supervivencia | `scripts/survival/survival_config.gd` | Etiquetas, tipo, contaminación y densidad de mutantes |
| Partida, estados, puntuación | `scripts/survival/match_manager.gd`, `scoring_system.gd` | Orquestación y condiciones de victoria |
| Necesidades, inventario, relaciones | `scripts/survival/survival_needs.gd`, `inventory_component.gd`, `relationship_system.gd` | Supervivencia de jugador y NPC |
| NPC y mutantes | `survivor_npc.gd`, `mutant_entity.gd` | IA autónoma y ecología |
| Entorno/clima/ciclo día-noche | `environment_manager.gd` | Clima dinámico |
| Audio procedural | `scripts/audio/sfx.gd` | Base del audio interactivo (sin assets externos) |
| Personajes GLB | `scripts/character/` | Cuerpo del jugador y NPC (un solo GLB verificado) |

**Sistemas incompletos o ausentes detectados**

1. El loot era genérico por sector: no había tablas contextuales por edificio (hospital, armería, gasolinera…).
2. No existía un sistema acústico compartido: los NPCs no «oían» disparos ni ruidos del jugador u otros NPCs.
3. El audio ambiental era una sola capa de guerra; no había capas por zona/clima/hora/interior.
4. Los pasos eran un único sonido: no había material de suelo.
5. No había menú de pausa con estado de los NPCs, ni puntuación en el HUD, ni título de victoria/derrota.
6. La IA no tenía reacción a sonidos (investigar/esconderse/huir/aprovechar), ni cobertura, ni alianzas.
7. Los disparos en interiores sonaban igual que al aire libre.

**Errores encontrados**

- Ninguna suite fallaba al empezar.
- Debilidad real: el contador de decisiones de IA no era medible; se añadió
  `NPCDecisionSystem.evaluations` para poder auditar y medir sin inventar cifras.

**Riesgos técnicos identificados**

- Hardware modesto: la IA y el audio deben actualizarse de forma escalonada, no todos por frame.
- Pruebas que dependen de ventana, ratón o teclado no se pueden declarar superadas en headless.
- Reutilizar la geometría WWII sin duplicar el mundo evita romper la campaña, pero los nombres de
  sector viejos siguen existiendo en `SectorConfig` (la supervivencia usa sus propias etiquetas).

**Orden de implementación seguido:** auditoría → loot contextual → audio (disparos, pasos,
capas) → sistema acústico → reacción de IA (percepción, decisión, cobertura) → alianzas →
pausa/HUD → pruebas → benchmark y capturas → partida completa → informe.

---

## 2. Estado final

El modo **SUPERVIVENCIA — MUNDO ABIERTO** es jugable y verificable:

- Mundo generado por semilla con 10 zonas, **28 puntos de interés contextuales** y recursos
  repartidos por tablas de loot propias de cada POI.
- **10 supervivientes** (1 jugador + 9 NPC) con hambre, sed, fatiga, salud, miedo, estrés,
  inventario con peso y memoria.
- **IA autónoma**: percepción visual con línea de visión, percepción acústica aproximada,
  Utility AI para elegir objetivo, FSM para ejecutarlo, cobertura real, huida, alianzas y
  reacciones distintas al mismo ruido según personalidad y estado.
- **Mutantes** territoriales que reaccionan a ruidos y atacan tanto al jugador como a los NPCs.
- **Audio interactivo** con capas ambientales por zona/clima/hora/interior, identidad sonora
  por arma, disparos interior ≠ exterior, truenos y pasos según material del suelo.
- **Pausa** (Esc) con el estado de todos los NPCs, marcador de puntos y pantalla de
  resultados con título VICTORIA / SUPERVIVISTE / DERROTA.
- La **campaña clásica** sigue disponible desde el menú (`CAMPAÑA WWII (MODO CLÁSICO)`) y en
  `legacy-wwii-campaign`.

---

## 3. Archivos creados

| Archivo | Contenido |
|---|---|
| `scripts/survival/acoustic_event_system.gd` | Eventos acústicos compartidos: tipo, posición, intensidad, radio, tiempo, fuente y características; audibilidad con oclusión, lluvia y noche |
| `scripts/audio/audio_manager.gd` | Capas ambientales dinámicas, truenos, voces 3D con límite, material de suelo, interior/exterior |
| `tests/test_etapa_17.gd` | Suite de la etapa: unitarias, integración, escena y recorridos de victoria |
| `tools/benchmark_etapa17.gd` | Benchmark reproducible con ventana real |
| `tools/capture_etapa17.gd` | Captura de frames reales de las mecánicas |
| `tools/full_match_etapa17.gd` | Partida completa de 45 min en simulación acelerada |
| `docs/ETAPA_17_INFORME_FINAL.md` | Este informe |

## 4. Archivos modificados

- `scripts/audio/sfx.gd` — disparos por capas con variante interior, pasos por material,
  capas ambientales (viento, lluvia, bosque, ciudad, interior, trueno) con bucle sin corte.
- `scripts/weapons/weapon_system.gd` — perfil acústico `indoor` aplicado al disparo.
- `scripts/player.gd` — `mute_footsteps` para que el modo supervivencia genere los pasos.
- `scripts/survival/survival_player.gd` — pasos por material, ajuste interior/exterior,
  eventos acústicos de los disparos del jugador.
- `scripts/survival/survivor_npc.gd` — `perceive_sound` con incertidumbre, memoria del ruido,
  cobertura, acciones de investigar/huir/esconderse/aprovechar, ayuda y alianza/ruptura.
- `scripts/survival/npc_decision.gd` — utilidades de reacción a sonidos, alianzas y contador
  de evaluaciones.
- `scripts/survival/survivor_data.gd` — `risk_tolerance`, `ally_id`, `aggressor_id`.
- `scripts/survival/survivor_manager.gd` — registro de NPCs como oyentes del sistema acústico.
- `scripts/survival/match_manager.gd` — ciclo de vida, tick y reinicio de acústica y audio.
- `scripts/survival/mutant_entity.gd` — rugido como evento acústico.
- `scripts/survival/world_generator.gd` — tablas de POI por tipo de zona y loot contextual.
- `scripts/survival/survival_item_db.gd` — bidón de combustible, cinta americana, chubasquero, botas.
- `scripts/survival/survival_hud.gd` — pausa, marcador, título de resultados y manejo de Esc.
- `scripts/survival/survival_world.gd` — flujo de pausa/reanudar/reiniciar/menú.
- `tests/test_etapa_16.gd` — contexto falso con `acoustics = null` para seguir probando en aislado.
- `README.md` — estado, suite nueva y tabla de pruebas.

---

## 5. Arquitectura

```
survival.tscn (SurvivalWorld)
├── SurvivalMatch                      # reglas de partida, estados, tiempo, puntuación
│   ├── WorldGenerator                 # contenido por semilla + POIs + loot contextual
│   ├── SectorManager                  # geometría de los 10 sectores (reutilizada)
│   ├── SurvivalNav                    # grafo de sectores y waypoints
│   ├── LootRegistry                   # recursos activos por proximidad
│   ├── AcousticEventSystem            # eventos de sonido compartidos audio ↔ IA
│   ├── AudioManager                   # capas ambientales + voces 3D
│   ├── SurvivalPlayerLink             # necesidades/inventario del jugador ↔ player.gd
│   ├── SurvivorManager                # 10 supervivientes + simulación jerárquica
│   │   └── SurvivorNPC × 9            # percepción, memoria, FSM, relaciones
│   ├── MutantManager                  # territorios, manadas, percepción
│   ├── EnvironmentManager             # clima, día/noche, contaminación
│   └── ScoringSystem                  # eventos auditables y clasificación
└── SurvivalHUD                        # HUD, menú, inventario, fabricación, pausa, resultados
```

Regla de dependencias: el mundo y las entidades **no** conocen la interfaz; el HUD observa la
partida. Los sistemas se comunican con señales y con el contexto de partida
(`match_manager`), sin acoplar las decisiones al jugador: los NPCs deciden con lo que perciben.

---

## 6. Sistemas implementados

1. **Generación de mundo reproducible** por semilla (`seed` guardada; misma semilla → mismo
   layout). Valida posiciones contra colisiones y reparte POIs por tipo de zona.
2. **Loot contextual**: cada POI usa su tabla (hospital → medicinas; armería → armas/munición;
   gasolinera → combustible; viviendas → comida/agua/ropa; taller → componentes de arma…).
3. **Diez supervivientes** con identidad, personalidad, memoria, relaciones, inventario,
   necesidades y estado emocional.
4. **IA autónoma**: percepción visual (FOV + LOS), acústica con incertidumbre, memoria,
   Utility AI + FSM, evaluaciones escalonadas por distancia, riesgo calculado.
5. **Relaciones dinámicas**: agresiones, ayuda médica, intercambio, alianza temporal y ruptura,
   con memoria del agresor.
6. **Ecología de mutantes**: territorios, percepción, reacción a ruido, grupos, ataque a
   cualquiera de los dos bandos (jugador o NPC).
7. **Inventario, crafting, modificaciones de arma** (heredados y ampliados con los recursos nuevos).
8. **Audio interactivo**: capas por zona/clima/hora/interior, truenos, disparos con identidad,
   interior/exterior, pasos por material y voces 3D limitadas.
9. **Sistema acústico compartido**: un mismo evento lo perciben audio e IA según distancia,
   oclusión y condiciones.
10. **Clima y ciclo día/noche** con efectos sobre jugador, NPC y mutantes.
11. **Condiciones de victoria**: un único ganador; con 2 o menos vivos se activa la fase final;
    al agotarse el tiempo con más de dos, clasificación por puntuación.
12. **HUD y menús**: salud, hambre, sed, fatiga, temperatura, arma, munición, peso, sector,
    POI más cercano con distancia, clima, supervivientes restantes, tiempo, puntos,
    inventario, fabricación, pausa y resultados.

### Fórmula de puntuación (documentada)

Pesos en `SurvivalConfig.SCORE_WEIGHTS`, cada punto nace de un evento auditado:

| Evento | Puntos |
|---|---|
| `survive_minute` (por minuto vivo) | 10 |
| `loot_map` (por unidad saqueada del mapa) | 2 |
| `loot_survivor` (por unidad obtenida de otro superviviente) | 6 |
| `rob` (robo) | 12 |
| `combat_win` (ganar un enfrentamiento) | 18 |
| `kill` (eliminar a otro superviviente) | 35 |
| `explore` | 5 |
| `craft` | 4 |
| `trade` | 2 |

Una transferencia entre inventarios no genera puntos por sí misma: sólo el combate/robo se
registra una vez, y `pair_event_exists` evita puntuar intercambios circulares entre la misma
pareja. `ScoringSystem.rank()` ordena por total y, en empate, por tiempo sobrevivido.

---

## 7. Sistemas pendientes (honestos)

| Pendiente | Causa / dependencia |
|---|---|
| Multijugador en red | Fuera de alcance de la fase; los sistemas separan estado, entidades y eventos pensando en ello, pero no hay networking |
| Guardado/carga de partida desde menú | Existe serialización (`to_state`/`from_state`) de inventario, necesidades, entorno y acústica; falta una ranura de guardado y su UI |
| Animales/ecología no mutante | No hay modelos ni sistema de fauna; depende de assets licenciados |
| Incendios y edificios inestables | Sólo zonas contaminadas y clima; faltan esos sistemas de entorno |
| Interiores reales | La geometría es de exteriores del sector; el «interior» se detecta por rayo de techo |
| Modelos diferenciados de mutante/aliado | Sólo se ha verificado un GLB humanoide (Gobkit Rifleman CC0); los mutantes se diferencian por escala |
| Comercio completo con UI | La relación de intercambio existe; no hay mercado con pantalla propia |
| Reproducción de vídeo de la partida | Se entregan capturas PNG reales; no hay herramienta de grabación de vídeo en el entorno |

---

## 8. Problemas encontrados y soluciones

| Problema | Solución |
|---|---|
| `sfx.gd` quedó con UTF-8 inválido al añadir código por consola | Se revirtió y se reaplicó con la herramienta de edición, que escribe UTF-8 correcto |
| `ctx.acoustics` no existía en el contexto falso de la suite 16 | La suite usa `acoustics = null` y el manager consulta con `ctx.get()` |
| `get_tree()` no existe dentro de un `SceneTree` | La prueba de pausa usa la propiedad `paused` del propio árbol |
| Inferencia de tipos en variables locales (`dist`, `zone_id`, `raining`…) | Tipos explícitos (`var dist: float = …`) |
| Ruidos percibidos: había que demostrar que no son posición exacta | La incertidumbre depende de la audibilidad; la prueba comprueba que sólo es exacta a corta distancia |
| Pausa con el árbol detenido | El HUD usa `PROCESS_MODE_ALWAYS` y el cierre de pausa se gestiona desde él |

---

## 9. Resultados de pruebas

**Suite de la etapa** (`tests/test_etapa_17.gd`): **79/79 pasadas, 0 fallidas**.

Cubre, con resultados observables y no sólo «la función existe»:

- **Unitarias:** mundo (reproducibilidad, 10 zonas, recursos dentro de su sector, POIs),
  loot contextual (hospital sin munición de fusil, armería con armas/munición/protección,
  gasolinera con combustible), navegación BFS, relaciones (agresión, ayuda, intercambio),
  necesidades (hambre/sed/frío/hemorragia), inventario con peso y origen auditado,
  audio (pasos distintos por material, capas distintas, bucle vs trueno, interior ≠ exterior,
  caché), acústica pura (radio, distancia, muro con oclusión, caducidad) y serialización.
- **Integración (partida real):** 10 supervivientes, 9 NPC, acústica y 5 capas de audio,
  voz 3D, material de suelo, disparo espacializado, **percepción acústica** de un NPC,
  **posición aproximada y no exacta**, reacciones distintas (curioso investiga, herido y
  miedoso huye/esconde, codicioso aprovecha), **percepción visual** a 5 m con LOS, combate
  NPC↔mutante en ambos sentidos, alianza y ruptura, y rendimiento.
- **Victoria/derrota:** tiempo agotado con 10 vivos → resultados de los 10; dos vivos →
  fase final → al morir uno, resultados; un único superviviente → victoria inmediata.
- **Escena:** `survival.tscn` es la escena principal, el menú conecta con la campaña,
  arranque desde el menú, Esc abre pausa, reanudar la cierra, resultados con título y la
  campaña clásica sigue cargando.

**Regresión completa: 635 pruebas, 0 fallos.**

| Suite | Pruebas |
|---|---|
| `test_etapa_08.gd` | 101 |
| `test_camera_360.gd` | 25 |
| `test_etapa_10.gd` | 79 |
| `test_etapa_11.gd` | 53 |
| `test_etapa_12.gd` | 42 |
| `test_etapa_13.gd` | 44 |
| `test_etapa_14.gd` | 76 |
| `test_etapa_15.gd` | 54 |
| `test_etapa_16.gd` | 82 |
| `test_etapa_17.gd` | 79 |
| **Total** | **635** |

**Pendientes de validación manual** (dependen de ventana, ratón o teclado): capturar sensaciones
de apuntado y ratón, la comodidad de la pausa con Esc en una sesión real y la valoración
subjetiva del audio. Las pruebas automáticas no las declaran superadas.

---

## 10. Evidencia de ejecución

- **Capturas reales** (renderizadas con ventana, revisadas): menú, mundo abierto,
  supervivientes y mutante, inventario, fabricación, pausa y resultados, en
  `user://capturas_etapa17/` (más las versiones entregadas junto al informe).
- **Partida completa** (`tools/full_match_etapa17.gd`):
  - Tiempo simulado: **2.656 s (44,3 min)** en 8,9 s reales.
  - Estado final: **RESULTADOS**. Semilla: `2830145852`.
  - Supervivientes vivos: **3/10**; mutantes activos 8; recursos activos 22; POIs 28.
  - Ganador: **Jugador, 440 pts**. Desglose `{ "survive_minute": 440.0 }`.
  - **Limitación registrada:** en la simulación acelerada (un frame de física por segundo
    simulado, sin entrada del jugador) las decisiones de IA son escasas y tres supervivientes
    empatan por puntos de supervivencia; el desempate por tiempo sobrevivido deja el orden de
    la lista. La densidad real de IA se mide en la prueba de integración y el benchmark. Un
    desempate adicional por méritos (eliminaciones/saqueo) es una mejora pendiente.
- `RESULTADO: OK`.

---

## 11. Rendimiento medido

Benchmark real con ventana (`tools/benchmark_etapa17.gd`), GPU **AMD Radeon R7 M440**,
1280×720, GL Compatibility, 240 frames por medición:

| Momento | FPS medio | ms medio | Peor frame | Voces audio | IA dec/s | Memoria |
|---|---|---|---|---|---|---|
| Arranque de partida | — | — | — | — | — | 2.028 ms de carga |
| Inicio | **39,6** | 25,22 | 85,65 | 0 | 5,0 | 144,5 MB |
| Tras 15 s | **44,8** | 22,30 | 31,60 | 0 | 4,7 | 144,4 MB |

Conclusión medida: se superan los **30 FPS** objetivo de diseño en esta máquina, sin llegar a
60. La simulación de la partida en la suite de integración consume **2,17 ms/frame** con
10 supervivientes, 2 mutantes y 57 recursos. No se afirma más de lo medido.

---

## 12. Audio y licencias

- Todo el audio es **síntesis procedural original** (`scripts/audio/sfx.gd`): no se descargaron
  ni se incrustaron sonidos de terceros, así que no hay licencias externas que atribuir.
- Capas: viento, lluvia, bosque, ciudad, interior y trueno; disparos con transitorio, cuerpo,
  mecánica y cola (variante interior); pasos según material (hormigón, tierra, hierba, metal,
  madera, agua).
- La calidad es evaluable pero subjetiva: las pruebas comprueban que son distintos, reales
  (muestras no vacías), que el ambiente hace bucle y el trueno no, y que interior ≠ exterior.
  No se afirma «profesional» por el mero hecho de existir.

---

## 13. Instrucciones para ejecutar

```text
# Jugar (entrada principal: supervivencia)
Godot_v4.8-stable_win64.exe --path .

# Campaña clásica: desde el menú -> CAMPAÑA WWII (MODO CLÁSICO)

# Suite de la etapa
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_17.gd

# Benchmark real (con ventana)
Godot_v4.8-stable_win64_console.exe --path . --script res://tools/benchmark_etapa17.gd

# Capturas reales
Godot_v4.8-stable_win64_console.exe --path . --script res://tools/capture_etapa17.gd

# Partida completa acelerada
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tools/full_match_etapa17.gd
```

Controles de supervivencia: WASD mover, ratón mirar, clic disparar, R recargar, E recoger,
Z beber, X comer, C curar, V medicina, I inventario, K fabricar, T interactuar, Esc pausa.

---

## 14. Limitaciones conocidas

- La geometría del mundo son los 10 sectores existentes; lo procedural por semilla es el
  contenido (POIs, loot, contaminación, territorios, apariciones, clima y hora).
- Los interiores se detectan por rayo vertical: no hay edificios con interior navegable propio.
- Un solo GLB humanoide verificado: mutantes y aliados comparten malla y se diferencian por escala.
- La carga perezosa de sectores puede producir tirones puntuales (peor frame de 85 ms medido).
- No hay multijugador, ni guardado desde menú, ni fauna, ni incendios/edificios inestables.
- En empates exactos de puntuación, el desempate termina en el orden de la lista.

## 15. Próxima fase recomendada

1. Optimizar la carga de sectores (precarga asíncrona) para eliminar los peores frames.
2. Ranura de guardado/carga con la serialización ya existente.
3. Desempate de puntuación por eliminaciones y saqueo documentado.
4. Más variedad de modelos (mutante, aliado) con assets licenciados verificados.
5. Networking opcional sobre el estado separado (mundo/entidades/eventos/reglas).
