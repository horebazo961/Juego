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
**Ningún modelo militar WWII CC0 con skinning + animaciones ha sido incorporado todavía.**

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
