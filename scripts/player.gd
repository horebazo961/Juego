extends CharacterBody3D
signal health_changed(value)
signal ammo_changed(current, reserve)
signal died
signal damaged(amount)
signal hit_confirmed(killed)
signal weapon_changed(display_name)
signal notice(text)
var health := 100
var max_health := 100
var ammo := 30
var reserve_ammo := 150
## Cámara 360°: cam_pivot gira en yaw SIN límite; head solo inclina (pitch acotado).
var cam_pivot: Node3D
var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var weapon: Node3D
var muzzle: OmniLight3D
var cooldown := 0.0
var reloading := false
var bob := 0.0
## Sistema de armas 3D de la Etapa 09 (vive como hijo de la cámara).
var weapon_system: WeaponSystem
var weapon_name := ""
## Etapa 11: inventario, mejoras y objetos cercanos.
var inventory := Inventory.new()
var nearby_pickups: Array = []
## Etapa 16: enlace al estado de supervivencia (necesidades, inventario propio).
var survival_link = null
## Evita repetir el golpe fuerte mientras se mantiene F (Etapa 20).
var _heavy_held := false
## Etapa 14: brazos visibles en primera persona.
var fp_arms: FirstPersonArms
## Etapa 15: cuerpo humanoide en tercera persona (oculto a la cámara FPS).
var body: PlayerBody
var _sfx: AudioStreamPlayer
var _step_accum := 0.0
## Rayo que evita que la cámara atraviese muros (se pega a la pared si hay una detrás).
var _cam_ray: RayCast3D
var _cam_base_z := 0.12
## Inmersión de cámara: inclinación lateral (lean) y hundimiento al aterrizar.
var _cam_roll := 0.0
var _land_dip := 0.0
var _was_on_floor := true
## Cámara 360°: el yaw gira sin límite sobre el jugador; el pitch (cabeza) está acotado.
@export var yaw_speed_multiplier := 1.0
@export var pitch_min_deg := -85.0
@export var pitch_max_deg := 85.0
## Sensibilidad: única fuente de verdad = GameSettings (persistente en user://settings.cfg).
## X horizontal, Y vertical (multiplicador) y multiplicador al apuntar (ADS).
var mouse_sensitivity := 0.0024
@export var sens_y_multiplier := 0.85
@export var ads_sens_multiplier := 0.65
## Suavizado opcional del ratón: 0.0 = respuesta directa (por defecto, sin retraso).
@export var look_smoothing := 0.0
## Aceleración del movimiento (interpolación de velocidad).
@export var ground_accel := 14.0
@export var air_accel := 4.0
@export var walk_speed := 5.0
@export var sprint_speed := 7.5
## Salto con coyote time (se puede saltar justo tras dejar el borde) y buffer.
@export var jump_velocity := 5.4
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.12
## Agacharse: altura de cápsula y de cámara reducidas.
@export var crouch_speed := 2.4
var crouching := false
## Si otro sistema (modo supervivencia) genera los pasos por material.
var mute_footsteps := false
var _coyote := 0.0
var _jump_buffer := 0.0
var _col: CollisionShape3D
var _cap: CapsuleShape3D
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const STAND_EYE := 1.62
const CROUCH_EYE := 1.02

