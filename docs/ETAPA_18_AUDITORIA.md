# ETAPA 18 — AUDITORÍA TÉCNICA Y PLAN DE INTEGRACIÓN
## Producción de personajes 3D (Blender + Godot 4.8)

- **Rama:** `feature/etapa-18-professional-3d-characters`
- **Base:** `main` en `de829c7` + Etapa 17 en `2910419`
- **Motor:** Godot 4.8-stable, GL Compatibility, 1280×720
- **Fecha de auditoría:** 23-dic-2026

---

## 1. Estado real del proyecto

| Elemento | Estado comprobado |
|---|---|
| Godot | 4.8-stable, `GL Compatibility` |
| Escena principal | `scenes/survival.tscn` (mundo abierto postapocalíptico) |
| Personajes jugables/NPC | `CharacterAdapter` → GLB o `HumanoidRig` procedural |
| Suites | 635 pruebas en verde (incluye 79 de la Etapa 17) |

## 2. Activos 3D existentes

`assets/models/characters/`:

| Archivo | Datos reales (auditados en Godot) |
|---|---|
| `Rifleman.glb` | 534.200 B · **3.272 triángulos** · 1 material · textura **512×2048** · `Skeleton3D` de **13 huesos** · 7 clips (`Idle`, `Walk`, `Run`, `Attack`, `Hit`, `Death`, `Special`) |
| `ReconScout.glb` | 444.112 B · mismo rig y clips · **licencia no verificada** → no se usa |
| `*_Texture.png` | 31 KB por personaje (atlas compartido del pack) |

- Autor del pack: Gobkit, licencia **CC0 1.0** documentada en el README del directorio.
- **No hay ningún archivo fuente `.blend`, `.fbx` ni `.obj`** en el repositorio.
- No hay texturas PBR separadas (base color, normal, roughness…) del personaje: un atlas por pack.

## 3. Cómo se cargan hoy los personajes

```
CharacterModelDB (rutas verificadas por facción+clase)
        ↓
CharacterAdapter.setup(body, faction, scale, class_id, path)
        ↓ valida Skeleton3D + Skin + binds + clips
CharacterAdapter → AnimationPlayer (13 estados lógicos con cadenas de alternativa)
        ↓ si falla
HumanoidRig (esqueleto y mallas procedurales de fallback)
```

- `scripts/character/character_adapter.gd`: validación estricta del GLB, máquina de 13 estados,
  one-shots acotados, anclaje del arma al hueso, LOD por distancia y fallback.
- `scripts/character/humanoid_rig.gd`: esqueleto y cuerpo procedurales (fallback documentado).
- `scripts/character/character_model_db.gd`: `axis_*` → `Rifleman.glb`; `allied_*` → sin modelo.
- `scripts/survival/survivor_npc.gd` y `mutant_entity.gd`: ambos usan `Rifleman.glb`
  (`glb_scale = 13.0`, `glb_yaw_offset = PI`); los mutantes se diferencian **solo por escala**.

## 4. Herramientas realmente disponibles

| Herramienta | Estado |
|---|---|
| Blender | **NO instalado** al empezar (ni en PATH, ni `bpy`). Se descarga Blender 4.5.18 portable en `C:\Users\DELL\Tools\Blender` para esta etapa (sin instalación en el sistema). |
| Higgsfield | **NO disponible**: sin CLI, sin variables de entorno y sin servidores MCP expuestos. No se usará ni se afirmará haberla usado. |
| Godot 4.8 | Disponible en `C:\Users\DELL\Tools\Godot` |
| Red | Disponible (descarga de blender.org verificada) |

## 5. Problemas encontrados

