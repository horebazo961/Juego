# ETAPA 19 — INFORME FINAL
## Supervivencia avanzada, traición, infección e inventario (base multijugador)

- **Rama:** `feature/etapa-19-survival-multiplayer-foundation` (sobre `4cd272a` de la Etapa 18)
- **Motor:** Godot 4.8-stable · GL Compatibility · 1280×720
- **Lenguaje:** GDScript
- **Arquitectura:** ver `docs/ETAPA_19_ARQUITECTURA.md`
- **Hardware de referencia:** AMD Radeon R7 M440, Intel HD 620, 4 GB RAM

---

## 1. Archivos modificados

| Archivo | Cambio |
|---|---|
| `scripts/survival/survivor_manager.gd` | El jugador empieza con inventario vacío |
| `scripts/survival/relationship_system.gd` | Estados explícitos, causas registradas, traición dirigida |
| `scripts/survival/match_manager.gd` | Orquesta infección, mutantes, inventario interactivo y loot cercano |
| `scripts/survival/mutant_entity.gd` | Identidad de cadena y mordida conectada a la infección |
| `scripts/survival/loot_registry.gd` | `drop_item()`: soltar objetos al mundo |
| `scripts/survival/survival_hud.gd` | Inventario interactivo con botones + clasificación de mutantes en pausa |
| `scripts/character/player_body.gd` | Visual del arma enganchada a la mano |
| `scripts/survival/survival_world.gd` | Refresco de la visual del arma al cambiar el inventario |
| `README.md` | Estado y suites actualizados |

## 2. Archivos nuevos

| Archivo | Contenido |
|---|---|
| `scripts/survival/infection_system.gd` | Infección por etapas, cadena de contagio, tratamiento, registro de propagación |
| `scripts/survival/mutant_stats.gd` | Estadísticas y clasificación por eventos únicos |
| `scripts/survival/inventory_actions.gd` | Modelo puro de acciones contextuales del inventario |
| `scripts/weapons/weapon_model_db.gd` | Catálogo modelo GLB ↔ objeto de arma |
| `scripts/weapons/weapon_visual.gd` | Representación del arma separada de su lógica |
| `scripts/net/network_contract.gd` | Interfaces y autoridad para el futuro multijugador |
| `tools/blender/build_weapons.py` | Producción del arma en Blender |
| `assets/weapons/survivor_rifle.glb` + `source/` | Arma de validación y su fuente `.blend` |
| `tools/capture_etapa19.gd` | Capturas reales de inventario y pausa |
| `tests/test_etapa_19.gd` | Suite de la etapa (76 pruebas) |
| `docs/ETAPA_19_ARQUITECTURA.md` | Diagrama y diseño de sistemas |
| `docs/ETAPA_19_INFORME_FINAL.md` | Este informe |

## 3. Arquitectura anterior y nueva

**Antes:** supervivencia con inventario, relaciones, puntuación, fabricación y
módulos de armas (Etapa 16-18). El jugador empezaba con objetos. La infección era
un valor numérico en `SurvivalNeeds`. El inventario del HUD era solo informativo.
El jugador usaba el modelo del Rifleman con el arma incluida en la malla.

**Ahora:** los mismos sistemas ampliados con componentes puros y serializables:
infección con cadena, estados de relación con causa, estadísticas de mutantes,
acciones de inventario ejecutables y visual de arma independiente. Ver
`docs/ETAPA_19_ARQUITECTURA.md` para el diagrama.

## 4. Funcionalidades implementadas

- **Inicio sin recursos:** inventario vacío, sin arma, munición ni medicinas; todo sale del loot del mundo.
- **Traición:** estados `NEUTRAL/ALLIED/SUSPICIOUS/HOSTILE/BETRAYED` derivados de valores, con causa obligatoria y registro; la IA reacciona (atacar/romper alianza).
- **Infección:** etapas, incubación, síntomas, transformación, tratamiento previo, cadena heredada y propagación NPC → mutante → NPC; registro de quién infectó a quién.
- **Puntuación de mutantes:** mordidas, infecciones, transformaciones y conversiones por eventos únicos; tabla de clasificación visible en la pausa.
- **Inventario funcional:** usar, equipar, desequipar, recargar, instalar módulo, soltar al mundo, info, recoger objetos cercanos y fabricar.
- **Armas:** el modelo visible (GLB) se sustituye sin tocar estadísticas ni disparo; primera arma completa producida con Blender. El sistema FPS queda conectado al inventario: sin arma equipada no hay arma (ni teclas que la regalen) y la munición se descuenta del inventario al disparar y recargar.
- **Red:** contrato de autoridad del servidor, sobre de mensaje y validación; sin multijugador real.

## 5. Funcionalidades pendientes

- Sincronización en red real (réplicas, servidor, transporte): solo existe el contrato.
- Brazos en primera persona independientes del cuerpo completo.
- Árbol de animaciones por estados nuevo (siguen los 7 clips del modelo base).
- Empaquetado de texturas PBR por arma y accesorios visuales (cargador, mira) como piezas separables.
- Contenedores saqueables como objetos físicos del mundo (hoy son puntos de loot).

## 6. Pruebas ejecutadas

`tests/test_etapa_19.gd` → **88/88 pasadas**.

