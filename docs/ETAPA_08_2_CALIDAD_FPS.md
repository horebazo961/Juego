# Etapa 08.2 — Calidad visual, animación y jugabilidad FPS

Documento de trabajo de la rama `feature/etapa-08.2-calidad-visual-fps`. Se actualiza al final de cada fase. Estado separado: **IMPLEMENTADO** / **INTEGRADO** / **PROBADO** / **VALIDADO** / **PENDIENTE**.

## Fase 0 — Diagnóstico de la base actual (2026-12-22, antes de modificar archivos)

### Estado de Git al empezar
- Rama de partida: `feature/etapa-08-correcciones-integracion`, commit `f8151d6`.
- Cambios locales conservados sin tocar: `.codegpt-game.json` y `JUGAR.bat` (no versionados).
- `main` y `origin/main` en `fafb0c2`; no se tocan. `local/jugabilidad-nave-ui` (`cafe99c`) sigue sin integrar.

### Documentación revisada
- `docs/PROJECT_STATUS.md`, `docs/ARCHITECTURE.md`, `docs/ETAPA_08_PERSONAJES_GLB.md`.
- `AGENTS.md` de la raíz solo aplica a MULTIMAKINA/MONITOR; no se tocaron esos proyectos.

### Qué existe realmente en la rama
| Área | Estado observado |
| --- | --- |
| Escena principal | `scenes/main.tscn` es un nodo `World` con `scripts/world.gd`; todo se construye por código. |
| Cámara / jugador | `scripts/player.gd` (148 líneas): FPS con `CharacterBody3D`, ratón con sensibilidad fija 0.0021, sin salto, aceleración instantánea (7,5 / 5,0 m/s), cámara sin bob ni retroceso. |
| Arma | Un único "arma" de 4 cajas y un cilindro (`_build_weapon`), daño fijo 50, cargador 30, recarga por temporizador de 1,4 s **sin animación ni cambio visual**, sin sonido, sin efectos de impacto, sin mira. |
| Enemigos | `scripts/enemy.gd` + `CharacterAdapter` 08.1: GLB Rifleman (AXIS), fallback procedural (ALLIED), IA de visión/acecho/disparo cada 2,2 s (5 de daño), `Death` al morir, `Aim` cae a `Idle` porque el GLB no tiene clip `Aim`. |
| Escenario | `world.gd`: 4 muros, 4 cajas de "edificios", 5 obstáculos y 25 cubos aleatorios con colores planos. Sin texturas, sin ventanas, sin ruinas, sin sacos, sin vehículo, sin vegetación, sin niebla. |
| Iluminación | Cielo procedural oscuro, luz ambiente plana y una direccional con sombras. |
| HUD | Etiquetas de texto planas + cruz `"+"`; sin barra de vida, sin marcador de impacto, sin aviso de daño, sin estado de recarga. |
| Audio | Inexistente en esta rama (sí existe `SFX` procedural en `local/jugabilidad-nave-ui`, reutilizable y ampliable). |
| Pruebas | `tests/test_etapa_08.gd`: 101 comprobaciones, todas en verde antes de empezar; `tests/benchmark_etapa_08.gd`. |
| Rendimiento base (medido el 2026-12-22, 1280×720, 4 enemigos GLB, VSync off, Radeon R7 M440) | 95,0 FPS de media, 10,53 ms/frame, 116 draw calls, 42 166 primitivas, 212 objetos, 152 nodos, 60,3 MB RAM estática, 27,3 MB VRAM. |

### Inspección del GLB Gobkit Rifleman
- `SKIN`/esqueleto reales: 13 huesos, 13 binds; 3272 triángulos; 1 material; atlas 512×2048; sin textura externa (va embebida en el GLB; `Rifleman_Texture.png` es la copia extraída de la sesión anterior).
- Clips: `Idle` (2,03 s), `Walk`, `Run`, `Death`, `Hit` (0,53 s), `Attack` (0,63 s), `Special` (1,23 s). **No tiene** `Aim`, `Fire`, `Reload` ni `Crouch` propios.
- Sonda visual con `--write-movie` (fotogramas en `CAPTURAS_WWII_COMBAT_FASE_08_2`):
  - `Attack`: encara el fusil y hace un gesto de disparo; sirve como pose de apuntado/disparo mejor que `Idle`.
  - `Hit`: sacudida clara con el fusil arriba; sirve como reacción al impacto.
  - `Special`: gesto de agacharse/recoger; no es una recarga real.
