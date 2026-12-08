extends Node3D

const SchoolWorldBuilderScript = preload("res://scripts/school_world_builder.gd")
const PlayerControllerScript = preload("res://scripts/player_controller.gd")
const NextbotChaserScript = preload("res://scripts/nextbot.gd")
const KeyPickupScript = preload("res://scripts/key_pickup.gd")
const GameHUDScript = preload("res://scripts/hud_and_menus.gd")

const TOTAL_KEYS_ESCAPE := 5

enum State {
	MENU,
	PLAYING,
	PAUSED,
	JUMPSCARE,
	GAME_OVER,
}

var state: int = State.MENU
var survived_time: float = 0.0
var keys_found: int = 0
var keys_total: int = TOTAL_KEYS_ESCAPE

var _world: SchoolWorldBuilder
var _player: PlayerController
var _nextbot: NextbotChaser
var _hud: GameHUD
var _menu_cam: Camera3D
var _keys_root: Node3D
var _ambient_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _sfx_scream_layer: AudioStreamPlayer
var _sfx_key: AudioStream
var _sfx_jumpscare: AudioStream
var _sfx_victory: AudioStream
var _nextbot_wake_timer: float = 0.0
var _menu_orbit_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_loaded()
	GameSettings.ensure_input_actions()
	_setup_audio()
	_build_initial_world()
	_setup_menu_camera()
	_setup_hud()


func _exit_tree() -> void:
	if _ambient_player:
		_ambient_player.stop()
	if _sfx_player:
		_sfx_player.stop()