| Bloque | Cobertura | Resultado |
|---|---|---|
| A. Inicio | inventario vacío, sin arma ni munición; loot en el mundo | PASS |
| B. Traición | aliado → traicionado → hostil, causa registrada, IA cambia de objetivo | PASS |
| C. Infección | mordida, infección, incubación, transformación, transmisión secundaria, no duplicado, tratamiento | PASS |
| D. Inventario | consumir, equipar, recargar, módulo, desequipar, soltar, fabricar, cercanos | PASS |
| E. Armas | modelo GLB real, sustitución, estabilidad de estadísticas, disparo, recarga, cambio | PASS |
| F. Arquitectura | separación estado/representación, sin dependencias circulares, contrato de red | PASS |

## 7. Logs de resultados

```
RESULTADO ETAPA 19: 88 pasadas, 0 fallidas
[INFO] partida con sistemas nuevos: 3.21 ms/frame; 8 NPC vivos, 4 mutantes
```

Regresión completa (12 suites, 726 pruebas):

| Suite | Resultado |
|---|---|
| 08.1 / 10 / 11 / 12 / 13 / 14 / 15 / 16 / 17 / 18 / 19 | todas en verde (101, 79, 53, 42, 44, 76, 54, 82, 79, 15, 88) |
| cámara 360 | **24/25 · 1 FAIL de microbenchmark** |

El fallo de cámara es `Rendimiento: menos de 50 us por evento de ratón`: midió
**50,01–68,24 µs** frente al presupuesto de 50 µs y **pasó en la misma sesión**
antes (25/25). Es una medición de tiempo límite sensible a la carga de la CPU;
no toca ningún código modificado en esta etapa.

## 8. Problemas detectados

- `//` no es comentario en Python: los scripts de Blender se validan ejecutándolos.
- El exportador glTF ignora cambios in situ sobre un datablock ya evaluado; hay
  que asignar un datablock nuevo (documentado en el pipeline).
- Godot intentó importar el `.blend` del arma y lo **eliminó** al no haber ruta de
  Blender configurada en headless: las fuentes van ahora en una carpeta con `.gdignore`.
- La medición de FPS en este portátil es ruidosa (ver §9).

## 9. Rendimiento medido

- Prueba interna (física, headless): **6,58 ms/frame** con 8 NPC y 4 mutantes.
- Benchmark real con ventana (`tools/benchmark_etapa17.gd`, R7 M440, 720p), dos ejecuciones:
  - inicio 16,7 FPS (60,04 ms) → tras 15 s **20,9 FPS** (47,78 ms), 278,2 MB;
  - inicio 20,1 FPS (49,68 ms) → tras 15 s **37,0 FPS** (27,03 ms), 147,2 MB.
- La variación entre ejecuciones es alta (también la memoria: 147–278 MB) y la
  medición anterior de la Etapa 18 fue 43,8–44,9 FPS. Con el código nuevo la
  mejor ejecución sostenida es **37 FPS**, por encima del objetivo de ~30 FPS,
  pero **no puedo afirmar que haya 0 regresión de rendimiento**: la medición no
  es concluyente en este hardware.

## 10. Compatibilidad con Godot 4.8

Verificada: todos los scripts compilan, los GLB se importan, la suite completa y
las capturas se ejecutan con `Godot_v4.8-stable_win64_console.exe`. Sin APIs
obsoletas ni dependencias externas nuevas.

## 11. Preparación real para multijugador

- **HECHO:** contrato de mensajes, política de autoridad por estado, canales,
  validación que rechaza comandos de cliente sobre estados autoritativos y
  estado serializable (`to_state`/`from_state`) en inventario, relaciones,
  infección, mutantes e inventario.
- **NO IMPLEMENTADO:** transporte, réplica de servidor, predicción/rollback,
  emparejamiento y persistencia. El juego sigue siendo local.

## 12. Instrucciones para la siguiente etapa

1. Implementar un servidor autoritativo mínimo que valide `NetworkContract`
   (posición predicha, inventario autoritativo) con dos clientes en LAN.
2. Migrar `SurvivalMatch` a un modo `dedicated` con RPC por canal.
3. Persistencia del mundo (loot recogido, cadáveres, mutantes) usando los
   `to_state()` ya existentes.
4. Completar el catálogo de armas con modelos GLB y accesorios visuales.
5. Revisar rendimiento con un perfil estable (misma temperatura y sin procesos
   de fondo) para poder afirmar o descartar regresiones.

---

## HECHO

- Inicio sin recursos, con loot real en el mundo (129 objetos en la partida de prueba).
- Estados de relación y traición con causa, respuesta de la IA verificada.
- Infección con cadena NPC → mutante → NPC y puntuación única de mutantes.
- Inventario interactivo (botones reales), fabricación y objetos cercanos.
- Arma con GLB real producido en Blender; cambio de modelo sin alterar la lógica.
- Contrato de red documentado y validado; estados serializables.
- **76 pruebas nuevas en verde** y capturas reales dentro del juego.

## PENDIENTE

- Red multijugador real (transporte, réplica, persistencia).
- Brazos en primera persona y más clips de animación.
- Accesorios visuales separables de las armas y texturas PBR por arma.

## NO VERIFICADO

- Regresión de rendimiento con certeza (mediciones ruidosas: 20,9–37,0 FPS).
- Calidad visual subjetiva de los personajes en movimiento.
- Comportamiento en red (no existe todavía).
- Hardware mínimo (Intel HD 620).
