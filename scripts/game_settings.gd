class_name GameSettings
extends RefCounted

const SAVE_PATH := "user://night_school_save.cfg"

enum GameMode {
	ESCAPE = 0,
	ENDLESS = 1,
}

enum Difficulty {
	NORMAL = 0,
	NIGHTMARE = 1,
}

enum MonsterType {
	NEXTBOT = 0,
	FREDBEAR = 1,
}

static var game_mode: int = GameMode.ESCAPE
static var difficulty: int = Difficulty.NORMAL
static var monster_type: int = MonsterType.NEXTBOT
static var mouse_sensitivity: float = 0.0024
static var master_volume: float = 0.85
static var auto_bhop: bool = true

static var best_survival_time: float = 0.0
static var best_escape_time: float = 0.0
static var total_escapes: int = 0

static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_settings()
	apply_audio_volume()


static func ensure_input_actions() -> void:
	var bindings := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"crouch": [KEY_CTRL, KEY_C],
		"flashlight": [KEY_F],
		"interact": [KEY_E],
		"pause": [KEY_ESCAPE],
		"quick_restart": [KEY_R],
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		if InputMap.action_get_events(action).is_empty():
			for kc in bindings[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = kc
				InputMap.action_add_event(action, ev)


static func apply_audio_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(master_volume, 0.01, 1.0)))


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "auto_bhop", auto_bhop)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "monster_type", monster_type)
	cfg.set_value("settings", "game_mode", game_mode)
	cfg.set_value("records", "best_survival_time", best_survival_time)
	cfg.set_value("records", "best_escape_time", best_escape_time)
	cfg.set_value("records", "total_escapes", total_escapes)
	cfg.save(SAVE_PATH)


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	mouse_sensitivity = float(cfg.get_value("settings", "mouse_sensitivity", mouse_sensitivity))
	master_volume = float(cfg.get_value("settings", "master_volume", master_volume))
	auto_bhop = bool(cfg.get_value("settings", "auto_bhop", auto_bhop))
	difficulty = int(cfg.get_value("settings", "difficulty", difficulty))
	monster_type = int(cfg.get_value("settings", "monster_type", monster_type))
	game_mode = int(cfg.get_value("settings", "game_mode", game_mode))
	best_survival_time = float(cfg.get_value("records", "best_survival_time", 0.0))
	best_escape_time = float(cfg.get_value("records", "best_escape_time", 0.0))
	total_escapes = int(cfg.get_value("records", "total_escapes", 0))


static func record_run(survived_sec: float, escaped: bool) -> void:
	ensure_loaded()
	if survived_sec > best_survival_time:
		best_survival_time = survived_sec
	if escaped:
		total_escapes += 1
		if best_escape_time <= 0.0 or survived_sec < best_escape_time:
			best_escape_time = survived_sec
	save_settings()


static func format_time(sec: float) -> String:
	var total := maxf(0.0, sec)
	var mins := int(total) / 60
	var rem := fmod(total, 60.0)
	return "%02d:%05.2f" % [mins, rem]
