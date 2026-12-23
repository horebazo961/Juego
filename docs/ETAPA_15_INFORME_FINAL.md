# Etapa 15 — Integración de personajes 3D con el sistema de combate

Rama: `feature/etapa-15-character-combat-integration`, creada desde `d0bbefc`
(HEAD verificado de `feature/etapa-14-realistic-characters`). `main` no se ha tocado.

---

## 1. Estado inicial

- Repositorio: `horebazo961/Juego` · Godot 4.8 · GL Compatibility.
- `git status` al empezar: rama de la Etapa 14 sincronizada con su remoto
  (`d0bbefc`), sin cambios versionados pendientes y solo dos archivos sin
  versionar preexistentes (`tests/test_etapa_08_2.gd` y su `.uid`, obsoletos).
- `git fetch origin`: el HEAD local coincidía con `origin/feature/etapa-10-world-ai-audio`
  en la base de la Etapa 14; el último commit de la Etapa 14 es `d0bbefc`.

## 2. Auditoría de la Fase 14

### Activos reales (`assets/models/characters/`)

| Archivo | Esqueleto | Skin | Clips |
|---|---|---|---|
| `Rifleman.glb` | `Skeleton3D`, 13 huesos | `MeshInstance3D` con `Skin` de 13 binds | `Attack`, `Death`, `Hit`, `Idle`, `Run`, `Special`, `Walk` |
| `ReconScout.glb` | `Skeleton3D`, 13 huesos | `Skin` de 13 binds | Los mismos 7 clips |

- Los nombres de hueso están ofuscados (`zpbcev`, `tzrz4t`…), sin convención Mixamo.
- Solo `Rifleman.glb` tiene licencia verificada (Gobkit, CC0 1.0).
  `ReconScout.glb` no tiene licencia verificada de forma independiente y no se usa.
- No hay modelo aliado ni variantes de malla por clase.

### Cómo se instanciaban los personajes

- `enemy.gd` → `CharacterAdapter` (GLB o fallback `HumanoidRig`) → `BoneAttachment3D`
  con un arma low-poly.
- `player.gd` → cámara 360° (`CamPivot → Head → Camera3D → WeaponSystem`) →
  `FirstPersonArms` (mallas geométricas propias).
- El jugador no tenía cuerpo 3D: solo brazos geométricos.

### Incompatibilidades detectadas

1. `FirstPersonArms` construía sus propias manos, pero `WeaponModels` ya genera
   manos enguantadas con muñeca y manga: se veían **manos duplicadas** y una cápsula
   de manga desproporcionada delante de la cámara.
2. El daño era un único valor: `take_damage(amount)` sin información del impacto,
   aunque el raycast del arma ya conocía `hit.position`.
3. El hueso de cabeza tiene su origen a ~0,90 m del suelo (no es la parte alta de
   la malla): no sirve como umbral de zona de impacto.
4. La caché de materiales/modelos de arma creaba un `Node3D` por enemigo sin
   liberarlo al salir del árbol (fuga al cerrar).
5. La animación seguía reproduciéndose con el personaje fuera de pantalla.

## 3. Archivos creados y modificados

### Creados
- `scripts/character/player_body.gd` (+ `.uid`): cuerpo humanoide del jugador.
- `tests/test_etapa_15.gd` (+ `.uid`): 54 pruebas.
- `tools/capture_etapa15.gd` (+ `.uid`): capturas reales del juego.
- `tools/benchmark_etapa15.gd` (+ `.uid`): FPS y ms/frame reales.
- `docs/ETAPA_15_INFORME_FINAL.md` (este informe).
- `docs/capturas/etapa15/*.jpg` (5 capturas) y `docs/capturas/.gdignore`.

### Modificados
- `scripts/player.gd`: instala el cuerpo, lo sincroniza y activa la vista de muerte.
- `scripts/enemy.gd`: `take_damage(amount, hit_position)` y zonas corporales.
- `scripts/weapons/weapon_system.gd`: pasa la posición real del impacto.
- `scripts/character/character_adapter.gd`: LOD fuera de pantalla, caché
  compartida, liberación de cachés y posición mundial de huesos.
- `scripts/character/first_person_arms.gd`: mangas que completan las manos del arma.
- `scripts/world.gd`: libera las cachés al cerrar.
- `project.godot`: descripción y ajuste `wwii/characters/offscreen_distance`.
- `README.md`: estado, tabla de pruebas y limitaciones reales.

## 4. Arquitectura implementada