func _ready():
	GameSettings.load_settings()
	mouse_sensitivity=GameSettings.mouse_sensitivity
	for pair in [["move_forward",KEY_W],["move_back",KEY_S],["move_left",KEY_A],["move_right",KEY_D],["sprint",KEY_SHIFT],["reload",KEY_R],["jump",KEY_SPACE],["crouch",KEY_CTRL],["interact",KEY_E]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var ev=InputEventKey.new()
			ev.physical_keycode=pair[1]
			InputMap.action_add_event(pair[0],ev)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var mb=InputEventMouseButton.new()
		mb.button_index=MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire",mb)
	_col=CollisionShape3D.new()
	_cap=CapsuleShape3D.new()
	_cap.radius=0.36
	_cap.height=STAND_HEIGHT
	_col.shape=_cap
	_col.position.y=0.9
	add_child(_col)
	# Jerarquía de cámara 360°: cam_pivot (yaw ilimitado) -> head (pitch acotado) -> cámara.
	cam_pivot=Node3D.new()
	cam_pivot.name="CamPivot"
	add_child(cam_pivot)
	head=Node3D.new()
	head.name="Head"
	head.position.y=1.62
	cam_pivot.add_child(head)
	camera=Camera3D.new()
	camera.current=true
	camera.fov=GameSettings.fov
	camera.position.z=_cam_base_z
	head.add_child(camera)
	# Rayo hacia atrás: si hay un muro detrás de la cabeza, la cámara se adelanta.
	_cam_ray=RayCast3D.new()
	_cam_ray.target_position=Vector3(0,0,_cam_base_z+0.1)
	_cam_ray.collision_mask=1
	_cam_ray.enabled=true
	_cam_ray.exclude_parent=true
	head.add_child(_cam_ray)
	ray=RayCast3D.new()
	ray.target_position=Vector3(0,0,-100)
	camera.add_child(ray)
	# Etapa 09: armamento 3D real en lugar de la pistola procedural de cajas.
	weapon_system=WeaponSystem.new()
	weapon_system.name="WeaponSystem"
	camera.add_child(weapon_system)
	weapon_system.setup(camera,self)
	weapon_system.ammo_changed.connect(func(a,r): ammo_changed.emit(a,r))
	weapon_system.weapon_changed.connect(func(n): weapon_name=n; weapon_changed.emit(n))
	weapon_system.hit_confirmed.connect(func(k): hit_confirmed.emit(k))
	weapon_system.reload_started.connect(func(_d): reloading=true)
	weapon_system.reload_finished.connect(func(): reloading=false)
	# Etapa 14: brazos en primera persona pegados al modelo del arma.
	fp_arms=FirstPersonArms.new()
	fp_arms.name="BrazosPrimeraPersona"
	camera.add_child(fp_arms)
	fp_arms.setup(camera,weapon_system)
	# Etapa 15: cuerpo humanoide completo, sincronizado con la cámara pero invisible
	# para ella (la cámara FPS no depende de las animaciones del cuerpo).
	body=PlayerBody.new()
	body.name="CuerpoDelJugador"
	add_child(body)
	body.setup(self,camera)
	_sfx=AudioStreamPlayer.new()
	_sfx.bus="Master"
	add_child(_sfx)
	health_changed.emit(health)
	ammo_changed.emit(ammo,reserve_ammo)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e):
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT:
		if weapon_system and weapon_system.is_armed(): weapon_system.set_ads(e.pressed)
		elif survival_link != null: survival_link.set_block(e.pressed)
	elif e is InputEventKey and e.pressed and not e.echo:
		if weapon_system and e.keycode>=KEY_1 and e.keycode<=KEY_5 and not (survival_link != null and survival_link.is_panel_open()):
			weapon_system.select_weapon(e.keycode-KEY_1)
		elif weapon_system and e.keycode==KEY_G:
			weapon_system.quick_throw()
		elif e.keycode==KEY_E:
			# Etapa 20: en supervivencia, E abre/cierra el inventario interactivo.
			if survival_link != null:
				survival_link.toggle_inventory()
			else:
				try_interact()
		elif e.keycode==KEY_F6 or e.keycode==KEY_F7:
			# Sensibilidad X/Y persistente (única fuente: GameSettings).
			var factor:=1.1 if e.keycode==KEY_F6 else 1.0/1.1
			GameSettings.mouse_sensitivity=clampf(GameSettings.mouse_sensitivity*factor,GameSettings.SENS_MIN,GameSettings.SENS_MAX)
			mouse_sensitivity=GameSettings.mouse_sensitivity
			GameSettings.save_settings()
			notice.emit("SENSIBILIDAD %.4f"%mouse_sensitivity)
	elif e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and health>0:
		apply_look(e.relative)


## Aplica el desplazamiento relativo del ratón a la cámara.
## Yaw: acumulativo y sin límites (360°, 720°, 1080°...). Pitch: acotado. Sin suavizado por defecto.
func apply_look(relative: Vector2) -> void:
	if health<=0 or cam_pivot==null or head==null: return
	var sens:=mouse_sensitivity
	if weapon_system and weapon_system.is_ads():
		sens*=ads_sens_multiplier
	# Yaw horizontal: no hay clamp ni envoltorio de ángulo.
	cam_pivot.rotation.y-=relative.x*sens*yaw_speed_multiplier
	# Pitch vertical: clamp a los límites configurados.
	head.rotation.x=clampf(head.rotation.x-relative.y*sens*sens_y_multiplier,deg_to_rad(pitch_min_deg),deg_to_rad(pitch_max_deg))
	if weapon_system:
		weapon_system.add_look_input(relative)

