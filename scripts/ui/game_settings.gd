class_name GameSettings
extends RefCounted
## Ajustes persistentes del jugador (Etapa 08.2).
## Se guardan en user://settings.cfg y se pueden cambiar en partida con F6/F7/F8.

const PATH := "user://settings.cfg"
const SENS_MIN := 0.0008
const SENS_MAX := 0.0060

static var mouse_sensitivity := 0.0024
static var fov := 78.0
static var head_bob_enabled := true
static var master_volume := 0.85


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	mouse_sensitivity = clampf(float(cfg.get_value("input", "mouse_sensitivity", mouse_sensitivity)), SENS_MIN, SENS_MAX)
	fov = clampf(float(cfg.get_value("video", "fov", fov)), 60.0, 100.0)
	head_bob_enabled = bool(cfg.get_value("video", "head_bob", head_bob_enabled))
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "head_bob", head_bob_enabled)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.save(PATH)


static func apply_audio(tree: SceneTree) -> void:
	if tree == null:
		return
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.001)))
