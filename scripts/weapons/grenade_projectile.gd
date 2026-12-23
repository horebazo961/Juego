class_name GrenadeProjectile
extends RigidBody3D
## Granada de mango lanzada (Etapa 08.2): proyectil físico con mecha y explosión
## de área con daño decreciente, luz, partículas y sonido (sin luces permanentes).

signal exploded(at: Vector3)

var fuse := 2.4
var blast_radius := 6.5
var max_damage := 150
var _done := false
var _bounces := 0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.09
	col.shape = shape
	add_child(col)
	mass = 0.7
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)
	var visual := WeaponModels.build_grenade_projectile()
	add_child(visual)


func _on_body_entered(_body: Node) -> void:
	if _bounces < 3:
		_bounces += 1
		_play_sound("step", global_position, -2.0)


func _physics_process(delta: float) -> void:
	if _done:
		return
	fuse -= delta
	if fuse <= 0.0:
		explode()


func explode() -> void:
	if _done:
		return
	_done = true
	var origin := global_position
	exploded.emit(origin)
	_damage_area(origin)
	_spawn_explosion(origin)
	queue_free()


func _damage_area(origin: Vector3) -> void:
	var targets: Array = get_tree().get_nodes_in_group("enemies")
	for node in targets:
		if not is_instance_valid(node) or not node.has_method("take_damage"):
			continue
		var target_pos: Vector3 = node.global_position + Vector3(0, 0.9, 0)
		var dist := origin.distance_to(target_pos)
		if dist > blast_radius:
			continue
		var falloff := clampf(1.0 - dist / blast_radius, 0.0, 1.0)
		var dmg := int(round(lerpf(float(max_damage) * 0.22, float(max_damage), falloff)))
		if dmg <= 0:
			continue
		node.take_damage(dmg)


func _spawn_explosion(origin: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var fx := Node3D.new()
	fx.name = "ExplosionGranada"
	parent.add_child(fx)
	fx.global_position = origin + Vector3(0, 0.15, 0)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 9.0
	light.omni_range = 14.0
	light.shadow_enabled = false
	fx.add_child(light)
	var tween := fx.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.40)
	tween.parallel().tween_property(light, "omni_range", 4.0, 0.40)

	var flash := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.7
	fm.height = 1.4
	fm.radial_segments = 10
	fm.rings = 5
	flash.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.74, 0.34, 0.92)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = fmat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(flash)
	var t2 := fx.create_tween()
	t2.tween_property(flash, "scale", Vector3(4.2, 4.2, 4.2), 0.32)
	t2.parallel().tween_property(fmat, "albedo_color:a", 0.0, 0.36)

	# Polvo y escombros: pocas partículas, un solo emisor temporal.
	var dust := CPUParticles3D.new()
	dust.name = "Polvo"
	dust.amount = 30
	dust.lifetime = 1.15
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.direction = Vector3.UP
	dust.spread = 180.0
	dust.initial_velocity_min = 2.2
	dust.initial_velocity_max = 7.0
	dust.gravity = Vector3(0, -7.0, 0)
	dust.scale_amount_min = 0.8
	dust.scale_amount_max = 2.2
	dust.color = Color(0.34, 0.30, 0.26, 0.8)
	var pm := SphereMesh.new()
	pm.radius = 0.11
	pm.height = 0.22
	pm.radial_segments = 6
	pm.rings = 3
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.40, 0.36, 0.30)
	pmat.roughness = 1.0
	pm.material = pmat
	dust.mesh = pm
	# Emitir tras entrar en el árbol para que el primer fotograma ya tenga partículas.
	fx.add_child(dust)
	dust.emitting = true

	_play_sound("explosion", origin, 5.0)
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(fx):
			fx.queue_free()
	)


func _play_sound(kind: String, at: Vector3, volume_db: float) -> void:
	var parent := get_parent()
	if parent == null or not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = SFX.gunshot(kind) if kind in ["explosion", "kar98k", "garand", "mp40", "pistol"] else SFX.footstep()
	p.volume_db = volume_db
	p.max_distance = 70.0
	p.unit_size = 10.0
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