- **Conclusión de dirección artística**: Gobkit es un estilo **chibi** (cabeza gigante, ojos grandes, cuerpo caricaturesco). Aunque es CC0 y técnicamente válido, **no cumple** el objetivo de soldado WWII realista con anatomía proporcionada, pliegues, correajes y casco histórico. Se mantiene como **placeholder de pruebas**.

### Investigación de alternativas (licencias verificadas)
| Fuente | Licencia verificada | Estado | Notas |
| --- | --- | --- | --- |
| Gobkit Character Packs Vol. 4 y Vol. 22 (https://gobkit.com/freebies) | CC0 1.0, consultado en `https://gobkit.com/api/free` | Evaluado: descargados y renderizados `DropZoneParatrooper`, `FrontlineRifleman`, `AssaultTeamLeader`, `ReconScout`, `ArmySniper` | Mismo rig de 13 huesos y mismos 7 clips; **todos son chibi**. Vol. 22 es militar moderno, no WWII. Se conserva `ReconScout.glb` solo como aliado provisional de la demo (gorra y prismáticos, mismo estilo). |
| Quaternius — Universal Animation Library 2 (https://quaternius.com/packs/universalanimationlibrary2.html) | CC0 1.0 (indicado en la ficha; consultado 2026-12-22) | Investigado, **no descargado aún** | 130+ animaciones humanoides (GLB/FBX/Blend), pensadas para retargeting en Godot; la versión Standard es gratuita. Requiere un personaje humanoide compatible. |
| Quaternius — Ultimate Modular Men (https://quaternius.com/packs/ultimatemodularcharacters.html) | CC0 1.0 (ficha consultada 2026-12-22) | Investigado, **no descargado aún** | 11 personajes modulares, 24 animaciones, proporciones humanas (estilizadas), formatos FBX/OBJ/glTF. Candidato a base; no es uniforme WWII por sí solo. |
| Poly Haven (https://polyhaven.com) | CC0 1.0 | **Integrado** | 10 texturas 1K para el escenario, ver `assets/textures/world/CREDITS.md`. |

No se integra ningún modelo humano realista en esta etapa porque ninguno de los candidatos verificados es a la vez gratuito/CC0, descargable sin cuenta y un soldado WWII completo con rig y clips de apuntado/recarga; se documenta como tarea pendiente con criterios de aceptación.

### Defectos concretos detectados (para corregir en esta etapa)
1. **Personajes**: estilo chibi; sin clip `Aim`/`Reload`/`Crouch`; `Attack` y `Hit` desaprovechados; transiciones de animación secas (sin crossfade); sin reacción al recibir daño ni destello.
2. **Jugador**: movimiento sin inercia, sin salto, sin paso firme, sin respuesta al daño, sin opciones de sensibilidad/bob.
3. **Arma**: silueta irreconocible, una sola arma, sin modelos de Kar98k/Garand/MP40/pistola/granada, recarga solo numérica, sin retroceso, sin mira, sin sonido ni impactos.
4. **Escenario**: cubos lisos, sin texturas ni arquitectura, sin cobertura variada, sin profundidad atmosférica.
5. **Combate**: sin feedback (sonido, chispas/polvo, hitmarker, muerte celebrada), sin granadas, sin respuesta visual de enemigos.
6. **Rendimiento**: sin perfil escalable ni medición a 960×540.

### Plan de ejecución y criterios de aceptación
- Fase 1-2: clips `Attack`→aim/fire y `Hit`→reacción en `CharacterAdapter`, crossfade, `State.HIT`, `play_fire()`, registro de limitaciones y demo con aliado provisional.
- Fase 3-4: reescritura de `player.gd` + `WeaponSystem` + `WeaponModels` (Kar98k, M1 Garand, MP40, pistola, granada), recarga animada por arma, M1 Garand con clip en bloque y "ping" histórico, retroceso con recuperación, ADS, salto, bob/sway configurable, pasos.
- Fase 5: `LevelBuilder` modular con geometría fusionada por material (pocas draw calls), texturas CC0 1K, fachadas con ventanas/puertas/tejados, ruinas, sacos, barricadas, vehículo destruido, vegetación, niebla y luz cálida.
- Fase 6: `SFX` procedural ampliado (disparos por arma, bolt, ping Garand, impactos, pasos, explosión, viento), partículas de impacto y boca de fuego, hitmarker, viñeta de daño, feedback de baja.
- Fase 7: banco a 1280×720 y 960×540; comparar con línea base.
- Fase 8-9: escenas de demostración de personajes y calle jugable, capturas reales de Godot 4.8, pruebas automatizadas nuevas sin romper las anteriores, informe final.

## Registro de avance
(se completa al final de la etapa)