func _setup_audio() -> void:
	_sfx_key = load("res://assets/audio/sfx_key_pickup.wav")
	_sfx_jumpscare = load("res://assets/audio/sfx_jumpscare.wav")
	_sfx_victory = load("res://assets/audio/sfx_gate_unlock.wav")

	_ambient_player = AudioStreamPlayer.new()
	var amb := load("res://assets/audio/sfx_ambient_night.wav")
	if amb is AudioStreamWAV:
		(amb as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_ambient_player.stream = amb
	_ambient_player.volume_db = -6.0
	_ambient_player.autoplay = true
	add_child(_ambient_player)

	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	# Second, detuned scream layer for a monstrous overlapping roar on the jumpscare
	_sfx_scream_layer = AudioStreamPlayer.new()
	_sfx_scream_layer.stream = _sfx_jumpscare
	_sfx_scream_layer.pitch_scale = 0.62
	_sfx_scream_layer.volume_db = 1.0
	add_child(_sfx_scream_layer)


func _build_initial_world() -> void:
	_world = SchoolWorldBuilderScript.new()
	_world.name = "SchoolWorld"
	add_child(_world)
	_world.build_world()
	_world.exit_gate.escaped.connect(_on_player_escaped)

	_keys_root = Node3D.new()
	_keys_root.name = "KeysRoot"
	add_child(_keys_root)


func _setup_menu_camera() -> void:
	_menu_cam = Camera3D.new()
	add_child(_menu_cam)
	_menu_cam.look_at_from_position(Vector3(-5.0, 3.4, 31.0), Vector3(0.0, 5.2, 0.0), Vector3.UP)
	_menu_cam.current = true


func _setup_hud() -> void:
	_hud = GameHUDScript.new()
	add_child(_hud)
	_hud.start_game_requested.connect(start_new_run)
	_hud.resume_requested.connect(toggle_pause)
	_hud.restart_requested.connect(start_new_run)
	_hud.quit_to_menu_requested.connect(return_to_menu)
	_hud.quit_game_requested.connect(func(): get_tree().quit())


func start_new_run() -> void:
	get_tree().paused = false
	_cleanup_run_entities()

	# Reset exit gate & doors by rebuilding clean world state for fresh doors/gate
	if _world and is_instance_valid(_world):
		remove_child(_world)
		_world.queue_free()
		_world = null
	_world = SchoolWorldBuilderScript.new()
	_world.name = "SchoolWorld"
	add_child(_world)
	_world.build_world()
	_world.exit_gate.escaped.connect(_on_player_escaped)

	# Spawn Player in the foggy night courtyard facing the abandoned school
	_player = PlayerControllerScript.new()
	_player.position = _world.player_spawn
	add_child(_player)
	_player.set_initial_yaw(0.0) # looking -Z directly at the school
	_player.stamina_changed.connect(_hud.update_stamina)
	_player.flashlight_toggled.connect(_hud.update_flashlight)
	_player.interaction_prompt_changed.connect(_hud.update_prompt)
	_player.speed_changed.connect(_hud.update_speed)
	_player.stealth_status_changed.connect(_hud.update_stealth)
	_player.noise_emitted.connect(_on_player_noise_emitted)
	if _menu_cam:
		_menu_cam.current = false
	_player.get_camera().current = true

	# Spawn Nextbot across inside the school (2nd floor / back wing) so player gets 2.5s start!
	_nextbot = NextbotChaserScript.new()
	_nextbot.position = _world.nextbot_spawn
	_nextbot.set_patrol_waypoints(_world.patrol_waypoints)
	_nextbot.configure_monster(GameSettings.monster_type)
	add_child(_nextbot)
	_nextbot.caught_player.connect(_on_nextbot_caught_player)
	_nextbot.proximity_updated.connect(_on_nextbot_proximity)

	# Spawn Keys if in Escape mode
	keys_found = 0
	keys_total = TOTAL_KEYS_ESCAPE
	_player.set_key_progress(0, keys_total)
	var is_fred := (GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR)
	if GameSettings.game_mode == GameSettings.GameMode.ESCAPE:
		_spawn_keys()
		if is_fred:
			_hud.show_banner("FREDBEAR (IMPOSSIBLE) уже в школе! Соберите 5 ключей и бегите к воротам!", 5.0)
		else:
			_hud.show_banner("Соберите 5 ключей в школе и откройте ворота двора!", 4.5)
	else:
		if is_fred:
			_hud.show_banner("БЕСКОНЕЧНЫЙ КОШМАР: FREDBEAR (IMPOSSIBLE) охотится за вами! Бегите!", 4.5)
		else:
			_hud.show_banner("Продержитесь как можно дольше! Преследователь уже внутри...", 4.0)

	survived_time = 0.0
	_nextbot_wake_timer = 1.6
	state = State.PLAYING
	_hud.show_gameplay_hud()
	_hud.update_keys(keys_found, keys_total)
	_hud.update_timer(0.0)
	_hud.update_flashlight(_player.flashlight_on)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _spawn_keys() -> void:
	var pool := _world.key_spawn_candidates.duplicate()
	pool.shuffle()
	var count := mini(keys_total, pool.size())
	for i in range(count):
		var item: Dictionary = pool[i]
		var key_node: KeyPickup = KeyPickupScript.new()
		key_node.position = item["pos"]
		key_node.room_hint = item["hint"]
		key_node.collected.connect(_on_key_collected)
		_keys_root.add_child(key_node)


func _cleanup_run_entities() -> void:
	if _player and is_instance_valid(_player):
		_player.queue_free()
		_player = null
	if _nextbot and is_instance_valid(_nextbot):
		_nextbot.stop_hunting()
		_nextbot.queue_free()
		_nextbot = null
	for c in _keys_root.get_children():
		c.queue_free()


func return_to_menu() -> void:
	get_tree().paused = false
	_cleanup_run_entities()
	state = State.MENU
	if _menu_cam:
		_menu_cam.current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_hud.show_main_menu()


func toggle_pause() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
		get_tree().paused = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_hud.set_paused(true)
	elif state == State.PAUSED:
		state = State.PLAYING
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		_hud.set_paused(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if state == State.PLAYING or state == State.PAUSED:
			toggle_pause()
	elif event.is_action_pressed("quick_restart") and state == State.GAME_OVER:
		start_new_run()


func _process(delta: float) -> void:
	if state == State.MENU and _menu_cam:
		_menu_orbit_time += delta * 0.22
		_menu_cam.position = Vector3(sin(_menu_orbit_time) * 9.0, 3.2 + sin(_menu_orbit_time * 1.4) * 0.35, 31.0)
		_menu_cam.look_at(Vector3(0.0, 5.0, 0.0), Vector3.UP)
		return

	if state != State.PLAYING:
		return

	survived_time += delta
	_hud.update_timer(survived_time)

	if _nextbot_wake_timer > 0.0:
		_nextbot_wake_timer -= delta
		if _nextbot_wake_timer <= 0.0 and _nextbot and _player:
			var is_nm := (GameSettings.difficulty == GameSettings.Difficulty.NIGHTMARE)
			_nextbot.start_hunting(_player, is_nm)


func _on_key_collected(key_node: KeyPickup) -> void:
	if state != State.PLAYING:
		return
	keys_found += 1
	_player.set_key_progress(keys_found, keys_total)
	_hud.update_keys(keys_found, keys_total)
	if _sfx_player and _sfx_key:
		_sfx_player.stream = _sfx_key
		_sfx_player.volume_db = -2.0
		_sfx_player.play()

	if _nextbot:
		_nextbot.set_escalation(keys_found, keys_total)

	if keys_found >= keys_total:
		_world.exit_gate.unlock_gate()
		_hud.show_banner("Все ключи собраны! Ворота во дворе открыты — БЕГИТЕ!", 5.0)
	else:
		_hud.show_banner("Ключ найден (%s) — %d / %d" % [key_node.room_hint, keys_found, keys_total], 2.5)


func _on_player_noise_emitted(world_pos: Vector3, radius: float, _label: String) -> void:
	if state == State.PLAYING and _nextbot:
		_nextbot.hear_noise(world_pos, radius)


func _on_nextbot_proximity(prox: float, dist: float) -> void:
	if state != State.PLAYING:
		return
	_hud.set_proximity_fx(prox, dist)
	if _player:
		_player.set_proximity_shake(maxf(0.0, (prox - 0.55) / 0.45))


func _on_nextbot_caught_player() -> void:
	if state != State.PLAYING:
		return
	state = State.JUMPSCARE
	if _player:
		_player.controls_enabled = false
		_player.set_proximity_shake(0.0)
	_hud.trigger_jumpscare()

	if GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR:
		if _nextbot and _player:
			_nextbot.start_3d_jumpscare(_player.get_camera())
		var stream_fnaf4: AudioStream = load("res://assets/audio/sfx_jumpscare_fnaf4.wav")
		if _sfx_player and stream_fnaf4:
			_sfx_player.stream = stream_fnaf4
			_sfx_player.volume_db = 4.0
			_sfx_player.pitch_scale = 1.0
			_sfx_player.play()
		if _sfx_scream_layer and stream_fnaf4:
			_sfx_scream_layer.stream = stream_fnaf4
			_sfx_scream_layer.pitch_scale = 0.88
			_sfx_scream_layer.volume_db = 2.0
			_sfx_scream_layer.play()
	else:
		if _sfx_player and _sfx_jumpscare:
			_sfx_player.stream = _sfx_jumpscare
			_sfx_player.volume_db = 3.0
			_sfx_player.pitch_scale = 1.0
			_sfx_player.play()
		if _sfx_scream_layer and _sfx_jumpscare:
			_sfx_scream_layer.stream = _sfx_jumpscare
			_sfx_scream_layer.pitch_scale = 0.62
			_sfx_scream_layer.volume_db = 1.0
			_sfx_scream_layer.play()

	GameSettings.record_run(survived_time, false)

	var j_time: float = 1.35 if (GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR) else 1.15
	var timer := get_tree().create_timer(j_time)
	timer.timeout.connect(func():
		if state == State.JUMPSCARE:
			state = State.GAME_OVER
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			_hud.show_end_screen(false, survived_time, keys_found, keys_total)
	)


func _on_player_escaped() -> void:
	if state != State.PLAYING:
		return
	state = State.GAME_OVER
	if _player:
		_player.controls_enabled = false
	if _nextbot:
		_nextbot.stop_hunting()
	if _sfx_player and _sfx_victory:
		_sfx_player.stream = _sfx_victory
		_sfx_player.play()
	GameSettings.record_run(survived_time, true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_hud.show_end_screen(true, survived_time, keys_found, keys_total)
