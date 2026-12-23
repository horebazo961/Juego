# ETAPA 20 — INFORME FINAL
## Experiencia de supervivencia estilo DayZ

- **Rama:** `feature/etapa-20-dayz-survival-experience`
- **Motor:** Godot 4.8-stable · GL Compatibility · 1280×720
- **Modelado:** Blender 4.5.18 LTS (portable)
- **Base:** Etapa 19 (`fe703b6`)
- **Hardware de referencia:** AMD Radeon R7 M440, Intel HD 620, 4 GB RAM

> **Nota de honestidad:** se ha mejorado de forma verificable el combate desarmado,
> el arranque sin armas, el loot contextual, el inventario interactivo y el arma de
> referencia. **No** se han producido personajes humanoides profesionales nuevos:
> eso queda en PARCIAL con su causa documentada (§4).

---

## 1. Archivos nuevos

| Archivo | Contenido |
|---|---|
| `scripts/survival/melee_combat.gd` | Combate cuerpo a cuerpo puro: rápido/fuerte, bloqueo, esquiva, aturdimiento, stamina |
| `tests/test_etapa_20.gd` | Suite de la etapa (41 pruebas) |
| `tools/capture_etapa20.gd` | Capturas reales del arma animada y del inventario con módulos |
| `docs/ETAPA_20_INFORME_FINAL.md` | Este informe |

## 2. Archivos modificados

| Archivo | Cambio |
|---|---|
| `scripts/survival/survivor_manager.gd` | Los NPC ya no empiezan con armas, munición ni arma equipada |
| `scripts/survival/survivor_data.gd` | Componente `melee` por superviviente |
| `scripts/survival/survivor_npc.gd` | Ataque desarmado real con alcance, stamina y bloqueo del objetivo |
| `scripts/survival/survival_player.gd` | Golpe rápido/fuerte, bloqueo, E para el inventario |
| `scripts/player.gd` | Entrada de melee sin arma (clic izquierdo, F fuerte, clic derecho bloqueo) y E |
| `scripts/survival/world_generator.gd` | Loot ponderado por categoría (armas raras) |
| `scripts/survival/match_manager.gd` | `remove_mod_for_player()` (retirar módulos) |
| `scripts/survival/survival_world.gd` | Ratón liberado con el panel abierto y recapturado al cerrar |
| `scripts/survival/loot_registry.gd` | Corregido: un recogible liberado ya no se castea (error de objeto liberado) |
| `assets/weapons/survivor_rifle.glb` + `source/` | Arma de referencia con UV, cargador separado y 3 animaciones |
| `tools/blender/build_weapons.py` | Pipeline del arma (piezas, UV, acciones NLA, exportación) |

## 3. Sistemas completados (verificados)

### Fase 1 — Supervivientes desarmados
- Jugador: inventario vacío y sistema FPS desarmado (tests 19 y 20).
- **Los nueve NPC humanos**: sin armas de fuego, blancas ni munición al empezar
  (probado recorriendo todos los inventarios de la partida).
- Mutantes: conservan sus ataques naturales.

### Fase 2 — Combate cuerpo a cuerpo
- `MeleeCombat`: golpe rápido (7 daño, 6 stamina) y fuerte (16 daño, 16 stamina),
  con alcance (1,9/2,2 m), duración, **ventana de impacto**, aturdimiento,
  bloqueo (−65 % daño), esquiva y recuperación de stamina.
- El jugador ataca con clic izquierdo (rápido), F (fuerte) y bloquea con clic
  derecho cuando no tiene arma.
- Los NPC desarmados atacan con stamina y alcance reales; si fallan por
  distancia, no hacen daño.
- Probado: fuera de alcance no hay daño; dentro sí; el NPC sigue desarmado.

### Fase 3 — Loot distribuido
- Tablas contextuales por POI (hospital, farmacia, viviendas, armería,
  barracones, taller, almacén…) ya existentes y ahora con **ponderación de
  rareza**: armas 0,35, munición 0,60 frente a comida/agua/material 1,00.
- Probado: hospital y viviendas no sueltan armas; la armería sí; las armas pesan
  menos que la comida en el sorteo.
- Recogida sin duplicados (el recogible deja de estar disponible).

### Fase 4 — Inventario interactivo con E
- E abre/cierra el panel en la escena real (probado con evento de tecla).
- Botones por objeto (usar, equipar, recargar, módulo, soltar, info), módulos
  instalados con botón QUITAR, objetos cercanos con RECOGER y fabricación.
- El ratón se libera al abrir y se recaptura al cerrar; el jugador recupera el
  control (comprobado en partida; la captura de ratón física se verifica a mano
  porque headless no tiene ratón).

### Fase 5 — Equipamiento modular
- Instalación y **retirada** de accesorios con compatibilidad por ranura y
  efectos reales en estadísticas; el accesorio retirado vuelve al inventario.

### Fase 7 — Arma profesional de referencia (parcialmente)
- `survivor_rifle.glb`: piezas diferenciadas (cañón, receptor, culata, mira,
  correa, cargador separado), **UV reales**, 5 materiales PBR y **3 animaciones**
  exportadas y verificadas en Godot: `Recarga`, `Disparo`, `Inspeccion`.
- Fuente `.blend` editable en `assets/weapons/source/`.

## 4. Sistemas parciales

### Fase 6 — Renovación profesional de personajes 3D (PARCIAL)
- Existen **15 variantes** (jugador, 11 supervivientes/militares, 3 mutantes)
  con equipo, proporciones y materiales distintos, todas con esqueleto y clips
  funcionando.
