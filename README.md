# WWII Combat: Legacy Edition — Etapa 08

FPS 3D independiente para **Godot 4.3 / 4.8** (GL Compatibility).

## Objetivo de Etapa 08
Preparar la infraestructura para personajes humanoides GLB (Skeleton3D + AnimationPlayer) manteniendo el fallback 100 % funcional a HumanoidRig procedural de la Etapa 07.

- `CharacterAdapter` ahora acepta un path GLB opcional.
- Si el recurso no existe o falla → se usa el rig procedural (comportamiento idéntico a Etapa 07).
- Colisiones, IA, señales y combate intactos.
- Optimizado mentalmente para 4 GB RAM + Intel HD Graphics 620 / Radeon R7 M440.

## Importar y ejecutar
1. Clona la rama `feature/etapa-08-personajes-glb-low-spec`.
2. Abre en Godot 4.8 (Import → `project.godot`).
3. Ejecuta **F5** (`scenes/main.tscn`) — enemigos siguen usando HumanoidRig hasta que se añada un GLB.
4. Para inspeccionar el rig procedural: `scenes/tests/rig_preview.tscn` → **F6**.

## Controles
WASD mover · Ratón mirar · Clic disparar · R recargar · Shift correr · Esc liberar ratón · N siguiente misión.

## Estructura
```
scripts/
  player.gd, enemy.gd, world.gd
  character/humanoid_rig.gd, character_adapter.gd, rig_preview.gd
scenes/main.tscn, scenes/tests/rig_preview.tscn
docs/ETAPA_07_PERSONAJES_3D.md, docs/ETAPA_08_PERSONAJES_GLB.md, docs/BLENDER_GLB_PIPELINE.md
assets/models/   # colocar aquí GLB licenciados (ver README interno)
```

## Conservado de etapas anteriores
Movimiento FPS, cámara, disparo, recarga, munición, salud, IA, misiones, HUD, CharacterAdapter como punto de integración, HumanoidRig como fallback.

## Limitaciones actuales
- No hay binarios GLB en el repositorio todavía (se documentan recursos CC0 recomendados).
- Animaciones GLB mínimas: idle / walk / death.
- Jugador = solo cámara + arma procedural.
- Sin audio espacial ni efectos avanzados.

## Hardware objetivo
GL Compatibility obligatorio. Resolución de prueba recomendada 960×540. Medir siempre CPU/GPU/RAM/FPS en la laptop real.
