# Licencias de audio

Estado: **todo el audio del juego es procedural y original**. No se ha
descargado ni integrado ningún archivo de audio de terceros, así que no hay
atribuciones externas pendientes.

## Cómo se genera

`scripts/audio/sfx.gd` (clase `SFX`) sintetiza en memoria, la primera vez que se
pide cada sonido, un `AudioStreamWAV` PCM 16 bits mono a 22050 Hz. No hay
ficheros `.wav`/`.ogg` en el repositorio. `scripts/audio/war_ambience.gd`
reproduce el ambiente con intervalos y tonos aleatorios.

## Registro de sonidos

| Nombre | Fuente | Autor | Licencia | Atribución | Uso |
|---|---|---|---|---|---|
| `SFX.gunshot("kar98k")` | Código del proyecto (`scripts/audio/sfx.gd`) | Equipo del proyecto | Original del proyecto | No requerida | Disparo del Kar98k |
| `SFX.gunshot("garand")` | Ídem | Ídem | Original del proyecto | No requerida | Disparo del M1 Garand |
| `SFX.gunshot("mp40")` | Ídem | Ídem | Original del proyecto | No requerida | Disparo de la MP40 |
| `SFX.gunshot("pistol")` | Ídem | Ídem | Original del proyecto | No requerida | Disparo de la M1911 |
| `SFX.gunshot("explosion")` | Ídem | Ídem | Original del proyecto | No requerida | Explosión cercana |
| `SFX.gunshot("artillery")` | Ídem | Ídem | Original del proyecto | No requerida | Artillería lejana |
| `SFX.gunshot("explosion_far")` | Ídem | Ídem | Original del proyecto | No requerida | Explosión lejana |
| `SFX.gunshot("burst_far")` | Ídem | Ídem | Original del proyecto | No requerida | Ráfaga lejana |
| `SFX.mech("bolt_open" / "bolt_back" / "bolt_forward" / "bolt_close")` | Ídem | Ídem | Original del proyecto | No requerida | Cerrojo del Kar98k |
| `SFX.mech("clip_in" / "clip_seat" / "ping")` | Ídem | Ídem | Original del proyecto | No requerida | Peine del Garand |
| `SFX.mech("mag_out" / "mag_in")` | Ídem | Ídem | Original del proyecto | No requerida | Cargadores MP40/M1911 |
| `SFX.mech("slide_back" / "slide_release")` | Ídem | Ídem | Original del proyecto | No requerida | Corredera de la M1911 |
| `SFX.mech("hit" / "kill" / "hurt" / "dry" / "throw")` | Ídem | Ídem | Original del proyecto | No requerida | Feedback de combate |
| `SFX.footstep()` | Ídem | Ídem | Original del proyecto | No requerida | Pasos |
| `SFX.ambient()` | Ídem | Ídem | Original del proyecto | No requerida | Viento en bucle |

## Política para futuros assets

Las carpetas `assets/audio/{weapons,reloads,explosions,ambience,foley,voices}`
están reservadas. Si en el futuro se integra audio externo:

1. Solo CC0, CC BY u otras licencias compatibles con la redistribución,
   verificadas individualmente.
2. Añadir una fila a la tabla con nombre, fuente original, URL, autor, licencia,
   atribución requerida y uso.
3. No integrar ningún archivo cuya licencia no se pueda comprobar.
