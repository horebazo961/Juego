# ETAPA 19 — ARQUITECTURA DE SUPERVIVENCIA AVANZADA

- **Rama:** `feature/etapa-19-survival-multiplayer-foundation`
- **Motor:** Godot 4.8-stable · GL Compatibility
- **Base:** Etapa 18 (`4cd272a`), sobre el modo de supervivencia de la Etapa 17

Este documento describe la arquitectura **real** implementada, no una propuesta.

## 1. Principio

La Etapa 16 ya tenía inventario con peso, relaciones dirigidas, puntuación por
eventos, fabricación y modificación de armas. La Etapa 19 **extiende** esos
sistemas en lugar de duplicarlos:

| Necesidad de la Etapa 19 | Dónde vive |
|---|---|
| Inicio sin recursos | `SurvivorManager.make_player_data()` |
| Estados de relación + causas | `RelationshipSystem` (ampliado) |
| Infección transmisible + cadena | `InfectionSystem` (nuevo) |
| Puntuación de mutantes | `MutantStats` (nuevo) |
| Inventario funcional | `InventoryActions` (nuevo) + `SurvivalHUD` (botones reales) |
| Arma con modelo externo | `WeaponModelDB` + `WeaponVisual` (nuevos) |
| Preparación multijugador | `NetworkContract` (nuevo) |

## 2. Diagrama de componentes

```
                         ┌─────────────────────────────┐
                         │        SurvivalMatch        │  (orquestador, autoridad local)
                         │  estado de la partida 1..7  │
                         └──────────────┬──────────────┘
        ┌───────────────┬───────────────┼────────────────┬─────────────────┐
        ▼               ▼               ▼                ▼                 ▼
 SurvivorManager   MutantManager   RelationshipSystem  InfectionSystem  MutantStats
 (SurvivorData)    (MutantEntity)  (estados + causas)  (etapas/cadena)  (eventos únicos)
        │               │               │                │                 │
        │               └── mordida ────┼────────────────┘                 │
        │                               │  propagación                     │
        ▼                               ▼                                  ▼
 SurvivorData ── needs / inventory ── InventoryComponent ◄── MutantStats.leaderboard()
        │                               │
        ▼                               ▼
 SurvivorNPC / PlayerBody        InventoryActions ──► HUD (botones)
        │                               │
        ▼                               ▼
 CharacterAdapter ── WeaponVisual (GLB)   CraftingSystem / WeaponModSystem
        │
        ▼
 CharacterVariantDB (Etapa 18)

 NetworkContract: define autoridad e interfaces (NO implementa red todavía).
```

Regla de dependencias: los componentes puros (`InfectionSystem`,
`MutantStats`, `InventoryActions`, `NetworkContract`, `WeaponModelDB`) **no**
conocen nodos de escena ni `SurvivalMatch`; solo `SurvivalMatch` los orquesta.

## 3. Infección (`InfectionSystem`)

Etapas: `HEALTHY → EXPOSED → INFECTED → SYMPTOMATIC → TRANSFORMING → MUTANT`.

- Configurable: `infection_chance`, `exposure`, `incubation`, `symptomatic`, `transforming`.
- RNG con semilla (determinista y reproducible).
- Una mordida genera un evento verificable; un agente ya infectado o mutante
  **no** vuelve a infectarse (sin contagio ni puntuación duplicados).
- Tratamiento posible antes de `TRANSFORMING`; desde ahí es irreversible.
- Cada agente guarda `chain` (cadena de contagio), `source` (quién lo infectó) y
  `generation`.
- `propagation` registra `{victim, source, chain, generation, time, event}`.
- Una transformación se emite **una vez** por `(cadena, víctima)`.

En la partida, `SurvivalMatch._tick_infection()` avanza el sistema y
`_on_transformation()` convierte al NPC en un mutante **de la misma cadena**,
que podrá infectar a otros (cadena real NPC → mutante → NPC).

## 4. Relaciones y traición (`RelationshipSystem`)

Cada sentido (A→B) conserva sus valores y añade:

- `RelationState`: `NEUTRAL`, `ALLIED`, `SUSPICIOUS`, `HOSTILE`, `BETRAYED`.
- `betrayed` (bandera) y `reasons` (lista de causas con los valores del momento).
- `adjust_with_reason(from, to, changes, motivo)`: no hay cambios sin causa.
- `record_betrayal` marca la visión de la víctima y registra `"traición"`.

Los estados se **derivan** de los valores (no se asignan al azar) y la IA de los
NPC ya los consume: hostilidad + agresividad → atacar; confianza baja con el
aliado → romper la alianza.

## 5. Mutantes (`MutantStats`)

Eventos únicos con pesos (`WEIGHTS`): mordida 2, infección 10, transformación 25,
conversión 15, primera conversión de una cadena 5. `_conversions["cadena|víctima"]`
garantiza que una víctima no puntúe dos veces aunque la muerdan varios mutantes.
`leaderboard()` es la tabla consultable desde la pausa.

## 6. Inventario (`InventoryActions` + HUD)

`InventoryActions.actions_for()` decide qué botones habilitar y
`perform()` ejecuta la acción sobre `InventoryComponent`:

| Acción | Efecto real |
|---|---|
| `usar` | consume y aplica efectos a `SurvivalNeeds` |
| `equipar` / `desequipar` | cambia `equipped_weapon` |
| `recargar` | consume munición y carga el cargador |
| `modificar` | instala un módulo con `WeaponModSystem` |
| `soltar` | devuelve el objeto al mundo como recogible real |
| `info` | muestra estadísticas del objeto |

El HUD lista el inventario por categorías, los objetos cercanos (con botón
`RECOGER`) y el arma equipada con las balas cargadas.

## 7. Armas (`WeaponModelDB` + `WeaponVisual`)

- La lógica (estadísticas, munición, disparo, módulos) permanece en
  `SurvivalItemDB`, `InventoryComponent`, `WeaponModSystem` y el controlador.
- `WeaponVisual` solo representa: carga el GLB de `WeaponModelDB`, se engancha
  al hueso de la mano (`BoneAttachment3D`) y puede cambiar de modelo con
  `swap_model()` sin tocar la lógica (probado: las estadísticas no cambian).
- Primera arma completa de validación: `assets/weapons/survivor_rifle.glb`
  (576 vértices, 506 caras, 4 materiales PBR), construida con
  `tools/blender/build_weapons.py`; fuente en `assets/weapons/source/`.

## 8. Preparación multijugador (`NetworkContract`)

Modelo **servidor autoritativo** (estilo DayZ), documentado y no implementado:

- Autoritativos: `inventory`, `loot`, `damage`, `ammo`, `infection`,
  `transformation`, `npc_state`.
- Predichos por el cliente: `position`, `animation`.
- Sobre estándar `{kind, state, actor, tick, payload, authority}` con validación
  que **rechaza** comandos de cliente sobre estados autoritativos.
- Canal por estado (`reliable` / `unreliable_ordered`).

**NO hay sincronización online**: no se simula multijugador local como si fuera
online. La capa de red real sustituiría los `Callable`/réplicas del contrato.