- **No son modelos profesionales de anatomía humana.** El único activo 3D con
  licencia verificada del proyecto es un modelo CC0 estilizado de 13 huesos
  (sin dedos ni rostro expresivo) y no hay ninguna fuente de modelos AAA
  autorizada disponible; Higgsfield no está disponible. Los mutantes son la
  base deformada con geometría propia (garras, espinas, lesiones), no esculturas
  nuevas. Ver §8.

### Fase 8 — Presentación visual (PARCIAL)
- Se ha mejorado el arma (UV, materiales, animaciones) y la interfaz (módulos,
  botones contextuales). **No** se ha rehacido iluminación, vegetación, edificios
  ni audio del mundo. GL Compatibility se mantiene.

### Fase 9 — Preparación multijugador
- `NetworkContract` (Etapa 19) sigue separando estado y representación, con
  autoridad de servidor documentada para inventario, loot, daño, munición,
  infección, transformación y estado de NPC. **No hay multijugador implementado.**

## 5. Problemas encontrados

- Los NPC se sembraban con arma equipada y munición: contradecía la regla de la Fase 1.
- `LootRegistry.loot_near()` casteaba nodos ya liberados antes de comprobar su
  validez (error en consola al recoger objetos): corregido comprobando primero.
- El `.blend` del arma se borró al intentar importarlo Godot sin Blender
  configurado: las fuentes viven ahora en un directorio con `.gdignore`.
- El arma GLB enganchada al hueso hereda la escala del esqueleto (17,3×): se
  compensa con `base_scale = 1/glb_scale`.
- En headless no se puede verificar la captura física del ratón.

## 6. Pruebas ejecutadas

`tests/test_etapa_20.gd` → **41/41 pasadas**:

| Bloque | Resultado |
|---|---|
| Melee unitario (14 comprobaciones: alcance, bloqueo, esquiva, aturdimiento, stamina) | PASS |
| Loot contextual (hospital/viviendas sin armas, armería con armas, rareza) | PASS |
| Partida real: inicio desarmado de los 10 humanos, loot, melee jugador/NPC, regresión de infección y relaciones, inventario, accesorios, GLB animado, rendimiento | PASS |
| E abre/cierra el inventario en la escena real | PASS |

**Regresión completa:** 754 pruebas en verde en las 12 suites (08.1 a 20);
`test_camera_360` sigue con 24/25 por su microbenchmark de tiempo límite
(50,01–68,24 µs frente a 50 µs), fluctuante con la carga de la CPU y sin relación
con los cambios de esta etapa.

## 7. FPS medidos

Benchmark real con ventana (`tools/benchmark_etapa17.gd`, R7 M440, 720p,
GL Compatibility):

| Ejecución | Inicio | Tras 15 s | Memoria |
|---|---|---|---|
| Etapa 20 (esta) | **59,1 FPS** (16,91 ms) | **59,9 FPS** (16,68 ms) | 109 MB |
| Ejecuciones anteriores | 20,9–37,0 FPS | — | 147–278 MB |

La medición varía mucho entre ejecuciones en este portátil; la de esta etapa es
la mejor registrada y cumple de sobra el objetivo de ~30 FPS, pero no debe
tomarse como garantía constante.

Prueba interna de la suite: 5,20 ms/frame con 10 NPC vivos y 3 mutantes.

## 8. Recursos visuales utilizados

- Base humana: Gobkit Free Character Pack Vol. 4 (`Rifleman.glb`, **CC0 1.0**).
- 15 variantes derivadas con Blender y materiales procedurales.
- Arma de referencia: construida en Blender para este proyecto (materiales PBR
  procedurales, atlas propio del personaje no reutilizado en el arma).
- Sin arte de terceros no licenciado; **Higgsfield no se ha usado** (no está
  disponible).

## 9. Limitaciones

- Los personajes no alcanzan calidad AAA: un solo esqueleto de 13 huesos, una
  sola malla base y estética estilizada.
- Los accesorios del arma no se representan por separado en 3D (solo su efecto).
- Los contenedores saqueables son puntos de loot, no objetos físicos.
- La vista en primera persona dispara con los modelos procedurales de
  `WeaponSystem`; el GLB del arma es la representación del cuerpo/manos.
- Sin multijugador real.

## 10. Siguiente etapa

1. Modelos humanoides originales con manuscrito anatómico completo (requiere una
   fuente de arte con licencia).
2. Contenedores saqueables físicos y persistencia del loot.
3. Accesorios visuales separables en el arma y texturas PBR por arma.
4. Servidor autoritativo real sobre `NetworkContract`.

---

## HECHO
- Todos los supervivientes humanos empiezan desarmados (jugador y 9 NPC).
- Combate cuerpo a cuerpo funcional para jugador y NPC con alcance y ventana de impacto.
- Loot contextual con rareza; hospitales/viviendas sin armas.
- E abre el inventario interactivo con acciones reales; módulos instalables y retirables.
- Arma de referencia con UV, cargador separable y 3 animaciones verificadas.
- 41 pruebas nuevas en verde; 754 en total.

## PENDIENTE
- Personajes humanoides profesionales (anatomía completa) y más armas.
- Contenedores saqueables físicos.
- Iluminación/vegetación/audio del mundo.
- Multijugador real.

## NO VERIFICADO
- Calidad visual subjetiva de los personajes.
- Captura física del ratón al cerrar el panel (solo en ventana real, no headless).
- Estabilidad del FPS entre ejecuciones.
- Hardware mínimo (Intel HD 620).
