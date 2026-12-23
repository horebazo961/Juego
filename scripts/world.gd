extends Node3D
## Mundo jugable de WWII Combat.
## Usa el nivel modular (LevelBuilder), el jugador con armamento 3D (WeaponSystem)
## y el HUD nuevo (GameHUD) de la Etapa 08.2/09. Misiones y spawns se conservan.
const PLAYER=preload("res://scripts/player.gd")
const ENEMY=preload("res://scripts/enemy.gd")
const MISSIONS=[
    ["PUEBLO EN RUINAS",4],["CARRETERA CORTADA",5],
    ["PUESTO AVANZADO",6],["BARRIO INDUSTRIAL",7],
    ["LÍNEA DEFENSIVA",8],["ÚLTIMO SECTOR",10]
]
var player
var hud
var remaining=0
var mission=0
var complete=false
var is_paused=false
var campaign_done=false

func _ready():
    randomize()
    _level()
    player=PLAYER.new()
    player.position=Vector3(0,0.05,19)
    add_child(player)
    player.died.connect(_dead)
    _hud()
    _ambience()
    _start_mission(0)

## Ambiente de guerra: viento en bucle y batalla lejana (ráfagas y explosiones).
func _ambience():
    var wind=AudioStreamPlayer.new()
    var stream=SFX.ambient()
    stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
    wind.stream=stream
    wind.volume_db=-20.0
    add_child(wind)
    wind.play()
    var battle=AudioStreamPlayer.new()
    battle.name="BatallaLejana"
    add_child(battle)
    var timer=Timer.new()
    timer.wait_time=randf_range(3.0,7.0)
    timer.timeout.connect(func():
        battle.stream=SFX.gunshot("explosion") if randf()<0.35 else SFX.gunshot("rifle")
        battle.pitch_scale=randf_range(0.55,0.8)
        battle.volume_db=randf_range(-26.0,-16.0)
        battle.play()
        timer.wait_time=randf_range(3.0,7.0))
    add_child(timer)
    timer.start()

func _level():
    var level=LevelBuilder.new()
    level.name="Nivel"
    add_child(level)
    level.build()

func _hud():
    hud=GameHUD.new()
    # El HUD sigue funcionando aunque el árbol esté en pausa.
    hud.process_mode=Node.PROCESS_MODE_ALWAYS
    add_child(hud)
    hud.bind_player(player)

func _start_mission(index):
    mission=index
    complete=false
    var data=MISSIONS[mission]
    remaining=data[1]
    hud.set_mission_title("OPERACIÓN %02d — %s"%[mission+1,data[0]])
    hud.set_objective("OBJETIVO: ELIMINA A TODOS (%d)"%remaining)
    hud.show_banner("OPERACIÓN EN CURSO")
    for i in range(remaining):
        var e=ENEMY.new()
        # Colocados dentro de la calle (STREET_HALF = 5.4), delante del jugador.
        var x=(float(i%3)-1.0)*3.2
        var z=-8.0-float(i%5)*4.0-float(i/5)*1.5
        e.position=Vector3(x,0.05,z)
        e.player=player
        e.eliminated.connect(_enemy_killed)
        add_child(e)

func _enemy_killed():
    if complete: return
    remaining-=1
    hud.set_objective("ENEMIGOS RESTANTES: %d"%remaining)
    if remaining<=0:
        complete=true
        if mission>=MISSIONS.size()-1:
            campaign_done=true
            hud.show_banner("CAMPAÑA COMPLETADA — PULSA F5 PARA VOLVER A JUGAR")
        else:
            hud.show_banner("SECTOR ASEGURADO — PULSA N PARA CONTINUAR")

func _dead():
    hud.show_banner("HAS CAÍDO — PULSA F5 PARA REINICIAR", Color(0.9,0.25,0.2), 999.0)
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _toggle_pause():
    is_paused=not is_paused
    get_tree().paused=is_paused
    if is_paused:
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        hud.show_banner("PAUSA — ESC PARA SEGUIR", Color(0.95,0.92,0.82), 999.0)
    else:
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
        hud.clear_banner()

func _unhandled_input(e):
    if not (e is InputEventKey and e.pressed and not e.echo):
        return
    if e.keycode==KEY_F5:
        get_tree().paused=false
        get_tree().reload_current_scene()
    elif e.keycode==KEY_ESCAPE:
        _toggle_pause()
    elif e.keycode==KEY_N and complete and not campaign_done:
        _start_mission(mission+1)