func _physics_process(delta):
	if health<=0: return
	cooldown=maxf(0,cooldown-delta)

	# --- Colisión de cámara con muros: si hay pared detrás, se adelanta ---
	if _cam_ray:
		_cam_ray.force_raycast_update()
		if _cam_ray.is_colliding():
			var hit:=_cam_ray.get_collision_point()
			var back:=head.to_local(hit).z
			camera.position.z=clampf(back-0.06,0.02,_cam_base_z)
		else:
			camera.position.z=_cam_base_z

	# --- Movimiento con aceleración interpolada y colisión deslizante ---
	if not is_on_floor(): velocity.y-=18*delta
	else: velocity.y=-0.15

	# Coyote time y buffer de salto.
	_coyote = coyote_time if is_on_floor() else maxf(0.0, _coyote - delta)
	_jump_buffer = jump_buffer_time if Input.is_action_just_pressed("jump") else maxf(0.0, _jump_buffer - delta)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0

	# Agacharse: cápsula y cámara bajan; no se puede levantar bajo un techo.
	crouching = Input.is_action_pressed("crouch")
	if not crouching and _cap.height < STAND_HEIGHT - 0.01:
		# Comprueba si hay espacio para levantarse.
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), global_position + Vector3(0, STAND_HEIGHT + 0.2, 0))
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			crouching = true
	var target_h := CROUCH_HEIGHT if crouching else STAND_HEIGHT
	_cap.height = lerpf(_cap.height, target_h, clampf(delta * 10.0, 0.0, 1.0))
	_col.position.y = _cap.height * 0.5
	head.position.y = lerpf(head.position.y, CROUCH_EYE if crouching else STAND_EYE, clampf(delta * 10.0, 0.0, 1.0))

	var v=Input.get_vector("move_left","move_right","move_forward","move_back")
	# El movimiento sigue el yaw de la cámara (360°), no la rotación del cuerpo.
	var yaw_basis:=Basis(Vector3.UP,cam_pivot.rotation.y)
	var dir=(yaw_basis*Vector3(v.x,0,v.y)).normalized()
	var sprinting=Input.is_action_pressed("sprint") and not crouching
	var speed:=crouch_speed if crouching else (sprint_speed if sprinting else walk_speed)
	var target: Vector3=dir*speed
	var accel:=ground_accel if is_on_floor() else air_accel
	var k:=clampf(accel*delta,0.0,1.0)
	velocity.x=lerpf(velocity.x,target.x,k)
	velocity.z=lerpf(velocity.z,target.z,k)
	if dir: bob+=delta*9
	var fall_speed:=velocity.y
	move_and_slide()
	# Cuerpo en tercera persona: sigue el yaw de la cámara y el movimiento real.
	if body: body.sync(delta)

	# --- Inmersión de cámara: inclinación al desplazarse y hundimiento al caer ---
	if is_on_floor() and not _was_on_floor:
		_land_dip=clampf(-fall_speed*0.012,0.0,0.12)
	_was_on_floor=is_on_floor()
	_land_dip=move_toward(_land_dip,0.0,delta*0.55)
	_cam_roll=lerpf(_cam_roll,-v.x*0.028,clampf(delta*6.0,0.0,1.0))
	camera.rotation.z=_cam_roll
	camera.position.y=-_land_dip

	# Pasos: sonido cada ~2 m recorridos en el suelo.
	var hspeed:=Vector2(velocity.x,velocity.z).length()
	if is_on_floor() and hspeed>0.5 and not mute_footsteps:
		_step_accum+=hspeed*delta
		if _step_accum>2.0:
			_step_accum=0.0
			_sfx.stream=SFX.footstep()
			_sfx.pitch_scale=randf_range(0.88,1.12)
			_sfx.volume_db=-14.0
			_sfx.play()
	if weapon_system:
		weapon_system.set_motion(hspeed,is_on_floor(),sprinting,delta)
		# FOV: ADS del arma, algo más abierto al esprintar; siempre interpolado.
		var target_fov: float = weapon_system.get_ads_fov() if weapon_system.is_ads() else (82.0 if sprinting and hspeed>1.0 else 78.0)
		camera.fov=lerpf(camera.fov,target_fov,clampf(delta*8.0,0.0,1.0))
		if Input.is_action_just_pressed("fire") or (Input.is_action_pressed("fire") and weapon_system.is_automatic()):
			if weapon_system.is_armed():
				weapon_system.try_fire()
			elif survival_link != null and Input.is_action_just_pressed("fire"):
				survival_link.melee_attack(false)
		if Input.is_action_just_pressed("reload"):
			weapon_system.start_reload()
		# Golpe fuerte sin arma (tecla F).
		if survival_link != null and not weapon_system.is_armed() and Input.is_key_pressed(KEY_F) and not _heavy_held:
			_heavy_held = true
			survival_link.melee_attack(true)
		elif not Input.is_key_pressed(KEY_F):
			_heavy_held = false

