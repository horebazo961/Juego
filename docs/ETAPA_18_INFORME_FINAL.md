# ETAPA 18 — INFORME FINAL
## Producción de personajes 3D con Blender e integración en Godot 4.8

- **Rama:** `feature/etapa-18-professional-3d-characters`
- **Base:** `main` de la Etapa 17 (`2910419`) + conexiones posteriores
- **Motor:** Godot 4.8-stable, GL Compatibility, 1280×720
- **Herramienta 3D:** **Blender 4.5.18 LTS** (portable, descargado en esta etapa)
- **Higgsfield:** **NO utilizada** (no hay CLI, variables de entorno ni servidores MCP; ver §4)
- **Hardware de referencia:** AMD Radeon R7 M440, Intel HD Graphics 620, 4 GB RAM

> **Honestidad sobre la calidad:** el resultado es una **mejora real y verificada de
> variedad, proporciones y siluetas** de los personajes del modo supervivencia, pero **no es
> «AAA» ni anatomía humana realista**: parte de un único GLB CC0 estilizado de 13 huesos.
> Lo que no se ha conseguido está en §12 (PENDIENTE) y §13 (NO VERIFICADO).

---

## 1. Auditoría inicial

Documento completo en `docs/ETAPA_18_AUDITORIA.md`. Resumen comprobado:

- Godot 4.8-stable, GL Compatibility, escena principal `scenes/survival.tscn`.
- Único modelo humanoide verificado: `Rifleman.glb` (Gobkit, **CC0**), **3.272 triángulos**,
  1 material, atlas **512×2048**, esqueleto de **13 huesos**, **7 clips** (`Idle`, `Walk`,
  `Run`, `Attack`, `Hit`, `Death`, `Special`).
- `ReconScout.glb` existe pero su licencia no está verificada: no se usa.
- **No había ningún `.blend`, `.fbx` ni `.obj`** en el repositorio.
- `CharacterAdapter` valida el GLB (esqueleto + skin + clips), mapea 13 estados lógicos y
  cae a `HumanoidRig` procedural si algo falla. `CharacterModelDB` asigna modelos por
  facción/clase. Jugador, 9 NPC y mutantes usaban el MISMO modelo; los mutantes solo se
  diferenciaban por escala.
- Blender no estaba instalado. Higgsfield no estaba disponible.

## 2. Dirección artística

Supervivientes postapocalípticos con silueta reconocible a distancia: cabezas
reproporcionadas, mochilas y equipo por rol (médico, mecánico, cazador, comerciante, rural,
militar, seguridad, instalación), y mutantes deformados (joroba, brazos largos, garras,
espinas, lesiones, sin arma). Materiales PBR básicos (color, rugosidad, metalicidad) y tinte
del atlas original por variante. No se ha copiado arte de otros juegos.

## 3. Personajes producidos (15 variantes)

| Familia | Variantes |
|---|---|
| Jugador | `player` |
| Supervivientes civiles | `urban`, `explorer`, `medic`, `mechanic`, `hunter`, `trader`, `rural` |
| Militares | `soldier`, `security`, `scout`, `facility` |
| Mutantes | `deteriorated` (stalker), `agile` (runner), `heavy` (brute) |

## 4. Herramientas y versiones

| Herramienta | Versión | Uso real |
|---|---|---|
| Godot | 4.8-stable | Importación, pruebas, capturas, benchmark |
| Blender | **4.5.18 LTS** portable | Modelado por script, materiales, exportación GLB y `.blend` |
| Higgsfield | — | **No disponible y no usada**. Sin CLI, sin variables de entorno y sin recursos MCP |

Blender se descargó de blender.org en `C:\Users\DELL\Tools\Blender` (fuera del repositorio),
verificando su **SHA-256** contra el publicado:
`a30713554b8fe83e92114d7792a75cbc5204333b6edd886852c82195572a6c34`.

## 5. Archivos creados