```text
Jugador
  player.gd (CharacterBody3D, cámara 360°: CamPivot → Head → Camera3D)
    ├─ WeaponSystem (arma + manos del modelo)
    │    └─ FirstPersonArms (manga: muñeca → hombro, ADS, retroceso)
    └─ PlayerBody (capa visual 2, invisible para la cámara FPS)
         └─ CharacterAdapter (GLB real, estados, LOD, arma anclada)
              └─ al morir: CamaraDeMuerte (tercera persona)

Enemigo
  enemy.gd (IA: percepción, cobertura, flanqueo, escuadrón)
    ├─ CharacterAdapter → animaciones según IA / disparo / recarga / impacto / muerte
    └─ take_damage(cantidad, posición de impacto) → zona corporal
```

Claves de diseño:
- La cámara FPS nunca depende de la animación del cuerpo: `PlayerBody` solo copia
  el yaw de `cam_pivot`, jamás al revés.
- El cuerpo del jugador está en una capa de render propio (`BODY_LAYER = 2`) que la
  cámara FPS excluye con `cull_mask`: no hay caras internas ni auto-oclusión.
- La lógica de combate no conoce mallas ni huesos: todo pasa por `CharacterAdapter`.

## 5. Modelos y animaciones realmente utilizados

Modelo: **`Rifleman.glb`** (Gobkit Free Character Pack Vol. 4, CC0 1.0), escala 13
(está en cm) y giro `PI`. Es el único modelo verificado. Lo usan los enemigos AXIS y,
provisionalmente, el cuerpo del jugador (oculto a su propia cámara). ALLIED sigue con
el fallback procedural `HumanoidRig`.

Clips disponibles en el GLB: `Idle`, `Walk`, `Run`, `Attack`, `Hit`, `Death`, `Special`.
Mapeo de los 13 estados lógicos:

| Estado lógico | Clip usado | Alternativa si faltara |
|---|---|---|
| idle | `Idle` | walk → run |
| walk | `Walk` | run → idle |
| run | `Run` | walk → idle |
| sprint | `Run` (alias `running`) | run → walk → idle |
| crouch | `Idle` | idle → walk |
| crouch_walk | `Walk` | crouch → walk → idle |
| aim | `Idle` | idle → walk → run |
| fire | `Attack` | aim → idle |
| reload | `Special` | aim → idle |
| switch | `Idle` | idle |
| grenade | `Special` (alias) | fire → aim → idle |
| hit | `Hit` | idle |
| death | `Death` | pose actual + duración segura |

One-shots acotados a 4 s como máximo; la muerte no se interrumpe; blending 0,15 s
(base) y 0,08 s (one-shot); la recarga del enemigo dura lo mismo que su arma.

## 6. Problemas encontrados y soluciones

| Problema | Solución |
|---|---|
| Manos/brazos duplicados y manga enorme | `FirstPersonArms` ya no crea manos: completa las del arma con una manga orientada y estirada desde la muñeca hasta el hombro. |
| La animación de cambio de arma tapaba el apuntado | El clip de cambio se reserva al cambio por falta de munición; el cambio táctico por distancia es instantáneo. |
| El hueso de cabeza está a ~0,90 m | Las zonas se calculan por altura del impacto sobre la cápsula (1,55 / 0,95 m), no por el hueso. Se documenta que no hay hitboxes por hueso. |
| Fuga de nodos en la caché estática | `clear_caches()` libera los nodos en caché; quedan solo los 2 objetos de fuga preexistentes de Godot. |
| Animación activa fuera de pantalla | LOD por frustum con `is_position_in_frustum` de la cámara del jugador (`offscreen_distance = 12 m`), además del LOD por distancia (42 m) y sombras (28 m). |
| `test_etapa_12` midió 25,61 ms/frame en una pasada | No es regresión: en solitario da 1,14 ms/frame; la variación es carga del equipo. |

## 7. Resultados de pruebas

### A. Automatizadas e integración (headless, Godot 4.8)

| Suite | Resultado |
|---|---|
| `test_etapa_08` | 101/101 |
| `test_camera_360` | 25/25 |
| `test_etapa_10` | 79/79 |
| `test_etapa_11` | 53/53 |
| `test_etapa_12` | 42/42 |
| `test_etapa_13` | 44/44 |
| `test_etapa_14` | 76/76 |
| **`test_etapa_15` (nueva)** | **54/54** |
| **Total** | **474 pruebas, 0 fallos** |

