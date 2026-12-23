# assets/models/characters — Soldados GLB (Etapa 08+)

## Política
Solo modelos con licencia **CC0** o equivalente que permita uso comercial + modificación sin restricción.
Documentar siempre en este archivo o en docs/ETAPA_08_PERSONAJES_GLB.md:

- Nombre del archivo
- Autor
- URL original
- Licencia exacta (texto o enlace)
- Número aproximado de triángulos
- Resolución de texturas
- Modificaciones realizadas (escala, limpieza, retarget, etc.)

## Estado actual (22-dic-2026)
**Etapa 08.1:** soldado **Rifleman de Gobkit (CC0)** incorporado, validado e integrado en los
enemigos AXIS de `main.tscn`. El fallback `HumanoidRig` sigue activo para facciones sin modelo.

**Etapa 14:** registro por facción y clase (`CharacterModelDB`), resolución de huesos por
pesos del skin (`BoneResolver`), anclaje del arma al hueso de la mano y máquina de estados
de 13 animaciones lógicas. Documentación completa en `docs/ETAPA_14_PERSONAJES_3D_REALISTAS.md`.

| Estado | Elemento |
|---|---|
| IMPLEMENTADO · INTEGRADO · PROBADO | `Rifleman.glb` como modelo AXIS de las 5 clases |
| IMPLEMENTADO · PROBADO | Mapeo de huesos por datos (cabeza, columna, manos) y arma anclada |
| IMPLEMENTADO · PROBADO | 13 estados lógicos con alternativas documentadas |
| PENDIENTE | Modelo aliado (ALLIED usa fallback procedural) |
| PENDIENTE | Variantes de malla por clase (hoy comparten Rifleman) |
| PENDIENTE | Clips `Aim`, `Crouch`, `Reload`, `Throw` propios |
| NO USADO | `ReconScout.glb`: mismo rig y clips, pero licencia no verificada

## Registro de assets

### `Rifleman.glb`

| Campo | Valor |
|---|---|
| Archivo | `assets/models/characters/Rifleman.glb` (+ `Rifleman_Texture.png` de apoyo) |
| Autor | Gobkit (gobkit.com) |
| URL original | https://gobkit.com/freebies/human004/Rifleman.glb — pack: https://gobkit.itch.io/gobkit-free-character-pack-vol-4 |
| Licencia | CC0 1.0 (uso comercial permitido, sin atribución) |
| Fecha de adquisición | 2026-12-21 |
| Tamaño | 534.200 bytes |
| Triángulos | 3.272 (medidos en Godot 4.8) |
| Materiales | 1 (atlas compartido del pack) |
| Texturas | `512 × 2048` px (1.048.576 px); supera los 1024 px de alto — PENDIENTE decidir recorte/reducción |
| Esqueleto | `Skeleton3D` con 13 huesos (rig compartido del pack) |
| Malla | 1 `MeshInstance3D` con `Skin` de 13 binds por nombre, todos resueltos; `SkeletonPath = ".."` |
| Clips en el GLB | Attack · Death · Hit · Idle · Run · Special · Walk |
| Clips mapeados en el juego | `idle→Idle` · `walk→Walk` · `run→Run` · `death→Death` |
| Sin clip | `aim` → alternativa `Idle` |
| Modificaciones | Ninguna sobre el fichero. En el juego: `glb_scale = 13.0` y `glb_yaw_offset = PI` (original en centímetros y mirando a +Z; el juego usa -Z como frente) |
| Integración | `enemy.gd` → `FACTION_MODELS[Faction.AXIS]` → `CharacterAdapter.setup(...)` |

Nota de importación: Godot 4.8 avisa `Sparse indices buffer view size did not exactly match the expected size`
al importar el GLB; el modelo carga, se anima y se renderiza correctamente pese al aviso.

### Investigación realizada

| Candidato | Autor | Licencia | Skeleton + Anims | Uniforme militar WWII | Conclusión |
|-----------|-------|----------|------------------|-----------------------|------------|
| Gobkit Free Character Pack Vol. 4 | Gobkit | CC0 1.0 | Sí (rig compartido, 7 clips) | Sí (estilizado low-poly) | **Elegido e integrado** (Rifleman) |
| free-low-poly-characters-cc0 (hero/knight/pirate…) | Vuena | CC0 | Sí (Mixamo, idle/walk/run/death) | No (fantasy blocky) | Técnicamente excelente, temáticamente inadecuado |
| WW2 Panzergrenadier 2k | britdawgmasterfunk (Sketchfab) | Marcado CC0 | Sí (Mixamo) | Sí | Candidato fuerte (~27k tris) — requiere descarga manual y verificación de licencia en el sitio |
| Military RTS Character 1 | britdawgmasterfunk | CC0 | LOD | Moderno | Posible, no histórico |

## Próximos assets (PENDIENTE)

1. Variante alemana del mismo pack Gobkit (Army Officer / Machine Gunner / Army Sniper) para
   misiones avanzadas; añadir su entrada en `FACTION_MODELS` o como modelo por enemigo.
2. Modelo aliado CC0 verificado (≤ 15k tris, texturas ≤ 1024²): colocarlo aquí y asignarlo a
   `Faction.ALLIED` en `enemy.gd`.
3. Documentar cada nuevo asset en esta tabla.