1. **Un solo modelo para todo**: jugador, 9 NPCs y mutantes comparten la misma malla.
2. Los mutantes solo cambian de escala: no son diseños distintos.
3. Proporciones estilizadas con cabeza grande (el modelo CC0 es de estilo cómic).
4. Rig de 13 huesos **sin dedos ni huesos faciales**; no permite animación de manos detallada.
5. Solo 7 clips; `Aim`, `Crouch`, `Reload`, `Switch` y `Grenade` usan alternativas.
6. Textura de 2048 px de alto en un atlas de 512 de ancho.
7. Sin archivos fuente `.blend`: el GLB es irreversible sin herramienta de modelado.
8. Sin LOD de malla (solo LOD de comportamiento del adaptador).
9. El jugador en primera persona oculta su propio cuerpo; no hay brazos en primera persona independientes.

## 6. Arquitectura propuesta

Se conserva la lógica de juego y el contrato de `CharacterAdapter` (GLB con
`Skeleton3D` + `Skin` + `AnimationPlayer`). Se añade una capa de catálogo y variantes:

```
assets/characters/                     (nuevo, personajes de la Etapa 18)
  survivors/  urban, explorer, medic, mechanic, hunter, trader, rural
  military/   soldier, scout, security, facility
  mutants/    deteriorated, agile, heavy
  shared/     texturas y materiales comunes
  source/     .blend originales
scripts/character/character_variant_db.gd   (nuevo: variante → GLB + ajustes)
        ↓
CharacterModelDB / survivor_npc.gd / mutant_entity.gd  (conservan su lógica)
        ↓
CharacterAdapter (sin cambios de contrato)
```

Principios:

- **No se toca la IA, las necesidades ni las reglas de la partida.** Solo la representación.
- Cada variante se valida como GLB real (esqueleto, skin, clips) antes de asignarse.
- Si una variante no carga, el adaptador cae al modelo base o al rig procedural: nunca rompe.
- Variantes por datos: añadir un personaje es una entrada de diccionario, no tocar sistemas.

## 7. Plan de producción (por entregas verificables)

1. **Entorno**: descargar Blender portable, verificar versión y que ejecuta scripts headless.
2. **Base**: importar `Rifleman.glb` en Blender, corregir proporciones (cabeza), conservar rig y clips.
3. **Humanos**: producir variantes modulares (civil, médico, mecánico, cazador, comerciante,
   militar, seguridad) con ropa, mochilas, cascos y mascarillas como geometría añadida y
   materiales propios.
4. **Mutantes**: tres siluetas diferenciadas por deformación de malla, proporciones, materiales
   orgánicos y accesorios (no solo escala).
5. **Exportación**: GLB por variante + `.blend` fuente + documentación de importación.
6. **Integración Godot**: catálogo de variantes, asignación a los 9 NPCs y a los 3 tipos de
   mutante; el jugador conserva su cuerpo y la primera persona.
7. **Validación**: escena de pruebas por familia + suite automatizada (importa, huesos, clips,
   variantes distintas, rendimiento) + capturas reales.
8. **Informe final** con HECHO / PENDIENTE / NO VERIFICADO y mediciones.

## 8. Riesgos técnicos

- **Techo de calidad**: partiendo de un solo GLB CC0 de 13 huesos, el resultado puede mejorar
  claramente la variedad y la silueta, pero no será un pipeline AAA con dedos, morph targets
  y texturas PBR por personaje. Se documentará lo que se logre, sin afirmar más.
- **Tiempo de producción**: modelar y animar a mano no cabe en una sesión; se automatizará con
  Python de Blender y se revisará cada export.
- **Rendimiento**: 9 NPCs + mutantes con mallas nuevas; se mantendrá el LOD del adaptador y se
  medirá FPS/memoria antes de afirmar que es aceptable.
- **Licencias**: solo se parte de CC0; Higgsfield no está disponible y no se usará arte externo
  sin licencia.
- **Importación Godot**: el GLB base ya produce un aviso de índices dispersos; se validará cada
  export con el auditor existente.

## 9. Orden de implementación acordado

Auditoría → entorno Blender → base y proporciones → variantes humanas → mutantes → exportación →
integración → pruebas → medición → informe.
