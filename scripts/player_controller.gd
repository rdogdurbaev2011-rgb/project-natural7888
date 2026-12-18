class_name PlayerController
extends CharacterBody3D

signal stamina_changed(ratio: float, is_exhausted: bool)
signal flashlight_toggled(is_on: bool)
signal interaction_prompt_changed(prompt_text: String)
signal speed_changed(horiz_speed: float)
signal noise_emitted(world_pos: Vector3, radius: float, label: String)
signal stealth_status_changed(noise_radius: float, is_silent: bool)

const WALK_SPEED := 5.4
const SPRINT_SPEED := 8.65
const CROUCH_SPEED := 3.25
const MAX_BHOP_SPEED := 12.8
const JUMP_VELOCITY := 6.25
const GRAVITY := 14.8

const GROUND_ACCEL := 11.5
const GROUND_FRICTION := 7.2
const AIR_ACCEL := 19.5
const AIR_WISH_CAP := 2.65

## Максимальная высота препятствия (в метрах, 1 unit = 1 м), на которое игрок шагает автоматически.
@export_range(0.05, 0.5, 0.01) var max_step_height: float = 0.20
## Коэффициент управления в воздухе: 0.0 = вектор полёта полностью заблокирован до приземления.
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.0

const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.00
const STAND_EYE_Y := 1.56
const CROUCH_EYE_Y := 0.80

const MAX_STAMINA := 100.0
const STAMINA_DRAIN_RATE := 22.0
const STAMINA_REGEN_RATE := 18.0
const STAMINA_REGEN_DELAY := 0.72

var controls_enabled: bool = true
var flashlight_on: bool = true
var stamina: float = MAX_STAMINA
var is_exhausted: bool = false
var is_crouching: bool = false

var _yaw: float = 0.0
var _pitch: float = 0.0
var _stamina_delay_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _footstep_timer: float = 0.0
var _bob_time: float = 0.0
var _land_dip: float = 0.0
var _shake_intensity: float = 0.0
var _shake_time: float = 0.0
var _jerk_offset: Vector3 = Vector3.ZERO
var _jerk_timer: float = 0.0
var _roll_jolt: float = 0.0
var _fov_punch: float = 0.0
var _current_height: float = STAND_HEIGHT
var _current_eye_y: float = STAND_EYE_Y
var _last_prompt: String = ""
var _keys_found: int = 0
var _keys_total: int = 5
var _heartbeat_timer: float = 0.0
var _loud_flash_timer: float = 0.0
var _step_cam_offset: float = 0.0

var _col_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _head: Node3D
var _camera: Camera3D
var _flashlight_pivot: Node3D
var _flashlight: SpotLight3D
var _interact_ray: RayCast3D
var _vault_low_ray: RayCast3D
var _vault_high_ray: RayCast3D

var _sfx_player: AudioStreamPlayer
var _sfx_foot_player: AudioStreamPlayer
var _sfx_heartbeat_player: AudioStreamPlayer
var _sfx_flashlight: AudioStream
var _sfx_foot_concrete: AudioStream
var _sfx_foot_wood: AudioStream
var _sfx_jump: AudioStream
var _sfx_land: AudioStream
var _sfx_heartbeat: AudioStream


func _ready() -> void:
	GameSettings.ensure_loaded()
	GameSettings.ensure_input_actions()
	add_to_group("player")
	collision_layer = 16 # Layer 5 = player
	collision_mask = 1 | 2 | 4 # world | props | doors
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.28
	_build_rig()
	_load_audio()
	_apply_flashlight_state()


