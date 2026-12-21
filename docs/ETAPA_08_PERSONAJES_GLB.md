# Etapa 08 — Personajes 3D GLB (Low-Spec) — Estado actualizado

## Commits en esta rama
- `1440d64` — infraestructura inicial GLB + fallback
- `6c13db1` — fix: validación completa de recursos GLB y fallback robusto
- (este commit) — docs, estructura characters/, escena de prueba

## CharacterAdapter (hardenizado)

### Validaciones que realiza antes de aceptar un GLB
1. `ResourceLoader.exists` + carga como `PackedScene`.
2. Raíz es `Node3D`.
3. Existe al menos un `Skeleton3D`.
4. Existe al menos un `AnimationPlayer`.
5. Existe malla relacionada con el esqueleto (skin / jerarquía típica de importación).
6. Hay al menos uno de los clips lógicos: idle, walk o death.

Si cualquiera falla → se libera la instancia parcial, se imprime `push_warning` y se activa `HumanoidRig` procedural.

### Animaciones
- Mapa flexible de nombres (idle / walk / run / aim / death).
- No reinicia el clip si ya está reproduciéndose el mismo estado lógico.
- `play_death()` consulta `Animation.length` cuando el clip existe; si no, usa duración segura.
- Emite `death_animation_finished` una sola vez.

### API pública conservada
`setup`, `sync_locomotion`, `play_aim`, `play_death`, `get_rig`, `is_using_glb`.
Nueva utilidad de diagnóstico: `get_available_clips()`.

Preparada para añadir `AnimationTree` más adelante sin romper llamadas existentes.

## Primer personaje humanoide real (militar)

**Estado: pendiente de asset.**

El pack Vuena (https://github.com/Vuena/free-low-poly-characters-cc0) es CC0, low-poly y tiene las animaciones correctas, pero **no es militar** (hero, knight, pirate, zombie…). Por decisión de diseño no se ha integrado como soldado WWII.

Candidatos militares documentados en `assets/models/characters/README.md`. El desarrollador debe descargar, verificar licencia en origen y colocar el `.glb` en esa carpeta.

## Cómo probar (máquina local con Godot 4.8)

1. Checkout `feature/etapa-08-personajes-glb-low-spec`.
2. Abrir `scenes/tests/character_glb_preview.tscn` → F6.
   - Sin path → debe mostrar “FALLBACK HumanoidRig” y animar walk/idle.
   - Con path válido a un GLB correcto → “GLB ACTIVO” + clips listados.
3. Teclas: 1 = aim, 2 = idle, 3 = death.
4. En el juego real (`main.tscn`) el enemy sigue usando el fallback hasta que se le pase un path en `setup`.

## Criterio de finalización de Etapa 08 (aún no cumplido)
Existe al menos un personaje humanoide con malla skinned real, esqueleto y animaciones integrado en el escenario de combate y su funcionamiento ha sido comprobado en Godot 4.8.

Hasta que el asset militar esté en el repositorio y se haya validado localmente, la etapa permanece **abierta**.
