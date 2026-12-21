# Estado del proyecto

Última actualización: 2026-12-21
Rama de trabajo: `docs/arquitectura-y-estado` (parte de `feature/etapa-08-personajes-glb-low-spec`)

## Etapa actual

**Etapa 08 — Personajes 3D GLB (low-spec).** Etapa ABIERTA: existe la infraestructura,
pero no hay todavía un personaje GLB militar validado dentro del combate.

## Objetivo

Sustituir el rig procedural por personajes humanoides GLB con esqueleto y animaciones
reales, manteniendo `HumanoidRig` como fallback, sin romper el combate existente.

## Estado por elemento

| Elemento | Estado |
|---|---|
| Infraestructura GLB en `CharacterAdapter` | IMPLEMENTADO e INTEGRADO |
| Validación de GLB (Skeleton3D, AnimationPlayer, skin, clips) | IMPLEMENTADO y PROBADO con fallback |
| Fallback procedural `HumanoidRig` | PROBADO (el juego arranca con él) |
| Escena `character_glb_preview.tscn` | IMPLEMENTADO; sin GLB real que probar |
| Primer personaje GLB militar | PENDIENTE de asset |
| Integración del GLB en `main.tscn` | PENDIENTE |
| Documentación de arquitectura | HECHA (`docs/ARCHITECTURE.md`) |

## Verificaciones realizadas

- El juego se ejecuta en Godot 4.8 con el renderizador GL Compatibility: 0 errores de
  script en el log; los enemigos usan el fallback procedural
  (`[CharacterAdapter] Using procedural HumanoidRig fallback (faction=1)`).
- `--import` completa con un único aviso: falta el `.uid` de `rig_preview.gd`
  (Godot lo recrea desde caché). Los `.gd.uid` están sin versionar en esta rama.
- No hay mediciones de FPS todavía: no se afirma ningún rendimiento.

## Pendiente / problemas conocidos

1. **Asset de personaje militar**: no hay ningún `.glb` en `assets/models/characters/`.
   Candidatos documentados en `assets/models/characters/README.md`; hay que verificar
   licencia en origen antes de incorporarlo.
2. Integrar el GLB validado en `enemy.gd` (`setup(..., preferred_glb_path)`) y comprobar
   en `main.tscn`.
3. Los `.gd.uid` no están en el repositorio de esta rama (conviene versionarlos).
4. Resolución del proyecto 1280×720; la directiva de hardware bajo objetivo sugiere
   960×540 para pruebas. Sin cambiar hasta medir.
5. `world.gd` sigue concentrando nivel, HUD, misiones y spawns.

## Trabajo pendiente de integración en otra rama local

Existe una rama local **`local/jugabilidad-nave-ui`** (commit `cafe99c`) con mejoras no
subidas a GitHub: cámara en tercera persona con `SpringArm3D`, nave espacial jugable con
dogfight, menú principal, pausa, opciones persistentes, checkpoints, feedback de combate
y sonidos procedurales. No está mergeada: requiere decisión de integración.

## Decisiones técnicas

- Mantener GL Compatibility hasta demostrar ventaja de Forward+ en el hardware objetivo.
- El adaptador nunca acepta un GLB incompleto: si falla la validación, libera la
  instancia y usa el rig procedural.
- La lógica de combate no depende de la malla ni del esqueleto.

## Siguiente tarea exacta

Obtener un GLB humanoide militar con licencia compatible (CC0 o comercial), colocarlo en
`assets/models/characters/`, validarlo con `scenes/tests/character_glb_preview.tscn` y,
si pasa, pasarlo como `preferred_glb_path` al `CharacterAdapter` del enemigo y comprobarlo
en `main.tscn`. Requiere decisión del desarrollador sobre qué asset usar.