func _build_rig() -> void:
	_col_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.36
	_capsule.height = STAND_HEIGHT
	_col_shape.shape = _capsule
	_col_shape.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	add_child(_col_shape)

	_head = Node3D.new()
	_head.position = Vector3(0.0, STAND_EYE_Y, 0.0)
	add_child(_head)

	_camera = Camera3D.new()
	_camera.fov = 78.0
	_camera.near = 0.06
	_camera.far = 160.0
	_camera.current = true
	_head.add_child(_camera)

	# Source-style damped flashlight pivot
	_flashlight_pivot = Node3D.new()
	_flashlight_pivot.position = Vector3(0.14, -0.10, -0.05)
	_head.add_child(_flashlight_pivot)

	_flashlight = SpotLight3D.new()
	_flashlight.light_color = Color(1.0, 0.96, 0.88)
	_flashlight.light_energy = 8.8
	_flashlight.spot_range = 38.0
	_flashlight.spot_angle = 32.0
	_flashlight.spot_attenuation = 1.15
	_flashlight.shadow_enabled = true
	_flashlight.shadow_bias = 0.03
	_flashlight.light_projector = load("res://assets/textures/tex_flashlight_cookie.png")
	_flashlight_pivot.add_child(_flashlight)

	_interact_ray = RayCast3D.new()
	_interact_ray.target_position = Vector3(0.0, 0.0, -3.1)
	_interact_ray.collision_mask = 4 | 8 # doors | interactable
	_interact_ray.collide_with_areas = true
	_interact_ray.collide_with_bodies = true
	_camera.add_child(_interact_ray)

	_vault_low_ray = RayCast3D.new()
	_vault_low_ray.position = Vector3(0.0, 0.55, 0.0)
	_vault_low_ray.target_position = Vector3(0.0, 0.0, -0.82)
	_vault_low_ray.collision_mask = 1 | 2
	add_child(_vault_low_ray)

	_vault_high_ray = RayCast3D.new()
	_vault_high_ray.position = Vector3(0.0, 1.32, 0.0)
	_vault_high_ray.target_position = Vector3(0.0, 0.0, -0.82)
	_vault_high_ray.collision_mask = 1 | 2
	add_child(_vault_high_ray)


func _load_audio() -> void:
	_sfx_flashlight = load("res://assets/audio/sfx_flashlight.wav")
	_sfx_foot_concrete = load("res://assets/audio/sfx_footstep_concrete.wav")
	_sfx_foot_wood = load("res://assets/audio/sfx_footstep_wood.wav")
	_sfx_jump = load("res://assets/audio/sfx_jump.wav")
	_sfx_land = load("res://assets/audio/sfx_land.wav")
	_sfx_heartbeat = load("res://assets/audio/sfx_heartbeat.wav")

	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	_sfx_foot_player = AudioStreamPlayer.new()
	_sfx_foot_player.volume_db = -5.0
	add_child(_sfx_foot_player)

	_sfx_heartbeat_player = AudioStreamPlayer.new()
	_sfx_heartbeat_player.stream = _sfx_heartbeat
	_sfx_heartbeat_player.volume_db = -10.0
	add_child(_sfx_heartbeat_player)


func set_initial_yaw(yaw_rad: float) -> void:
	_yaw = yaw_rad
	rotation.y = _yaw
	_pitch = 0.0
	if _camera:
		_camera.rotation.x = 0.0


func set_key_progress(found: int, total: int) -> void:
	_keys_found = found
	_keys_total = total


func set_proximity_shake(intensity: float) -> void:
	_shake_intensity = clampf(intensity, 0.0, 1.0)


func get_camera() -> Camera3D:
	return _camera


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens := GameSettings.mouse_sensitivity
		_yaw -= event.relative.x * sens
		_pitch = clampf(_pitch - event.relative.y * sens, deg_to_rad(-86.0), deg_to_rad(86.0))
		rotation.y = _yaw
		_head.rotation.x = _pitch
	elif event.is_action_pressed("flashlight"):
		flashlight_on = not flashlight_on
		_apply_flashlight_state()
		_play_ui_sfx(_sfx_flashlight, randf_range(0.96, 1.04), -4.0)
		if not is_stealth_silent():
			_emit_noise(7.5, "Фонарик")
	elif event.is_action_pressed("interact"):
		_try_interact()


func is_stealth_silent() -> bool:
	return is_crouching or Input.is_action_pressed("crouch")


func is_loud_sprint() -> bool:
	return Input.is_action_pressed("sprint") and not is_stealth_silent()


func _emit_noise(radius: float, label: String) -> void:
	noise_emitted.emit(global_position, radius, label)
	if radius >= 20.0:
		_loud_flash_timer = 0.65
	stealth_status_changed.emit(radius, radius <= 0.1)


func _apply_flashlight_state() -> void:
	if _flashlight:
		_flashlight.visible = flashlight_on
	flashlight_toggled.emit(flashlight_on)


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		return

	_handle_crouch(delta)
	_handle_movement(delta)
	_handle_camera_fx(delta)
	_handle_interaction_prompt()
	_handle_heartbeat(delta)


