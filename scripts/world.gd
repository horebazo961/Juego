extends Node3D
const PLAYER=preload("res://scripts/player.gd")
const ENEMY=preload("res://scripts/enemy.gd")
const MISSIONS=[
    ["PUEBLO EN RUINAS",4],["CARRETERA CORTADA",5],
    ["PUESTO AVANZADO",6],["BARRIO INDUSTRIAL",7],
    ["LÍNEA DEFENSIVA",8],["ÚLTIMO SECTOR",10]
]
var player
var remaining=0
var mission=0
var complete=false
var title_label: Label
var health_label: Label
var ammo_label: Label
var objective_label: Label
var message_label: Label

func _ready():
    randomize()
    _environment()
    _level()
    player=PLAYER.new()
    player.position=Vector3(0,0.05,19)
    add_child(player)
    player.health_changed.connect(func(v): health_label.text="SALUD %d"%v)
    player.ammo_changed.connect(func(a,r): ammo_label.text="MUNICIÓN %d / %d"%[a,r])
    player.died.connect(_dead)
    _hud()
    _start_mission(0)

func _mat(c):
    var m=StandardMaterial3D.new()
    m.albedo_color=c
    return m
func _block(pos,size,mat):
    var body=StaticBody3D.new()
    body.position=pos
    var mesh=MeshInstance3D.new()
    var box=BoxMesh.new()
    box.size=size
    mesh.mesh=box
    mesh.material_override=mat
    body.add_child(mesh)
    var col=CollisionShape3D.new()
    var shape=BoxShape3D.new()
    shape.size=size
    col.shape=shape
    body.add_child(col)
    add_child(body)
func _environment():
    var we=WorldEnvironment.new()
    var env=Environment.new()
    env.background_mode=Environment.BG_SKY
    var sky=Sky.new()
    var sm=ProceduralSkyMaterial.new()
    sm.sky_top_color=Color(0.15,0.21,0.25)
    sm.sky_horizon_color=Color(0.66,0.61,0.49)
    sm.ground_bottom_color=Color(0.1,0.12,0.1)
    sky.sky_material=sm
    env.sky=sky
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color(0.62,0.61,0.52)
    env.ambient_light_energy=0.7
    we.environment=env
    add_child(we)
    var sun=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-43,-31,0)
    sun.shadow_enabled=true
    add_child(sun)
func _level():
    var earth=_mat(Color(0.27,0.26,0.21))
    var stone=_mat(Color(0.36,0.37,0.34))
    var plaster=_mat(Color(0.47,0.43,0.35))
    var wood=_mat(Color(0.23,0.15,0.08))
    _block(Vector3(0,-0.35,0),Vector3(70,0.7,70),earth)
    _block(Vector3(0,2,-27),Vector3(56,4,1.1),plaster)
    _block(Vector3(-27,2,0),Vector3(1.1,4,56),plaster)
    _block(Vector3(27,2,0),Vector3(1.1,4,56),plaster)
    _block(Vector3(0,2,27),Vector3(56,4,1.1),plaster)
    _block(Vector3(-11,1.7,-13),Vector3(10,3.4,9),stone)
    _block(Vector3(12,1.9,-15),Vector3(10,3.8,9),plaster)
    _block(Vector3(-13,1.5,11),Vector3(9,3,8),plaster)
    _block(Vector3(13,1.6,12),Vector3(10,3.2,8),stone)
    _block(Vector3(-2.5,0.8,-7),Vector3(5,1.6,0.7),stone)
    _block(Vector3(5.5,0.75,7),Vector3(4.5,1.5,0.7),stone)
    _block(Vector3(-17,0.7,0),Vector3(3,1.4,2),wood)
    _block(Vector3(17,0.7,-3),Vector3(3,1.4,2),wood)
    _block(Vector3(1,0.6,17),Vector3(2.2,1.2,1.4),wood)
    for i in range(25):
        var x=randf_range(-22,22)
        var z=randf_range(-23,23)
        if absf(x)<4.7 or absf(z)<3.5: continue
        var size=Vector3(randf_range(.35,1.2),randf_range(.25,.85),randf_range(.35,1.1))
        _block(Vector3(x,size.y/2,z),size,stone)
func _hud():
    var layer=CanvasLayer.new()
    add_child(layer)
    var root=Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)
    title_label=_label(root,"WWII COMBAT | LEGACY EDITION",Vector2(22,16),20)
    health_label=_label(root,"SALUD 100",Vector2(22,52),18)
    ammo_label=_label(root,"MUNICIÓN 30 / 150",Vector2(22,80),18)
    objective_label=_label(root,"OBJETIVO",Vector2(22,112),16)
    message_label=_label(root,"WASD MOVER · RATÓN MIRAR · CLIC DISPARAR · R RECARGAR",Vector2(22,-38),14)
    message_label.anchor_top=1
    message_label.anchor_bottom=1
    var cross=Label.new()
    cross.text="+"
    cross.add_theme_font_size_override("font_size",30)
    cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    root.add_child(cross)
func _label(parent,text_value,pos,size):
    var l=Label.new()
    l.text=text_value
    l.position=pos
    l.add_theme_font_size_override("font_size",size)
    l.add_theme_color_override("font_color",Color(.95,.92,.82))
    parent.add_child(l)
    return l
func _start_mission(index):
    mission=index
    complete=false
    var data=MISSIONS[mission]
    title_label.text="WWII COMBAT | OPERACIÓN %02d — %s"%[mission+1,data[0]]
    remaining=data[1]
    objective_label.text="OBJETIVO: ELIMINA A TODOS (%d)"%remaining
    message_label.text="OPERACIÓN EN CURSO"
    for i in range(remaining):
        var e=ENEMY.new()
        var side=-1.0 if i%2==0 else 1.0
        e.position=Vector3(side*(7.0+(i%3)*4.0),0.05,-15.0-float(i/2)*3.0)
        e.player=player
        e.eliminated.connect(_enemy_killed)
        add_child(e)
func _enemy_killed():
    if complete: return
    remaining-=1
    objective_label.text="ENEMIGOS RESTANTES: %d"%remaining
    if remaining<=0:
        complete=true
        message_label.text="SECTOR ASEGURADO — PULSA N PARA CONTINUAR"
func _dead():
    message_label.text="HAS CAÍDO — PULSA F5 PARA REINICIAR"
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func _unhandled_input(e):
    if e is InputEventKey and e.pressed and e.keycode==KEY_N and complete:
        if mission<MISSIONS.size()-1:
            _start_mission(mission+1)
        else:
            get_tree().reload_current_scene()
