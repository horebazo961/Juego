# assets/models — Modelos GLB para Etapa 08+

## Política de assets
- Solo modelos con licencia **CC0** o que permitan expresamente uso comercial + modificación.
- Nunca extraer assets de juegos comerciales.
- Documentar en el commit o en docs/ETAPA_08_PERSONAJES_GLB.md:
  - Nombre del recurso
  - Autor
  - URL original
  - Licencia exacta
  - Modificaciones realizadas (escala, limpieza de materiales, reducción de texturas, etc.)

## Convención de nombres de animación esperada
El CharacterAdapter busca (case-insensitive):
- idle
- walk
- death

Opcionalmente más adelante: run, aim, fire, reload, hit, crouch.

## Pipeline recomendado (low-spec)
1. Preferir ≤ 10k–15k triángulos por personaje.
2. Texturas ≤ 1024² (ideal 512² para Intel HD 620).
3. Un solo material por personaje cuando sea posible.
4. Exportar desde Blender como glTF Binary (.glb) con skinning, Y-up, Apply Transforms.
5. En Godot Import → Advanced: preservar nombres de hueso; activar compresión de animación si está disponible.

## Estado
Carpeta vacía a propósito. El sistema funciona con HumanoidRig hasta que se añada el primer GLB validado.
