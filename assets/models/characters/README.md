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

## Estado actual (21-dic-2026)
**Incorporado el soldado Rifleman de Gobkit (CC0)**: primer GLB militar con skinning y animaciones integrado en el enemigo, con fallback procedural intacto.

## Registro de assets

| Campo | Valor |
|---|---|
| Archivo | `assets/models/characters/Rifleman.glb` (+ `Rifleman_Texture.png` extraída al importar) |
| Autor | Gobkit (gobkit.com) |
| URL original | https://gobkit.com/freebies/human004/Rifleman.glb — pack: https://gobkit.itch.io/gobkit-free-character-pack-vol-4 |
| Licencia | CC0 1.0 (uso comercial permitido, sin atribución) |
| Fecha de adquisición | 2026-12-21 |
| Clips incluidos | Idle · Walk · Run · Death (el pack trae además Hit · Attack · Special) |
| Esqueleto | Rig compartido del pack (retarget-friendly) |
| Modificaciones | Ninguna sobre el fichero. En el juego: escala ×13 y giro 180° (el original mira a +Z y está en centímetros) |
| Integración | `enemy.gd` → `adapter.setup(..., "res://assets/models/characters/Rifleman.glb")` |

Nota de importación: Godot 4.8 avisa `Sparse indices buffer view size did not exactly match the expected size` al importar el GLB; el modelo carga, se anima y se renderiza correctamente pese al aviso.

### Investigación realizada

| Candidato | Autor | Licencia | Skeleton + Anims | Uniforme militar WWII | Conclusión |
|-----------|-------|----------|------------------|-----------------------|------------|
| free-low-poly-characters-cc0 (hero/knight/pirate…) | Vuena | CC0 | Sí (Mixamo, idle/walk/run/death) | No (fantasy blocky) | Técnicamente excelente, temáticamente inadecuado |
| WW2 Panzergrenadier 2k | britdawgmasterfunk (Sketchfab) | Marcado CC0 | Sí (Mixamo) | Sí | Candidato fuerte (~27k tris) — requiere descarga manual y verificación de licencia en el sitio |
| Military RTS Character 1 | britdawgmasterfunk | CC0 | LOD | Moderno | Posible, no histórico |

### Acción requerida del desarrollador
1. Descargar un modelo militar CC0 verificado (preferir ≤15k tris y texturas ≤1024² para el hardware objetivo).
2. Colocarlo aquí con nombre claro, ej.: `axis_soldier_low.glb`.
3. Actualizar esta tabla y el path en `enemy.gd` o en la llamada a `adapter.setup(..., path)`.
4. Probar en `scenes/tests/character_glb_preview.tscn` y en `main.tscn`.

Hasta que exista el archivo, CharacterAdapter usa automáticamente el HumanoidRig procedural.