func shoot():
	if weapon_system: weapon_system.try_fire()

func reload_gun():
	if weapon_system: weapon_system.start_reload()

func take_damage(amount, _hit_position=null):
	if health<=0: return
	health=maxi(0,health-amount)
	health_changed.emit(health)
	damaged.emit(amount)
	if _sfx:
		_sfx.stream=SFX.mech("hurt")
		_sfx.pitch_scale=1.0
		_sfx.volume_db=-6.0
		_sfx.play()
	if health==0:
		# Cuerpo en tercera persona: animación de muerte + cámara de muerte.
		if body: body.enter_death_view()
		died.emit()

func is_dead() -> bool:
	return health<=0


# ---------------------------------------------------------------------------
# Etapa 11: suministros e inventario
# ---------------------------------------------------------------------------

## Un Pickup entra en rango (lo llama su Area3D).
func register_pickup(pickup: Pickup) -> void:
	if pickup == null or nearby_pickups.has(pickup):
		return
	nearby_pickups.append(pickup)


func unregister_pickup(pickup: Pickup) -> void:
	nearby_pickups.erase(pickup)


## Objeto recogible más cercano que siga disponible (o null).
func nearest_pickup() -> Pickup:
	var best: Pickup = null
	var best_d := INF
	for p in nearby_pickups:
		if not is_instance_valid(p) or not (p as Pickup).available:
			continue
		var d := global_position.distance_to((p as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


## Texto del indicador de interacción del HUD (vacío si no hay nada cerca).
func get_interaction_text() -> String:
	var p := nearest_pickup()
	return "" if p == null else p.get_prompt()


## Tecla E: recoge el objeto más cercano si el efecto se puede aplicar.
func try_interact() -> bool:
	# En el modo supervivencia la interacción la resuelve su enlace.
	if survival_link != null and survival_link.try_interact():
		return true
	var p := nearest_pickup()
	if p == null:
		return false
	if not _apply_pickup(p):
		return false
	p.consume()
	unregister_pickup(p)
	return true


func _apply_pickup(p: Pickup) -> bool:
	var kind := int(p.data.get("kind", ItemDB.Kind.SUPPLY))
	match kind:
		ItemDB.Kind.HEALTH:
			if health >= max_health:
				notice.emit("SALUD COMPLETA")
				return false
			var healed := heal(int(p.data.get("amount", 25)))
			notice.emit("+%d SALUD" % healed)
			return healed > 0
		ItemDB.Kind.AMMO:
			if weapon_system == null:
				return false
			var added := weapon_system.add_reserve(String(p.data.get("weapon", "kar98k")), int(p.data.get("amount", 0)))
			if added <= 0:
				notice.emit("MUNICIÓN AL MÁXIMO")
				return false
			notice.emit("+%d MUNICIÓN" % added)
			return true
		ItemDB.Kind.GRENADE:
			if weapon_system == null:
				return false
			var g := weapon_system.add_grenade_ammo(int(p.data.get("amount", 1)))
			if g <= 0:
				notice.emit("GRANADAS AL MÁXIMO")
				return false
			notice.emit("+%d GRANADAS" % g)
			return true
		ItemDB.Kind.UPGRADE:
			var up := String(p.data.get("upgrade", ""))
			if not inventory.add_upgrade(up):
				notice.emit("MEJORA AL MÁXIMO")
				return false
			if weapon_system:
				weapon_system.apply_upgrade(up)
			notice.emit("MEJORA: " + String(WeaponStats.UPGRADES.get(up, {}).get("name", up)))
			return true
		ItemDB.Kind.SUPPLY:
			_apply_supply_crate()
			return true
	return false


func _apply_supply_crate() -> void:
	if health < max_health:
		heal(30)
	if weapon_system:
		weapon_system.add_reserve(weapon_system.get_weapon_id(), 20)
		weapon_system.add_grenade_ammo(1)
	notice.emit("CAJA DE SUMINISTROS")


## Cura sin superar la salud máxima. Devuelve la cantidad curada realmente.
func heal(amount: int) -> int:
	if amount <= 0 or health <= 0:
		return 0
	var before := health
	health = mini(max_health, health + amount)
	if health != before:
		health_changed.emit(health)
	return health - before