func _handle_crouch(delta: float) -> void:
	var wants_crouch := Input.is_action_pressed("crouch")
	if wants_crouch:
		is_crouching = true
	elif is_crouching and _can_stand_up():
		is_crouching = false

	var target_h := CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	var target_eye := CROUCH_EYE_Y if is_crouching else STAND_EYE_Y
	_current_height = lerpf(_current_height, target_h, clampf(delta * 14.0, 0.0, 1.0))
	_current_eye_y = lerpf(_current_eye_y, target_eye, clampf(delta * 14.0, 0.0, 1.0))
	_capsule.height = _current_height
	_col_shape.position.y = _current_height * 0.5


func _can_stand_up() -> bool:
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = 0.34
	shape.height = STAND_HEIGHT - CROUCH_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1 | 2 | 4
	query.exclude = [get_rid()]
	var check_y := CROUCH_HEIGHT + (STAND_HEIGHT - CROUCH_HEIGHT) * 0.5 + 0.04
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, check_y, 0.0))
	return space.intersect_shape(query, 1).is_empty()


func _handle_movement(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis(Vector3.UP, _yaw)
	var wish_dir := (basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y))
	wish_dir.y = 0.0
	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()

	var on_floor := is_on_floor() and velocity.y <= 0.1
	var wants_sprint := Input.is_action_pressed("sprint") and not is_crouching and input_vec.y < -0.1
	var can_sprint := wants_sprint and not is_exhausted and stamina > 0.5

	# Stamina logic
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor and can_sprint and horiz_vel.length() > 2.5:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN_RATE * delta)
		_stamina_delay_timer = STAMINA_REGEN_DELAY
		if stamina <= 0.01:
			is_exhausted = true
	else:
		if _stamina_delay_timer > 0.0:
			_stamina_delay_timer = maxf(0.0, _stamina_delay_timer - delta)
		else:
			var regen := STAMINA_REGEN_RATE * (1.35 if horiz_vel.length() < 0.6 else 1.0)
			stamina = minf(MAX_STAMINA, stamina + regen * delta)
			if is_exhausted and stamina >= 20.0:
				is_exhausted = false

	stamina_changed.emit(stamina / MAX_STAMINA, is_exhausted)

	var target_speed := WALK_SPEED
	if is_crouching:
		target_speed = CROUCH_SPEED
	elif can_sprint:
		target_speed = SPRINT_SPEED

	# Jump buffer + GMod auto-bhop support
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = 0.14
	elif GameSettings.auto_bhop and Input.is_action_pressed("jump") and on_floor:
		_jump_buffer_timer = 0.08
	elif _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	var was_grounded_before_move := on_floor

	if on_floor:
		if not _was_on_floor:
			_land_dip = clampf(absf(velocity.y) * 0.014, 0.03, 0.14)
			var silent_land := is_stealth_silent()
			var loud_land := is_loud_sprint()
			_play_ui_sfx(_sfx_land, randf_range(0.9, 1.08), -24.0 if silent_land else (-1.0 if loud_land else -7.0))
			if not silent_land:
				_emit_noise(42.0 if loud_land else 24.0, "Прыжок")

		if _jump_buffer_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			floor_snap_length = 0.0
			_jump_buffer_timer = 0.0
			on_floor = false
			was_grounded_before_move = false
			if can_sprint:
				stamina = maxf(0.0, stamina - 4.5)
			var silent_jump := is_stealth_silent()
			var loud_jump := is_loud_sprint()
			_play_ui_sfx(_sfx_jump, randf_range(0.95, 1.08), -24.0 if silent_jump else (-2.0 if loud_jump else -9.0))
			if not silent_jump:
				_emit_noise(36.0 if loud_jump else 20.0, "Прыжок")
		else:
			# Apply Source ground friction before accelerating
			var speed := horiz_vel.length()
			if speed > 0.001:
				var drop := speed * GROUND_FRICTION * delta
				var new_speed := maxf(0.0, speed - drop)
				horiz_vel *= (new_speed / speed)
			horiz_vel = _source_accelerate(horiz_vel, wish_dir, target_speed, GROUND_ACCEL, delta)
	else:
		# Гравитация и блокировка управления направлением в воздухе (air_control = 0.0 по умолчанию)
		floor_snap_length = 0.0 if velocity.y > 0.0 else 0.28
		velocity.y -= GRAVITY * delta
		if air_control > 0.001:
			horiz_vel = _source_air_accelerate(horiz_vel, wish_dir, target_speed, AIR_ACCEL * air_control, delta)

		# Smooth parkour ledge-vault boost when jumping toward a low window sill or desk
		if input_vec.y < -0.2 and velocity.y > -2.5 and horiz_vel.length() > 1.0:
			_vault_low_ray.rotation.y = 0.0
			_vault_high_ray.rotation.y = 0.0
			if _vault_low_ray.is_colliding() and not _vault_high_ray.is_colliding():
				velocity.y = maxf(velocity.y, 4.35)

	if horiz_vel.length() > MAX_BHOP_SPEED:
		horiz_vel = horiz_vel.normalized() * MAX_BHOP_SPEED

	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	_was_on_floor = is_on_floor()

	var pre_move_xform := global_transform
	var pre_move_horiz := Vector3(velocity.x, 0.0, velocity.z)

	move_and_slide()

	# Автоматическое преодоление мелких препятствий (step-up до max_step_height = 0.20 м)
	if was_grounded_before_move and velocity.y <= 0.1:
		_try_step_up(pre_move_xform, pre_move_horiz, wish_dir, delta)

	var final_horiz := Vector2(velocity.x, velocity.z).length()
	speed_changed.emit(final_horiz)
	_update_footsteps(delta, final_horiz)


