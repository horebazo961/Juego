# Etapa 14 — Sistema de personajes 3D

Rama: `feature/etapa-14-realistic-characters` (base `c23070a` de `feature/etapa-10-world-ai-audio`).
Motor: Godot 4.8, GL Compatibility. No se ha modificado `main`.

## 1. Resumen y alcance

Se ha construido un sistema de personajes que:

- Carga modelos GLB reales con `Skeleton3D`, `Skin` y `AnimationPlayer`.
- Identifica los huesos lógicos (cabeza, columna, manos) **por datos**, no por nombres.
- Ancla el arma al hueso de la mano con `BoneAttachment3D`.
- Expone una máquina de estados de 13 estados con transiciones suaves y one-shots acotados.
- Integra el sistema con el enemigo (IA → animación) y el jugador (brazos en primera persona).
- Aplica LOD por distancia.

**Es una entrega parcial, identificada como tal**: solo existe un modelo humanoide
verificado en el repositorio y sus 7 clips no cubren las 13 animaciones pedidas. Ver §10.

## 2. Auditoría del sistema (estado de partida)

Activos reales en `assets/models/characters/`:

| Archivo | Esqueleto | Skin | Clips |
|---|---|---|---|
| `Rifleman.glb` | `Skeleton3D`, 13 huesos | `MeshInstance3D` con `Skin` de 13 binds | `Attack`, `Death`, `Hit`, `Idle`, `Run`, `Special`, `Walk` |
| `ReconScout.glb` | `Skeleton3D`, 13 huesos | `Skin` de 13 binds | Los mismos 7 clips |

- Ambos comparten el mismo rig de 13 huesos con nombres ofuscados (`zpbcev`, `tzrz4t`…).
- Solo `Rifleman.glb` está documentado con licencia (CC0, Gobkit). `ReconScout.glb`
  procede del mismo tipo de rig, pero **su licencia no está verificada de forma
  independiente**, así que no se ha asignado a ninguna facción.
- Todos los clips animan casi todos los huesos, así que no permiten distinguir brazos
  de piernas: el mapeo se dedujo de los **pesos del skin** (§4).
- `HumanoidRig` (rig procedural) sigue siendo el fallback y lo usan las facciones sin GLB.

## 3. Arquitectura

```text
CharacterModelDB   registro facción+clase → {ruta, escala, giro} y equipo por clase
BoneResolver        identifica huesos lógicos por nombres convencionales o pesos del skin
CharacterAdapter    máquina de estados, one-shots, blending, LOD, anclaje de arma, fallback
FirstPersonArms     brazos y manos en primera persona pegados al modelo del arma
Enemy               aplica clase y estado de IA → adapter.play_aim/fire/reload/hit
Player              cámara 360° → WeaponSystem → FirstPersonArms
```

Flujo de un enemigo: `enemy.gd` consulta `CharacterModelDB.get_entry(faccion, clase)`,
pasa la ruta y la clase al `CharacterAdapter`, que valida el GLB, resuelve huesos, crea
el `BoneAttachment3D` con el arma y gestiona los estados según lo que le pide la IA.

## 4. Mapeo de huesos (deducido, real)

Centroides de vértices por hueso (unidades del modelo, ~0,14 de alto):

| Hueso | Índice | Centroide | Interpretación |
|---|---|---|---|
| `tzrz4t` | 12 | (0.000, 0.102, 0.003) | Cabeza / casco |
| `ftrkpq` | 6 | (0.000, 0.049, -0.004) | Columna / pecho |
| `c5525q` | 1 | (0.029, 0.028, 0.009) | Caderas |
| `bnnhc3` | 10 | (-0.083, 0.055, -0.003) | Mano que sostiene el arma |
| `z3xpss` | 8 | (0.065, 0.049, -0.006) | Otra mano |

`BoneResolver.resolve()` obtiene esto en tiempo de ejecución: cabeza = centroide más
alto; manos = los dos huesos con mayor |x| por encima de la cintura; mano del arma = la
de mayor peso; columna = el hueso de mayor peso restante; caderas = padre de la columna.
Con un esqueleto de nombres convencionales (Mixamo, HumanoidRig) usa primero los nombres.

## 5. Animaciones disponibles y mapeo

| Estado lógico | Clip del GLB | Alternativa si falta |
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
| death | `Death` | (sin alternativa: pose actual + duración segura) |

Transiciones:

- Blending de 0,15 s en estados base y 0,08 s en one-shots.
- One-shots (`fire`, `reload`, `switch`, `grenade`, `hit`) con duración máxima de 4 s:
  siempre vuelven al estado base. La muerte no se puede interrumpir.
- La recarga del enemigo dura exactamente lo mismo que la recarga de su arma.
- La velocidad de `Walk`/`Run`/`Sprint` se ajusta al desplazamiento (menos patinaje de pies).

