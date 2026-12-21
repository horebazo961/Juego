extends CharacterBody3D
signal health_changed(value)
signal ammo_changed(current, reserve)
signal died
var health := 100
var ammo := 30
var reserve_ammo := 150
var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var weapon: Node3D
var muzzle: OmniLight3D
var cooldown := 0.0
var reloading := false
var bob := 0.0

func _ready():
	for pair in [["move_forward",KEY_W],["move_back",KEY_S],["move_left",KEY_A],["move_right",KEY_D],["sprint",KEY_SHIFT],["reload",KEY_R]]:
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
	var col=CollisionShape3D.new()
	var cap=CapsuleShape3D.new()
	cap.radius=0.36
	cap.height=1.8
	col.shape=cap
	col.position.y=0.9
	add_child(col)
	head=Node3D.new()
	head.position.y=1.62
	add_child(head)
	camera=Camera3D.new()
	camera.current=true
	camera.fov=78
	head.add_child(camera)
	ray=RayCast3D.new()
	ray.target_position=Vector3(0,0,-100)
	camera.add_child(ray)
	weapon=Node3D.new()
	weapon.position=Vector3(0.28,-0.25,-0.52)
	camera.add_child(weapon)
	_build_weapon()
	health_changed.emit(health)
	ammo_changed.emit(ammo,reserve_ammo)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _build_weapon():
	var steel=StandardMaterial3D.new()
	steel.albedo_color=Color(0.13,0.15,0.14)
	steel.metallic=0.55
	var wood=StandardMaterial3D.new()
	wood.albedo_color=Color(0.25,0.15,0.07)
	_box(weapon,Vector3.ZERO,Vector3(0.13,0.14,0.48),steel)
	_box(weapon,Vector3(0,0,0.34),Vector3(0.11,0.11,0.36),wood)
	_box(weapon,Vector3(0,0.09,-0.17),Vector3(0.04,0.03,0.38),steel)
	var barrel=MeshInstance3D.new()
	var cyl=CylinderMesh.new()
	cyl.top_radius=0.022
	cyl.bottom_radius=0.022
	cyl.height=0.58
	barrel.mesh=cyl
	barrel.rotation.x=PI/2
	barrel.position.z=-0.49
	barrel.material_override=steel
	weapon.add_child(barrel)
	muzzle=OmniLight3D.new()
	muzzle.light_color=Color(1,0.65,0.2)
	muzzle.omni_range=4
	muzzle.light_energy=0
	muzzle.position.z=-0.8
	weapon.add_child(muzzle)

func _box(parent,pos,size,mat):
	var m=MeshInstance3D.new()
	var b=BoxMesh.new()
	b.size=size
	m.mesh=b
	m.position=pos
	m.material_override=mat
	parent.add_child(m)

func _unhandled_input(e):
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and health>0:
		rotate_y(-e.relative.x*0.0021)
		head.rotate_x(-e.relative.y*0.0021)
		head.rotation.x=clamp(head.rotation.x,deg_to_rad(-85),deg_to_rad(85))

func _physics_process(delta):
	if health<=0: return
	cooldown=maxf(0,cooldown-delta)
	muzzle.light_energy=move_toward(muzzle.light_energy,0,delta*30)
	if not is_on_floor(): velocity.y-=18*delta
	else: velocity.y=-0.15
	var v=Input.get_vector("move_left","move_right","move_forward","move_back")
	var dir=(transform.basis*Vector3(v.x,0,v.y)).normalized()
	var speed=7.5 if Input.is_action_pressed("sprint") else 5.0
	if dir:
		velocity.x=dir.x*speed
		velocity.z=dir.z*speed
		bob+=delta*9
	else:
		velocity.x=move_toward(velocity.x,0,35*delta)
		velocity.z=move_toward(velocity.z,0,35*delta)
	move_and_slide()
	weapon.position.y=-0.25+sin(bob)*0.008
	if Input.is_action_just_pressed("fire"): shoot()
	if Input.is_action_just_pressed("reload"): reload_gun()

func shoot():
	if cooldown>0 or reloading or ammo<=0:
		if ammo<=0: reload_gun()
		return
	ammo-=1
	cooldown=0.14
	muzzle.light_energy=2.5
	ammo_changed.emit(ammo,reserve_ammo)
	ray.force_raycast_update()
	if ray.is_colliding():
		var target=ray.get_collider()
		if target and target.has_method("take_damage"): target.take_damage(50)

func reload_gun():
	if reloading or ammo>=30 or reserve_ammo<=0: return
	reloading=true
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree(): return
	var n=mini(30-ammo,reserve_ammo)
	ammo+=n
	reserve_ammo-=n
	reloading=false
	ammo_changed.emit(ammo,reserve_ammo)

func take_damage(amount):
	if health<=0: return
	health=maxi(0,health-amount)
	health_changed.emit(health)
	if health==0: died.emit()
