## tests/test_etapa_13.gd — Pruebas del sistema de audio bélico (Etapa 13).
## Uso:
##   Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --script res://tests/test_etapa_13.gd
## Código de salida: 0 si todas pasan, 1 si alguna falla.
extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		print("[FAIL] ", label)


func _unique(items: Array) -> Array:
	var out: Array = []
	for i in items:
		if not out.has(i):
			out.append(i)
	return out


func _run() -> void:
	await process_frame
	print("=== ETAPA 13 — Pruebas de audio bélico ===")
	_test_biblioteca()
	_test_secuencias()
	await _test_sincronizacion()
	await _test_cancelacion()
	await _test_ambiente()
	print("RESULTADO ETAPA 13: %d pasadas, %d fallidas" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_biblioteca() -> void:
	var events := ["bolt_open", "bolt_back", "bolt_forward", "bolt_close", "clip_in", "clip_seat",
		"mag_out", "mag_in", "slide_back", "slide_release", "ping"]
	for kind in events:
		_check(SFX.mech(kind) != null, "Audio: existe el sonido mecánico %s" % kind)
	var a: AudioStreamWAV = SFX.mech("bolt_open")
	var b: AudioStreamWAV = SFX.mech("mag_in")
	_check(a.data != b.data, "Audio: cada evento mecánico suena distinto")
	_check(SFX.gunshot("artillery") != null, "Audio: existe el disparo de artillería lejana")
	_check(SFX.gunshot("explosion_far") != SFX.gunshot("burst_far"), "Audio: las variantes lejanas son distintas")
	_check(SFX.gunshot("kar98k") == SFX.gunshot("kar98k"), "Audio: los sonidos se cachean (mismo recurso)")


func _test_secuencias() -> void:
	var signatures := {}
	for kind in ["bolt", "enbloc", "mag", "slide"]:
		var stages := WeaponSystem.get_reload_stages(kind)
		_check(stages.size() >= 3, "Recarga %s: al menos 3 fases" % kind)
		var times: Array = []
		var names: Array = []
		for st in stages:
			times.append(float(st[1]))
			names.append(String(st[0]))
		var ordered := true
		for i in range(1, times.size()):
			if float(times[i]) <= float(times[i - 1]):
				ordered = false
		_check(ordered, "Recarga %s: fases en orden temporal creciente" % kind)
		_check(names.size() == _unique(names).size(), "Recarga %s: sin eventos duplicados" % kind)
		signatures[str(names)] = true
	_check(signatures.size() == 4, "Recarga: cada arma tiene una secuencia de sonidos distinta")
	_check(not str(WeaponSystem.get_reload_stages("enbloc")).contains("ping"),
		"Recarga: el ping del Garand no suena durante la recarga (es al vaciar el peine)")


func _weapon_system() -> WeaponSystem:
	var holder := Node3D.new()
	get_root().add_child(holder)
	var cam := Camera3D.new()
	holder.add_child(cam)
	var body := CharacterBody3D.new()
	holder.add_child(body)
	var ws := WeaponSystem.new()
	holder.add_child(ws)
	ws.setup(cam, body)
	return ws


func _test_sincronizacion() -> void:
	var ws := _weapon_system()
	ws._ammo["kar98k"] = 1
	ws._reserve["kar98k"] = 25
	ws.reload_event_log.clear()
	_check(ws.start_reload(), "Recarga: arranca con el cargador incompleto")
	var expected: Array = []
	for st in WeaponSystem.get_reload_stages("bolt"):
		expected.append(String(st[0]))
	var elapsed := 0.0
	while elapsed < 3.4:
		ws._update_timers(0.02)
		elapsed += 0.02
	_check(ws.reload_event_log == expected,
		"Audio: la recarga emite exactamente su secuencia, en orden y sin repetir (%s)" % str(ws.reload_event_log))
	_check(not ws.is_reloading(), "Recarga: termina sola")
	_check(ws.get_ammo() == 5, "Recarga: el cargador queda lleno")
	var gen_after_reload: int = ws._sfx_gen
	ws._ammo["kar98k"] = 1
	ws._reserve["kar98k"] = 25
	ws.start_reload()
	_check(ws._sfx_gen > gen_after_reload, "Audio: empezar a recargar invalida los sonidos pendientes del arma")
	ws._cancel_reload()
	(ws.get_parent() as Node).queue_free()
	await process_frame


func _test_cancelacion() -> void:
	var ws := _weapon_system()
	ws._ammo["kar98k"] = 1
	ws._reserve["kar98k"] = 25
	ws.reload_event_log.clear()
	ws.start_reload()
	for i in range(60):
		ws._update_timers(0.02)  # ~1,2 s de 2,7 s
	_check(ws.reload_event_log.size() > 0, "Cancelación: ya han sonado algunas fases")
	ws.select_weapon(2)
	_check(not ws.is_reloading(), "Cancelación: cambiar de arma cancela la recarga")
	var after_cancel: int = ws.reload_event_log.size()
	for i in range(250):
		ws._update_timers(0.02)
	_check(ws.reload_event_log.size() == after_cancel,
		"Cancelación: ninguna fase pendiente suena después de cancelar (%d → %d)" % [after_cancel, ws.reload_event_log.size()])
	(ws.get_parent() as Node).queue_free()
	await process_frame


func _test_ambiente() -> void:
	var amb := WarAmbience.new()
	get_root().add_child(amb)
	await process_frame
	var voices := 0
	var timers := 0
	for c in amb.get_children():
		if c is AudioStreamPlayer3D:
			voices += 1
		elif c is Timer:
			timers += 1
	_check(voices == WarAmbience.MAX_DISTANT_VOICES, "Ambiente: voces espaciales preparadas (%d)" % voices)
	_check(timers == 1, "Ambiente: un programador de eventos")
	_check(amb._wind != null and amb._wind.playing, "Ambiente: el viento suena en bucle")
	var wait_before: float = amb._timer.wait_time
	_check(wait_before >= 4.0 and wait_before <= 11.0, "Ambiente: intervalo aleatorio dentro de rango (%.1f s)" % wait_before)
	amb._on_distant_sound()
	var played := 0
	for v in amb._voices:
		if v.stream != null:
			played += 1
	_check(played >= 1, "Ambiente: un evento lejano reproduce audio")
	_check(amb._timer.wait_time >= 4.0 and amb._timer.wait_time <= 11.0,
		"Ambiente: tras sonar vuelve a programar en rango (%.1f s)" % amb._timer.wait_time)
	amb.stop()
	_check(not amb._wind.playing, "Ambiente: stop detiene el viento")
	amb.queue_free()
	await process_frame