| Archivo | Contenido |
|---|---|
| `tools/blender/build_characters.py` | Pipeline completo de producción (proporciones, equipo, mutantes, materiales, exportación) |
| `tools/blender/inspect_base.py` | Inspección del GLB base en Blender |
| `scripts/character/character_variant_db.gd` | Catálogo de variantes, escalas medidas y validación de rutas |
| `tests/test_etapa_18.gd` | Suite de la etapa (15 pruebas) |
| `tools/audit_variants.gd` | Métricas reales por variante (superficies, vértices, triángulos, AABB, huesos, clips) |
| `tools/capture_characters.gd` | Captura de cada variante en Godot |
| `tools/capture_etapa18.gd` | Captura de la integración en la partida real |
| `docs/ETAPA_18_AUDITORIA.md` | Auditoría y plan |
| `docs/ETAPA_18_INFORME_FINAL.md` | Este informe |
| `assets/characters/**` | 15 GLB + 15 `.blend` fuente + texturas importadas |

## 6. Archivos modificados

- `scripts/character/player_body.gd` — el cuerpo del jugador usa su variante.
- `scripts/survival/survivor_data.gd` — campo `visual_variant_id`.
- `scripts/survival/survivor_manager.gd` — reparto de variantes y personalidad completa del jugador.
- `scripts/survival/survivor_npc.gd` — el NPC carga su variante del catálogo.
- `scripts/survival/mutant_entity.gd` — el mutante carga el modelo de su arquetipo.
- `tools/audit_character_assets.gd` — admite auditar un GLB concreto por argumento.
- `README.md` — estado, suites y estructura.

## 7. Modelos exportados y métricas medidas

Medición real con `tools/audit_variants.gd` (Godot 4.8):

| Variante | Superficies (materiales) | Vértices | Triángulos | Alto (m, sin escala de juego) |
|---|---|---|---|---|
| player | 5 | 8.971 | 4.184 | 0,1041 |
| urban | 4 | 7.939 | 3.688 | 0,1039 |
| explorer | 6 | 8.223 | 3.824 | 0,1034 |
| medic | 5 | 8.443 | 3.944 | 0,1047 |
| mechanic | 4 | 8.325 | 3.884 | 0,1114 |
| hunter | 4 | 7.771 | 3.608 | 0,1082 |
| trader | 4 | 7.903 | 3.672 | 0,1091 |
| rural | 5 | 7.763 | 3.614 | 0,1174 |
| soldier | 4 | 9.019 | 4.232 | 0,1027 |
| security | 5 | 8.535 | 3.968 | 0,1041 |
| scout | 5 | 8.303 | 3.872 | 0,1019 |
| facility | 7 | 8.861 | 4.160 | 0,1016 |
| deteriorated | 3 | 6.935 | 3.140 | 0,1201 |
| agile | 3 | 6.568 | 2.936 | 0,1280 |
| heavy | 3 | 7.393 | 3.392 | 0,1310 |
| **Total** | — | **120.952** | **56.118** | — |

- **Polígonos por personaje:** 2.936–4.232 triángulos (base: 3.272).
- **Materiales por personaje:** 3–7 superficies (el base tenía 1).
- **Texturas:** el mismo atlas CC0 de **512×2048** embebido en cada GLB; los materiales
  nuevos son PBR básicos sin textura propia.
- **Tamaño en disco:** 7,9 MB de GLB y 30,2 MB de `.blend` fuente.

## 8. Esqueletos y animaciones

- **Esqueleto:** el mismo rig de **13 huesos** del modelo base en todas las variantes
  (consistencia total con `CharacterAdapter`).
- **Animaciones:** los **7 clips** originales (`Idle`, `Walk`, `Run`, `Attack`, `Hit`,
  `Death`, `Special`) se conservan en cada GLB exportado y se reproducen en Godot.
- **Limitación:** no hay dedos, huesos faciales ni clips nuevos de `Aim`, `Crouch`,
  `Reload` o `Grenade`; el adaptador sigue usando sus alternativas documentadas.

## 9. Integración con Godot 4.8

- `CharacterVariantDB` centraliza rutas y **escalas medidas** (altura objetivo 1,75 m).
- Los **9 NPC** reciben **9 variantes distintas** (`SurvivorData.visual_variant_id`).
- Los **3 arquetipos de mutante** (`stalker`, `runner`, `brute`) usan **3 modelos distintos**.
- El **cuerpo del jugador** usa la variante `player`.
- La lógica de supervivencia (IA, necesidades, inventario, reglas, puntuación) **no se ha
  tocado**: solo la representación visual.
- Si una variante faltara, el sistema cae al modelo base verificado.