## 6. Anclaje de armas

`_attach_weapon_prop()` crea un `BoneAttachment3D` en el hueso de la mano y le cuelga un
arma low-poly construida por clase (`CharacterModelDB.WEAPON_PROFILES`):
fusil con culata, subfusil compacto, ametralladora con bípode, fusil de mira telescópica
y fusil del granadero. También funciona en el fallback procedural (`RightHand`).

## 7. LOD y rendimiento

- `ProjectSettings`: `wwii/characters/lod_distance` (42 m) y `wwii/characters/shadow_distance` (28 m).
- Más allá de `lod_distance` la animación se pausa (`speed_scale = 0`) y más allá de
  `shadow_distance` se apaga la sombra. La geometría sigue descargándose por sectores.

Medido en este equipo (headless, `--fixed-fps 60`, sin GPU real):

| Medida | Resultado |
|---|---|
| 8 enemigos GLB de 5 clases: creación | 281–459 ms |
| 8 personajes animados, media por frame (120 frames) | 0,61–0,93 ms |
| Sector del mundo (Etapa 10) | 0,44 s de construcción |

**No es un benchmark de FPS en GPU**: en headless no hay renderizado. Para FPS, tiempo
de frame y RAM reales hay que ejecutar el juego en la laptop objetivo con el monitor de
rendimiento de Godot.

## 8. Integración

- **Enemigo**: `play_aim` según la IA, `play_fire` al disparar, `play_reload` en recarga,
  `play_hit` al recibir daño, `play_switch` al cambiar de arma por falta de munición,
  `play_grenade` al lanzar y `play_death` al morir. Se agacha (`set_crouch`) al cubrirse.
- **Jugador**: la jerarquía de cámara 360° de la Etapa 09.2 no cambia
  (`CamPivot → Head → Camera3D → WeaponSystem`); se añaden los brazos como hijo de la cámara,
  que siguen la pose del arma, incluida la recarga.

## 9. Pruebas ejecutadas

`tests/test_etapa_14.gd` con Godot 4.8 headless: **76/76**.

Cubre: registro de modelos y rutas no rotas, carga de cada GLB, `Skeleton3D`, `Skin`
funcional, mapeo de huesos por pesos, los 13 estados lógicos, transiciones y
prioridades, one-shots (fin, cancelación, tope, muerte no interrumpible), anclaje del
arma al hueso, recarga sincronizada con el arma, integración con enemigo y jugador,
fallback con ruta vacía e inexistente, LOD y rendimiento.

Suites anteriores: 101 + 25 + 79 + 53 + 42 + 44 = **344/344** conservadas.
Total del proyecto: **420 pruebas, 0 fallos**.

No se han ejecutado pruebas visuales: no se puede afirmar que las animaciones se vean
bien sin abrir y observar el juego.

## 10. Limitaciones

1. **No hay modelo aliado verificado**: ALLIED usa el fallback procedural.
2. **No hay variantes de malla por clase**: las 5 clases comparten el Rifleman; se diferencian
   en estadísticas, IA y arma anclada.
3. **No hay clips de `aim`, `crouch`, `crouch_walk`, `sprint`, `reload`, `switch` ni `grenade`**:
   se usan alternativas documentadas en §5.
4. **`ReconScout.glb` no se usa**: licencia no verificada.
5. **Brazos en primera persona geométricos** (`FirstPersonArms`): no son un modelo con skinning.
6. **Sin retargeting de clips externos**: no se han importado animaciones de otra fuente.

## 11. Pipeline para importar modelos GLB

1. Solo modelos con licencia CC0 o equivalente (uso comercial + modificación).
2. Exportar desde Blender como glTF Binary (`.glb`), Y-up, `Apply Transforms`, con
   skinning y un `AnimationPlayer` con clips en bucle para `idle/walk/run`.
3. Colocar el `.glb` en `assets/models/characters/`.
4. Godot → Import → Advanced: conservar nombres de hueso y compresión de animación.
5. Documentar en `assets/models/characters/README.md`: autor, URL, licencia, triángulos,
   texturas y modificaciones.
6. Registrar la ruta en `CharacterModelDB.MODELS` (`"faccion_clase"`). Si la ruta no
   existe, el juego usa el fallback sin romperse.
7. Ejecutar `tools/audit_character_assets.gd` para revisar huesos, skin y clips, y
   `tests/test_etapa_14.gd` para validar la integración.

## 12. Próximas mejoras

- Conseguir un GLB aliado y variantes alemanas con licencia verificada.
- Clips `Aim`, `Crouch`, `Reload` y `Throw` propios, o retargeting desde Mixamo.
- Brazos en primera persona con skinning.
- LOD de malla real (no solo pausa de animación) cuando haya más geometría.