func _try_step_up(pre_xform: Transform3D, pre_horiz_vel: Vector3, wish_dir: Vector3, delta: float) -> void:
	if max_step_height <= 0.01:
		return
	var desired_horiz := pre_horiz_vel * delta
	# Если игрок только начал жать движение вплотную к бортику, даём минимальный пробный шаг
	if desired_horiz.length_squared() < 0.0001 and wish_dir.length_squared() > 0.01:
		desired_horiz = wish_dir * 0.08
	if desired_horiz.length_squared() < 0.00001:
		return

	var raw_moved := Vector2(
		global_position.x - pre_xform.origin.x,
		global_position.z - pre_xform.origin.z
	).length()
	# Если move_and_slide() не упёрся в препятствие и прошёл почти весь путь — подъём не нужен
	if not is_on_wall() and raw_moved >= desired_horiz.length() * 0.85:
		return

	# 1. Поднимаем тестовую капсулу вверх на max_step_height (проверка потолка)
	var up_res := PhysicsTestMotionResult3D.new()
	var up_vec := Vector3(0.0, max_step_height + 0.02, 0.0)
	var up_params := PhysicsTestMotionParameters3D.new()
	up_params.from = pre_xform
	up_params.motion = up_vec
	var up_hit := PhysicsServer3D.body_test_motion(get_rid(), up_params, up_res)
	var up_travel := up_res.get_travel() if up_hit else up_vec
	if up_travel.y < 0.03:
		return

	# 2. Продвигаемся горизонтально на поднятой высоте
	var raised_xform := pre_xform.translated(up_travel)
	var fwd_params := PhysicsTestMotionParameters3D.new()
	fwd_params.from = raised_xform
	fwd_params.motion = desired_horiz
	var fwd_res := PhysicsTestMotionResult3D.new()
	var fwd_hit := PhysicsServer3D.body_test_motion(get_rid(), fwd_params, fwd_res)
	var fwd_travel := fwd_res.get_travel() if fwd_hit else desired_horiz
	var fwd_horiz_len := Vector2(fwd_travel.x, fwd_travel.z).length()
	# Более высокое препятствие (> 0.2 м) всё ещё блокирует на поднятой высоте -> выходим
	if fwd_horiz_len <= raw_moved + 0.004:
		return

	# 3. Опускаемся вниз на поверхность препятствия
	var fwd_xform := raised_xform.translated(fwd_travel)
	var down_params := PhysicsTestMotionParameters3D.new()
	down_params.from = fwd_xform
	down_params.motion = Vector3(0.0, -(up_travel.y + 0.03), 0.0)
	var down_res := PhysicsTestMotionResult3D.new()
	if not PhysicsServer3D.body_test_motion(get_rid(), down_params, down_res):
		return

	# Проверяем, что встали на проходимый пол (не на вертикальную стену)
	if down_res.get_collision_normal().angle_to(Vector3.UP) > floor_max_angle:
		return

	var final_y_delta := up_travel.y + down_res.get_travel().y
	if final_y_delta <= 0.005 or final_y_delta > max_step_height + 0.02:
		return

	# 4. Применяем подъём, сохраняя скорость и сглаживая скачок камеры
	global_transform = fwd_xform.translated(down_res.get_travel())
	velocity.x = pre_horiz_vel.x
	velocity.z = pre_horiz_vel.z
	velocity.y = 0.0
	_step_cam_offset = clampf(_step_cam_offset - final_y_delta, -max_step_height, 0.0)