## 10. Pruebas de integración

`tests/test_etapa_18.gd` → **15/15 pasadas**:

- Catálogo: 15 variantes, ninguna ruta rota, 9 NPC con 9 apariencias distintas, 3 mutantes
  distintos, búsqueda por id y fallback.
- Cada GLB importa con `Skeleton3D` de 13 huesos, `Skin`, clips `Idle`/`Walk`/`Run`, al menos
  10 proporciones distintas y al menos 8 variantes con geometría de equipo propia.
- Partida real: los 9 NPC cargan su GLB (sin fallback), los 3 mutantes usan modelos
  distintos, el cuerpo del jugador usa su variante.
- Rendimiento de la partida con los modelos nuevos: **3,87 ms/frame** (límite de la prueba:
  16 ms).

**Regresión completa: 650 pruebas, 0 fallos** (635 anteriores + 15 nuevas).

| Suite | Pruebas |
|---|---|
| 08.1 / cámara / 10 / 11 / 12 / 13 / 14 / 15 / 16 / 17 | 101 / 25 / 79 / 53 / 42 / 44 / 76 / 54 / 82 / 79 |
| 18 | 15 |
| **Total** | **650** |

**Fuentes `.blend`:** abiertas de verdad en Blender, **15/15** correctas.

## 11. Rendimiento medido

Benchmark con ventana (`tools/benchmark_etapa17.gd`), Radeon R7 M440, 1280×720,
GL Compatibility, 240 frames por medición, con los 15 modelos nuevos:

| Momento | FPS | ms medio | Peor frame | Memoria |
|---|---|---|---|---|
| Inicio de partida | **43,8** | 22,84 | 89,78 | 274,5 MB |
| Tras 15 s | **44,9** | 22,27 | 32,49 | 276,7 MB |

Arranque de partida: 1.920 ms. Se superan los 30 FPS objetivo, no los 60. La memoria sube
respecto a la Etapa 17 (144 MB) porque cada variante carga su propio GLB con animaciones;
sigue siendo manejable en 4 GB.

## 12. HECHO / PENDIENTE / NO VERIFICADO

### HECHO (comprobado)
- Auditoría del repositorio y del pipeline de personajes.
- Blender 4.5.18 portable descargado, verificado y ejecutado.
- Pipeline reproducible que genera **15 GLB** con rig y clips del base.
- Corrección de proporciones de cabeza y equipo diferenciado por rol.
- Mutantes con deformación, sin arma, con garras/espinas/lesiones.
- Integración en la partida (9 NPC, 3 mutantes, jugador).
- **650 pruebas en verde**, 15/15 fuentes `.blend` válidas, benchmark medido.
- Capturas reales dentro de Godot.

### PENDIENTE (no terminado)
- Anatomía humana realista con manos y dedos, rostro expresivo y morph targets.
- Ropa modelada como malla propia por personaje y texturas PBR por familia.
- Cuerpos base distintos (no solo un GLB reutilizado) y más de tres mutantes.
- Clips nuevos (`Aim`, `Crouch`, `Reload`, `Throw`) y LOD de malla.
- Uso de Higgsfield (no disponible en este entorno).

### NO VERIFICADO
- Calidad visual subjetiva en movimiento y en una partida completa de 45 minutos.
- Revisión por un artista humano.
- Rendimiento en el hardware mínimo (Intel HD 620) y con todos los sistemas a máxima densidad.

## 13. Limitaciones conocidas

- La base es un personaje CC0 estilizado con **cabeza grande y casco permanente**; las
  variantes humanas conservan esa estética y los accesorios se superponen a ella.
- El tinte del atlas afecta a toda la piel y la ropa por igual.
- Los mutantes siguen compartiendo la malla base deformada; no son esculturas nuevas.
- El esqueleto de 13 huesos limita la calidad de la animación.
- La memoria de la partida sube a ~275 MB por las 15 variantes cargadas.

## 14. Próxima fase recomendada

1. Sustituir el catálogo por mallas y texturas PBR originales con un rig humanoide
   completo (manos con dedos) y LOD.
2. Añadir clips propios de apuntado, agachado y recarga.
3. Reducir el atlas y compartir texturas entre variantes.
4. Evaluar el resultado con capturas lado a lado y una partida completa.