`test_etapa_15` cubre: carga e integridad de modelos (esqueleto, skin, clips,
cabeza sobre columna, arma anclada), transiciones de estado y one-shots acotados,
caché compartida de mallas y materiales, cuerpo del jugador (capa oculta a la
cámara, yaw independiente, pitch acotado, muerte con cámara), mundo real
(`main.tscn`: jugador con cuerpo, 4 enemigos GLB armados, disparo), combate
(detección, orientación, disparo con animación, zonas de daño, muerte), LOD fuera
de pantalla y rendimiento.

### C. Visuales

Ejecutadas con el renderizador real (ventana 1280×720) y revisadas como imagen.
Evidencia en `docs/capturas/etapa15/`:

| Captura | Observado |
|---|---|
| `01_primera_persona.jpg` | Vista FPS correcta: escena, arma y manos del modelo; la manga sale por el borde inferior. |
| `02_enemigo_cerca.jpg` | Enemigo GLB a ~7 m, escala y orientación coherentes. |
| `03_agachado.jpg` | Agachado sin romper la cámara. |
| `04_disparo.jpg` | Munición 5→4 y salud 100→86 (el enemigo devolvió el disparo): el combate está conectado. |
| `05_muerte.jpg` | Cámara de muerte en tercera persona con el cuerpo en el suelo y el HUD de caída. |

No se observaron caras internas del cuerpo en primera persona. El aspecto "de
cómic" (cabeza grande) es propio del modelo Gobkit CC0, no del sistema de animación.

## 8. Rendimiento medido

Benchmark real con ventana, vsync desactivado, `1280×720`, GL Compatibility,
GPU **AMD Radeon R7 M440** (la del hardware objetivo), promediando 180–300 frames:

| Enemigos | FPS observados (varias pasadas) | ms/frame |
|---|---|---|
| 4 (base) | 46–52 (un arranque en frío dio 16,8) | 19–22 |
| 8 | 22–45 | 22–45 |
| 15–16 | 21–41 | 24–48 |

- La varianza es alta (±30 %) y el arranque en frío (compilación de shaders y
  construcción del sector) no es representativo: las pasadas calientes se agrupan
  en ~46–52 FPS con 4 enemigos, ~37–45 con 8 y ~33–41 con 16.
- **Objetivo de 30 FPS a 720p**: se cumple con holgura en escenarios de 4–8
  enemigos en las mediciones calientes y queda en el límite con 15–16 simultáneos.
- Memoria estática: **~97 MB**; ~3.000 objetos en escena.
- Simulación headless: 8 personajes animados ≈ 1,0–1,5 ms/frame; 16 ≈ 1,1–4,1 ms.

No se afirma que el objetivo se alcance siempre: la medición depende de la carga
del equipo y hay pasadas por debajo de 30 FPS con 16 enemigos.

## 9. Limitaciones pendientes

1. **No hay modelo aliado verificado**: ALLIED usa el fallback procedural.
2. **No hay variantes de malla por clase**: las 5 clases comparten el Rifleman.
3. **No hay clips propios de `aim`, `crouch`, `crouch_walk`, `sprint`, `reload`,
   `switch` ni `grenade`**: se usan las alternativas documentadas en §5.
4. **El cuerpo del jugador es el Rifleman alemán** (único GLB verificado),
   recolocable desde `CharacterModelDB` cuando exista un modelo aliado.
5. **La manga en primera persona es geometría provisional** (cápsula sin skinning);
   las manos sí son parte del modelo del arma.
6. **Zonas de daño por altura**, no hitboxes por hueso (la colisión es una cápsula).
7. **`ReconScout.glb` no se usa** (licencia no verificada).
8. **No hay retargeting** de animaciones externas.

## 10. Commits y Pull Request

Commits de la etapa en `feature/etapa-15-character-combat-integration`:

| SHA | Contenido |
|---|---|
| `9cab756` | Cuerpo humanoide del jugador y cámara de muerte |
| `a554609` | Zonas de impacto cabeza/torso/piernas |
| `9dc1f20` | LOD fuera de pantalla, caché compartida y brazos FPS |
| `0cd7170` | Suite de integración y herramientas de evidencia |
| (este informe) | Documentación, README y capturas |

Pull Request hacia `main` (sin fusionar), una vez subida la rama:
`https://github.com/horebazo961/Juego/pull/new/feature/etapa-15-character-combat-integration`

Comparación con `main`:
`https://github.com/horebazo961/Juego/compare/main...feature/etapa-15-character-combat-integration`

El equipo no tiene la CLI `gh` instalada, así que la PR se abre desde esa URL de
GitHub; la rama queda publicada y lista.
