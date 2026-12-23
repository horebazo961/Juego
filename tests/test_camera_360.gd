## tests/test_camera_360.gd — Pruebas de la cámara FPS (Etapa 09.2).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_camera_360.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const EPS := 0.0001

var _passed := 0
var _failed := 0
var _player


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		print("[FAIL] ", label)


## Píxeles necesarios para girar `degrees` con la sensibilidad actual.
func _pixels_for(degrees: float) -> float:
	return deg_to_rad(degrees) / _player.mouse_sensitivity


func _run() -> void:
	await process_frame
	print("=== ETAPA 09.2 — Pruebas de cámara FPS ===")
	_player = PLAYER.new()
	_player.position = Vector3(0, 5, 0)
	get_root().add_child(_player)
	await process_frame

	_test_jerarquia()
	_test_rotacion_horizontal()
	_test_continuidad_180()
	_test_rotacion_vertical()
	_test_respuesta()
	_test_ads()
	await _test_movimiento_sigue_yaw()
	await _test_hud_integracion()
	_test_rendimiento()

	print("RESULTADO CAMARA: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_jerarquia() -> void:
	_check(_player.cam_pivot != null and _player.cam_pivot.get_parent() == _player, "Jerarquía: CamPivot hijo de Player")
	_check(_player.head.get_parent() == _player.cam_pivot, "Jerarquía: Head hijo de CamPivot")
	_check(_player.camera.get_parent() == _player.head, "Jerarquía: Camera hija de Head")
	_check(_player.weapon_system.get_parent() == _player.camera, "Jerarquía: WeaponSystem hijo de Camera")


func _test_rotacion_horizontal() -> void:
	var yaw0: float = _player.cam_pivot.rotation.y
	for deg in [90.0, 180.0, 360.0, 720.0, 1080.0]:
		var before: float = _player.cam_pivot.rotation.y
		_player.apply_look(Vector2(_pixels_for(deg), 0))
		var turned: float = absf(_player.cam_pivot.rotation.y - before)
		_check(absf(turned - deg_to_rad(deg)) < EPS, "Yaw: gira %.0f° sin límite" % deg)
	# Acumulativo: 1080° no se ha plegado a un valor módulo 360.
	var total: float = absf(_player.cam_pivot.rotation.y - yaw0)
	_check(total > TAU * 2.5, "Yaw: acumula más de 2.5 vueltas sin envolver")


func _test_continuidad_180() -> void:
	_player.cam_pivot.rotation.y = 0.0
	_player.apply_look(Vector2(_pixels_for(179.0), 0))
	var before: float = _player.cam_pivot.rotation.y
	_player.apply_look(Vector2(_pixels_for(2.0), 0))
	var after: float = _player.cam_pivot.rotation.y
	_check(absf((after - before) - deg_to_rad(-2.0)) < EPS, "Yaw: sin salto al cruzar 180°")
	_check(absf(after) > deg_to_rad(180.0), "Yaw: sigue creciendo pasado 180° (no se pliega)")


func _test_rotacion_vertical() -> void:
	_player.head.rotation.x = 0.0
	_player.apply_look(Vector2(0, -100000))
	_check(is_equal_approx(_player.head.rotation.x, deg_to_rad(85.0)), "Pitch: límite superior +85°")
	_player.apply_look(Vector2(0, 100000))
	_check(is_equal_approx(_player.head.rotation.x, deg_to_rad(-85.0)), "Pitch: límite inferior -85°")
	# Movimiento rápido entre ambos límites sin invertir.
	_player.apply_look(Vector2(0, -999))
	_player.apply_look(Vector2(0, 999))
	_check(_player.head.rotation.x <= deg_to_rad(85.0) + EPS and _player.head.rotation.x >= deg_to_rad(-85.0) - EPS, "Pitch: nunca sale de [-85°, +85°]")
	_player.head.rotation.x = 0.0


func _test_respuesta() -> void:
	# Movimiento pequeño.
	_player.cam_pivot.rotation.y = 0.0
	_player.apply_look(Vector2(1, 0))
	_check(absf(_player.cam_pivot.rotation.y + _player.mouse_sensitivity) < EPS, "Respuesta: 1 px aplica exactamente 1 px de sensibilidad")
	# Movimiento rápido.
	_player.cam_pivot.rotation.y = 0.0
	_player.apply_look(Vector2(2000, 0))
	_check(absf(_player.cam_pivot.rotation.y + 2000.0 * _player.mouse_sensitivity) < EPS, "Respuesta: evento rápido no pierde desplazamiento")
	# Cambio brusco de dirección: vuelve al origen.
	_player.cam_pivot.rotation.y = 0.0
	_player.apply_look(Vector2(300, 0))
	_player.apply_look(Vector2(-300, 0))
	_check(absf(_player.cam_pivot.rotation.y) < EPS, "Respuesta: ida y vuelta devuelve al origen")
	# Sensibilidad vertical distinta de la horizontal (configurable).
	_player.head.rotation.x = 0.0
	_player.apply_look(Vector2(0, 100))
	_check(absf(_player.head.rotation.x + 100.0 * _player.mouse_sensitivity * _player.sens_y_multiplier) < EPS, "Respuesta: sensibilidad vertical separada")


func _test_ads() -> void:
	_player.cam_pivot.rotation.y = 0.0
	var base: float = _player.mouse_sensitivity
	_player.weapon_system.set_ads(true)
	_player.apply_look(Vector2(100, 0))
	var ads_delta: float = absf(_player.cam_pivot.rotation.y)
	_check(absf(ads_delta - 100.0 * base * _player.ads_sens_multiplier) < EPS, "ADS: aplica el multiplicador de sensibilidad")
	_player.weapon_system.set_ads(false)


func _test_movimiento_sigue_yaw() -> void:
	_player.cam_pivot.rotation.y = PI * 0.5
	_player.velocity = Vector3.ZERO
	var start: Vector3 = _player.global_position
	Input.action_press("move_forward")
	for i in range(40):
		await physics_frame
	Input.action_release("move_forward")
	var moved: Vector3 = _player.global_position - start
	_check(moved.x < -0.5 and absf(moved.z) < absf(moved.x), "Integración: WASD sigue el yaw de la cámara")


func _test_rendimiento() -> void:
	var t0 := Time.get_ticks_usec()
	for i in range(10000):
		_player.apply_look(Vector2(1, 1))
	var us := Time.get_ticks_usec() - t0
	print("[INFO] 10000 apply_look: %d us (%.2f us/evento)" % [us, float(us) / 10000.0])
	# Presupuesto: 50 us/evento. A 125 Hz de ratón eso es < 1% de un frame a 60 FPS.
	_check(us < 500000, "Rendimiento: menos de 50 us por evento de ratón")


## Cuenta los Controls del HUD que consumirían el ratón (mouse_filter STOP o PASS).
func _count_mouse_consumers(node: Node) -> int:
	var bad := 0
	for child in node.get_children():
		if child is Control and (child as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			bad += 1
		bad += _count_mouse_consumers(child)
	return bad


func _test_hud_integracion() -> void:
	var hud := GameHUD.new()
	get_root().add_child(hud)
	await process_frame
	_check(_count_mouse_consumers(hud) == 0, "HUD: ningún Control consume el ratón (la mirada llega al jugador)")
	# Pausa y reanudación desde el HUD (PROCESS_MODE_ALWAYS).
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	hud._unhandled_input(esc)
	_check(get_root().get_tree().paused, "Integración: ESC pausa el juego")
	hud._unhandled_input(esc)
	_check(not get_root().get_tree().paused, "Integración: ESC reanuda el juego")
	hud.queue_free()