func _source_accelerate(cur_vel: Vector3, wish_dir: Vector3, wish_speed: float, accel: float, delta: float) -> Vector3:
	if wish_dir.length_squared() < 0.0001:
		return cur_vel
	var current_speed := cur_vel.dot(wish_dir)
	var add_speed := wish_speed - current_speed
	if add_speed <= 0.0:
		return cur_vel
	var accel_speed := minf(accel * wish_speed * delta, add_speed)
	return cur_vel + wish_dir * accel_speed


func _source_air_accelerate(cur_vel: Vector3, wish_dir: Vector3, wish_speed: float, accel: float, delta: float) -> Vector3:
	if wish_dir.length_squared() < 0.0001:
		return cur_vel
	var wish_spd := minf(wish_speed, AIR_WISH_CAP)
	var current_speed := cur_vel.dot(wish_dir)
	var add_speed := wish_spd - current_speed
	if add_speed <= 0.0:
		return cur_vel
	var accel_speed := minf(accel * wish_speed * delta, add_speed)
	return cur_vel + wish_dir * accel_speed


func _update_footsteps(delta: float, horiz_speed: float) -> void:
	if _loud_flash_timer > 0.0:
		_loud_flash_timer = maxf(0.0, _loud_flash_timer - delta)
	var silent_move := is_stealth_silent()
	var loud_move := is_loud_sprint()
	if not is_on_floor() or horiz_speed < 1.3:
		_footstep_timer = 0.12
		if _loud_flash_timer <= 0.0:
			stealth_status_changed.emit(0.0, true)
		return
	var step_noise := 0.0 if silent_move else (40.0 if loud_move else 16.0)
	if _loud_flash_timer <= 0.0:
		stealth_status_changed.emit(step_noise, silent_move)

	_footstep_timer -= delta * (horiz_speed / WALK_SPEED)
	if _footstep_timer <= 0.0:
		_footstep_timer = 0.38 if not is_crouching else 0.48
		var stream := _sfx_foot_concrete
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			var obj := col.get_collider()
			if obj and obj is Node and (obj as Node).is_in_group("wood_floor"):
				stream = _sfx_foot_wood
				break
		if _sfx_foot_player and stream:
			_sfx_foot_player.stream = stream
			_sfx_foot_player.pitch_scale = randf_range(0.88, 1.14)
			_sfx_foot_player.volume_db = -24.0 if silent_move else (1.5 if loud_move else -6.0)
			_sfx_foot_player.play()
		if not silent_move:
			_emit_noise(step_noise, "Бег" if loud_move else "Шаги")


