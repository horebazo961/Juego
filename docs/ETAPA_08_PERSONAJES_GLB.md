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

**Estado: INCORPORADO (Gobkit Rifleman, CC0).**

- Asset: `assets/models/characters/Rifleman.glb` (Gobkit, CC0 1.0, sin atribución requerida).
- Rig skinned con `Skeleton3D` + `AnimationPlayer`; clips detectados: **idle, walk, run, death**.
- Integrado en `enemy.gd`: `adapter.setup(self, AXIS, 1.0, "res://assets/models/characters/Rifleman.glb")`.
- Ajustes del asset en `CharacterAdapter`: `glb_scale = 13.0` y `glb_yaw_offset = PI` (el modelo original está en centímetros y mira a +Z; el juego usa -Z como frente).
- Verificado en Godot 4.8: el adaptador acepta el GLB y `main.tscn` renderiza y anima el soldado en el escenario de combate. El fallback procedural sigue disponible si el GLB falta o no valida.

Pendiente para cerrar del todo: revisión a corta distancia de escala/orientación, variantes (oficial, ametrallador, aliados) y validación de la animación de muerte en combate.

## Criterio de finalización de Etapa 08

**Cumplido el mínimo**: existe un personaje humanoide con malla skinned real, esqueleto y animaciones, integrado en el escenario de combate y comprobado en Godot 4.8. La etapa puede cerrarse formalmente tras la revisión visual a corta distancia y la incorporación de variantes.