func _handle_camera_fx(delta: float) -> void:
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 1.0:
		_bob_time += delta * horiz_speed * 1.45
	_land_dip = lerpf(_land_dip, 0.0, clampf(delta * 11.0, 0.0, 1.0))
	_step_cam_offset = lerpf(_step_cam_offset, 0.0, clampf(delta * 18.0, 0.0, 1.0))

	var bob_y := sin(_bob_time * 2.0) * 0.032 * clampf(horiz_speed / SPRINT_SPEED, 0.0, 1.0)
	var bob_x := cos(_bob_time) * 0.022 * clampf(horiz_speed / SPRINT_SPEED, 0.0, 1.0)

	var shake_vec := Vector3.ZERO
	_roll_jolt = lerpf(_roll_jolt, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	_fov_punch = lerpf(_fov_punch, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	if _shake_intensity > 0.02:
		var k := _shake_intensity
		# Driving heartbeat "knock": faster and harder as the predator closes in
		_shake_time += delta * lerpf(6.0, 16.0, k)
		var beat := pow(maxf(0.0, sin(_shake_time * TAU)), 8.0)

		# Sudden violent jerks on a random cadence
		_jerk_timer -= delta
		if _jerk_timer <= 0.0:
			_jerk_timer = lerpf(0.45, 0.05, k) * randf_range(0.5, 1.5)
			var jamp := lerpf(0.0, 0.17, k)
			_jerk_offset = Vector3(randf_range(-jamp, jamp), randf_range(-jamp, jamp), 0.0)
		_jerk_offset = _jerk_offset.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))

		var s := k * 0.05
		shake_vec = Vector3(randf_range(-s, s), randf_range(-s, s), 0.0) + _jerk_offset
		# Beat SLAMS the view down and sideways
		shake_vec.y -= beat * k * 0.11
		shake_vec.x += randf_range(-1.0, 1.0) * beat * k * 0.06

		_roll_jolt = randf_range(-1.0, 1.0) * beat * k * 0.06
		_fov_punch = beat * k * 9.0
	else:
		_jerk_offset = _jerk_offset.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))

	_head.position.y = _current_eye_y + bob_y - _land_dip + _step_cam_offset
	_camera.position = Vector3(bob_x, 0.0, 0.0) + shake_vec

	# Source-style strafe camera tilt + speed FOV kick (+ jumpscare roll jolt)
	var strafe := Input.get_axis("move_left", "move_right") if (is_on_floor() or air_control > 0.001) else 0.0
	var target_roll := -strafe * deg_to_rad(1.6)
	_camera.rotation.z = lerpf(_camera.rotation.z, target_roll, clampf(delta * 10.0, 0.0, 1.0)) + _roll_jolt

	var speed_ratio := clampf((horiz_speed - WALK_SPEED) / (MAX_BHOP_SPEED - WALK_SPEED), 0.0, 1.0)
	var target_fov := 78.0 + speed_ratio * 13.0 + _fov_punch
	_camera.fov = lerpf(_camera.fov, target_fov, clampf(delta * 8.0, 0.0, 1.0))

	# Subtle Source flashlight sway
	if _flashlight_pivot:
		var sway_x := -strafe * 0.028 + bob_x * 0.6
		var sway_y := -0.10 + bob_y * 0.7
		_flashlight_pivot.position = _flashlight_pivot.position.lerp(Vector3(0.14 + sway_x, sway_y, -0.05), clampf(delta * 12.0, 0.0, 1.0))


func _handle_interaction_prompt() -> void:
	var prompt := ""
	if _interact_ray.is_colliding():
		var hit := _interact_ray.get_collider()
		if hit and hit is Node:
			var n := hit as Node
			if n.has_meta("door_ref"):
				var door := n.get_meta("door_ref") as SchoolDoor
				if door:
					prompt = door.get_prompt_text()
			elif n.has_meta("gate_ref"):
				var gate := n.get_meta("gate_ref") as ExitGate
				if gate:
					prompt = gate.get_prompt_text(_keys_found, _keys_total)
			elif n is KeyPickup:
				prompt = (n as KeyPickup).get_prompt_text()

	if prompt != _last_prompt:
		_last_prompt = prompt
		interaction_prompt_changed.emit(prompt)


func _try_interact() -> void:
	if not _interact_ray.is_colliding():
		return
	var hit := _interact_ray.get_collider()
	if not hit or not (hit is Node):
		return
	var n := hit as Node
	if n.has_meta("door_ref"):
		var door := n.get_meta("door_ref") as SchoolDoor
		if door:
			door.interact(global_position)
			var door_noise := 6.0 if is_stealth_silent() else (32.0 if is_loud_sprint() else 20.0)
			_emit_noise(door_noise, "Дверь")
	elif n.has_meta("gate_ref"):
		var gate := n.get_meta("gate_ref") as ExitGate
		if gate:
			gate.interact()
	elif n is KeyPickup:
		(n as KeyPickup).collect()
		_emit_noise(10.0, "Ключ")


func _handle_heartbeat(delta: float) -> void:
	var need_hb := is_exhausted or _shake_intensity > 0.35
	if not need_hb:
		_heartbeat_timer = 0.0
		return
	_heartbeat_timer -= delta
	if _heartbeat_timer <= 0.0:
		_heartbeat_timer = lerpf(0.95, 0.45, maxf(_shake_intensity, 0.4 if is_exhausted else 0.0))
		if _sfx_heartbeat_player and _sfx_heartbeat:
			_sfx_heartbeat_player.volume_db = lerpf(-14.0, -3.0, _shake_intensity)
			_sfx_heartbeat_player.play()


func _play_ui_sfx(stream: AudioStream, pitch: float, vol_db: float) -> void:
	if _sfx_player and stream:
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = pitch
		_sfx_player.volume_db = vol_db
		_sfx_player.play()
