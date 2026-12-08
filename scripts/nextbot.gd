class_name NextbotChaser
extends CharacterBody3D

signal caught_player
signal proximity_updated(proximity_0_1: float, distance_m: float)
signal ai_alerted_by_sound(world_pos: Vector3)

const Fredbear3DScript = preload("res://scripts/fredbear_3d.gd")

enum AIState {
	PATROL,
	INVESTIGATE,
	CHASE,
}

const GRAVITY := 16.5
const KILL_DISTANCE := 1.42

var is_active: bool = false
var base_speed: float = 7.45
var nightmare_bonus: float = 0.0
var monster_type: int = GameSettings.MonsterType.NEXTBOT
var ai_state: int = AIState.PATROL

var _target_player: PlayerController
var _patrol_points: Array[Vector3] = []
var _nav_agent: NavigationAgent3D
var _visual_mesh: MeshInstance3D
var _fredbear_rig: Fredbear3D
var _shader_mat: ShaderMaterial
var _aura_light: OmniLight3D
var _loop_audio: AudioStreamPlayer3D
var _metal_foot_audio: AudioStreamPlayer3D
var _sfx_metal_1: AudioStream
var _sfx_metal_2: AudioStream
var _door_ray: RayCast3D
var _jump_low_ray: RayCast3D
var _jump_high_ray: RayCast3D

var _repath_timer: float = 0.0
var _has_los: bool = false
var _last_seen_pos: Vector3 = Vector3.ZERO
var _last_seen_dir: Vector3 = Vector3.ZERO
var _chase_memory_timer: float = 0.0
var _investigate_pos: Vector3 = Vector3.ZERO
var _investigate_timer: float = 0.0
var _scan_timer: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_timer: float = 0.0
var _time_since_clue: float = 0.0

var _opening_door: SchoolDoor = null
var _door_open_timer: float = 0.0
var _door_slam_mode: bool = false
var _bang_tick: float = 0.0

var _current_speed: float = 0.0
var _stuck_check_timer: float = 0.0
var _stuck_last_pos: Vector3 = Vector3.ZERO
var _glide_dir: Vector3 = Vector3.FORWARD
var _link_travel_timer: float = 0.0
var _link_duration: float = 0.45
var _link_start: Vector3 = Vector3.ZERO
var _link_end: Vector3 = Vector3.ZERO
var _speed_ramp: float = 0.0
var _chase_jump_cooldown: float = 1.8
var _was_on_floor: bool = true
var _jumpscare_cam: Camera3D = null
var _jumpscare_3d_active: bool = false


func _ready() -> void:
	collision_layer = 32 # Layer 6 = enemy
	collision_mask = 1   # Layer 1 = solid world only (doors handled via door raycast)
	floor_max_angle = deg_to_rad(55.0)
	_build_nextbot()


func _build_nextbot() -> void:
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.36
	cyl.height = 2.10
	col.shape = cyl
	col.position = Vector3(0.0, 1.08, 0.0)
	add_child(col)

	# Classic 2D Nextbot billboard quad
	_visual_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.70, 2.35)
	_visual_mesh.mesh = quad
	_visual_mesh.position = Vector3(0.0, 1.28, 0.0)
	_visual_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = load("res://assets/shaders/nextbot.gdshader")
	var tex_path := "res://assets/textures/tex_nextbot.png"
	if not ResourceLoader.exists(tex_path):
		tex_path = "res://assets/textures/tex_nextbot_fallback.png"
	_shader_mat.set_shader_parameter("albedo_tex", load(tex_path))
	_shader_mat.set_shader_parameter("glitch_strength", 0.16)
	_shader_mat.set_shader_parameter("proximity_intensity", 0.0)
	_shader_mat.set_shader_parameter("use_luma_key", false)
	_visual_mesh.material_override = _shader_mat
	add_child(_visual_mesh)

	# Full 3D Articulated Fredbear Rig
	_fredbear_rig = Fredbear3DScript.new()
	_fredbear_rig.visible = false
	_fredbear_rig.footstep_impact.connect(_play_metal_step)
	add_child(_fredbear_rig)

	_aura_light = OmniLight3D.new()
	_aura_light.position = Vector3(0.0, 1.45, 0.0)
	_aura_light.light_color = Color(0.88, 0.14, 0.14)
	_aura_light.light_energy = 0.9
	_aura_light.omni_range = 5.2
	_aura_light.omni_attenuation = 1.6
	_aura_light.shadow_enabled = false
	add_child(_aura_light)

	_nav_agent = NavigationAgent3D.new()
	_nav_agent.path_desired_distance = 0.72
	_nav_agent.target_desired_distance = 0.65
	_nav_agent.path_max_distance = 3.2
	_nav_agent.link_reached.connect(_on_nav_link_reached)
	add_child(_nav_agent)

	_door_ray = RayCast3D.new()
	_door_ray.position = Vector3(0.0, 1.15, 0.0)
	_door_ray.target_position = Vector3(0.0, 0.0, -1.65)
	_door_ray.collision_mask = 4 # Layer 3 = doors
	_door_ray.collide_with_bodies = true
	add_child(_door_ray)

	_jump_low_ray = RayCast3D.new()
	_jump_low_ray.position = Vector3(0.0, 0.48, 0.0)
	_jump_low_ray.target_position = Vector3(0.0, 0.0, -1.35)
	_jump_low_ray.collision_mask = 1 | 2 # world | props
	add_child(_jump_low_ray)

	_jump_high_ray = RayCast3D.new()
	_jump_high_ray.position = Vector3(0.0, 1.60, 0.0)
	_jump_high_ray.target_position = Vector3(0.0, 0.0, -1.35)
	_jump_high_ray.collision_mask = 1
	add_child(_jump_high_ray)

	_loop_audio = AudioStreamPlayer3D.new()
	_loop_audio.position = Vector3(0.0, 1.4, 0.0)
	var stream := load("res://assets/audio/sfx_nextbot_loop.wav")
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_loop_audio.stream = stream
	_loop_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_loop_audio.unit_size = 5.8
	_loop_audio.max_distance = 65.0
	_loop_audio.max_db = 4.0
	_loop_audio.volume_db = 0.0
	add_child(_loop_audio)

	_sfx_metal_1 = load("res://assets/audio/sfx_metal_step_1.wav")
	_sfx_metal_2 = load("res://assets/audio/sfx_metal_step_2.wav")
	_metal_foot_audio = AudioStreamPlayer3D.new()
	_metal_foot_audio.position = Vector3(0.0, 0.2, 0.0)
	_metal_foot_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_metal_foot_audio.unit_size = 6.8
	_metal_foot_audio.max_distance = 65.0
	_metal_foot_audio.max_db = 5.0
	_metal_foot_audio.volume_db = 3.0
	add_child(_metal_foot_audio)

	configure_monster(GameSettings.monster_type)


func set_patrol_waypoints(pts: Array[Vector3]) -> void:
	_patrol_points = pts.duplicate()


func configure_monster(type: int) -> void:
	monster_type = type
	if monster_type == GameSettings.MonsterType.FREDBEAR:
		base_speed = 9.65
		if _visual_mesh:
			_visual_mesh.visible = false
		if _fredbear_rig:
			_fredbear_rig.visible = true
			_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.IDLE)
		if _aura_light:
			_aura_light.light_color = Color(1.0, 0.62, 0.16)
			_aura_light.light_energy = 1.45
			_aura_light.omni_range = 6.2
		if _loop_audio:
			var st := load("res://assets/audio/sfx_fredbear_loop.wav")
			if st is AudioStreamWAV:
				(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_loop_audio.stream = st
			_loop_audio.unit_size = 6.2
	else:
		base_speed = 7.45
		if _visual_mesh:
			_visual_mesh.visible = true
			if _visual_mesh.mesh is QuadMesh:
				(_visual_mesh.mesh as QuadMesh).size = Vector2(1.70, 2.35)
				_visual_mesh.position.y = 1.28
		if _fredbear_rig:
			_fredbear_rig.visible = false
		if _shader_mat:
			var tex: Texture2D = load("res://assets/textures/tex_nextbot.png")
			if not tex:
				tex = load("res://assets/textures/tex_nextbot_fallback.png")
			_shader_mat.set_shader_parameter("albedo_tex", tex)
			_shader_mat.set_shader_parameter("glitch_strength", 0.16)
		if _aura_light:
			_aura_light.light_color = Color(0.88, 0.14, 0.14)
			_aura_light.light_energy = 0.9
			_aura_light.omni_range = 5.2
		if _loop_audio:
			var st := load("res://assets/audio/sfx_nextbot_loop.wav")
			if st is AudioStreamWAV:
				(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_loop_audio.stream = st
			_loop_audio.unit_size = 5.8


func _play_metal_step() -> void:
	if not _metal_foot_audio or monster_type != GameSettings.MonsterType.FREDBEAR:
		return
	var s: AudioStream = _sfx_metal_1 if (randi() % 2 == 0) else _sfx_metal_2
	if s:
		_metal_foot_audio.stream = s
		_metal_foot_audio.pitch_scale = randf_range(0.90, 1.10)
		_metal_foot_audio.play()


func trigger_jump(impulse: float = 6.6) -> void:
	velocity.y = impulse
	floor_snap_length = 0.0
	if monster_type == GameSettings.MonsterType.FREDBEAR:
		_play_metal_step()


func hear_noise(world_pos: Vector3, radius: float) -> void:
	if not is_active or radius <= 0.1:
		return
	var ear_mult := 1.22 if monster_type == GameSettings.MonsterType.FREDBEAR else 1.0
	var floor_mult := 0.86 if absf(world_pos.y - global_position.y) > 3.2 else 1.0
	var eff_radius := radius * ear_mult * floor_mult
	if global_position.distance_to(world_pos) <= eff_radius:
		_investigate_pos = world_pos
		_time_since_clue = 0.0
		if ai_state != AIState.CHASE or not _has_los:
			ai_state = AIState.INVESTIGATE
			_investigate_timer = 7.0
			_scan_timer = 0.0
			_nav_agent.target_position = _investigate_pos
			ai_alerted_by_sound.emit(world_pos)


func start_hunting(player: PlayerController, is_nightmare: bool) -> void:
	_target_player = player
	nightmare_bonus = 0.95 if is_nightmare else 0.0
	is_active = true
	_jumpscare_3d_active = false
	_jumpscare_cam = null
	_opening_door = null
	_door_open_timer = 0.0
	_link_travel_timer = 0.0
	_speed_ramp = 0.0
	_chase_jump_cooldown = 1.5
	_chase_memory_timer = 0.0
	_scan_timer = 0.0
	_time_since_clue = 0.0
	_stuck_last_pos = global_position
	_last_seen_pos = Vector3(0.0, 0.25, -4.0)
	_investigate_pos = Vector3(0.0, 0.25, -4.0)
	ai_state = AIState.PATROL
	_pick_next_patrol_target()
	if _loop_audio and not _loop_audio.playing:
		_loop_audio.play()


func stop_hunting() -> void:
	is_active = false
	velocity = Vector3.ZERO
	if _loop_audio and _loop_audio.playing:
		_loop_audio.stop()


func start_3d_jumpscare(cam: Camera3D) -> void:
	stop_hunting()
	_jumpscare_cam = cam
	_jumpscare_3d_active = true
	if _fredbear_rig:
		_fredbear_rig.visible = true
		_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.JUMPSCARE)
	_position_3d_jumpscare(0.0)


func _position_3d_jumpscare(delta: float) -> void:
	if not _jumpscare_cam or not is_instance_valid(_jumpscare_cam):
		return
	var cam_xf := _jumpscare_cam.global_transform
	var fwd := -cam_xf.basis.z
	var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	flat_fwd = flat_fwd.normalized()

	var target_pos := cam_xf.origin + fwd * 0.96 - Vector3(0.0, 2.24, 0.0)
	target_pos += Vector3(randf_range(-0.035, 0.035), randf_range(-0.035, 0.035), randf_range(-0.035, 0.035))
	global_position = target_pos
	if _fredbear_rig:
		_fredbear_rig.rotation.y = atan2(flat_fwd.x, flat_fwd.z)
		_fredbear_rig.update_animation(delta, 0.0, 0.0)


func set_escalation(keys_found: int, keys_total: int) -> void:
	var frac := float(keys_found) / float(maxi(1, keys_total))
	_speed_ramp = frac * 0.75


func _on_nav_link_reached(details: Dictionary) -> void:
	if not is_active:
		return
	var start_pos: Vector3 = details.get("link_entry_position", global_position)
	var end_pos: Vector3 = details.get("link_exit_position", global_position)
	if start_pos.distance_to(end_pos) > 0.4:
		_link_start = global_position
		_link_end = end_pos
		_link_duration = 0.50 if monster_type == GameSettings.MonsterType.FREDBEAR else 0.42
		_link_travel_timer = _link_duration
		if monster_type == GameSettings.MonsterType.FREDBEAR:
			_play_metal_step()


func _pick_next_patrol_target() -> void:
	_patrol_timer = randf_range(7.5, 11.5)
	if _patrol_points.is_empty():
		_patrol_target = Vector3(0.0, 0.25, -12.0)
	elif _target_player and _time_since_clue > 13.0:
		# Bias patrol subtly toward general floor/wing so game stays tense without wallhacks
		var near_pts: Array[Vector3] = []
		for pt in _patrol_points:
			if pt.distance_to(_target_player.global_position) < 25.0:
				near_pts.append(pt)
		if not near_pts.is_empty() and randf() < 0.65:
			_patrol_target = near_pts[randi() % near_pts.size()]
		else:
			_patrol_target = _patrol_points[randi() % _patrol_points.size()]
	else:
		_patrol_target = _patrol_points[randi() % _patrol_points.size()]
	_nav_agent.target_position = _patrol_target


func _physics_process(delta: float) -> void:
	if _jumpscare_3d_active:
		_position_3d_jumpscare(delta)
		return

	if not is_active or not _target_player:
		return

	var is_fred := (monster_type == GameSettings.MonsterType.FREDBEAR)
	var dist := global_position.distance_to(_target_player.global_position)
	var prox := clampf(1.0 - (dist / 32.0), 0.0, 1.0)
	proximity_updated.emit(prox, dist)

	var t := Time.get_ticks_msec() * 0.001
	if not is_fred:
		_visual_mesh.position.y = 1.28 + sin(t * 7.5) * 0.045
		if _shader_mat:
			_shader_mat.set_shader_parameter("proximity_intensity", prox)
			_shader_mat.set_shader_parameter("glitch_strength", 0.14 + prox * 0.55)
	if _aura_light:
		_aura_light.light_energy = (1.15 if is_fred else 0.75) + prox * 1.15
	if _loop_audio:
		_loop_audio.pitch_scale = 0.94 + prox * 0.18 + sin(t * 5.2) * 0.03

	# Sight check (scales with player flashlight & crouch stealth)
	_has_los = _check_sight(dist)
	if _has_los:
		ai_state = AIState.CHASE
		_last_seen_pos = _target_player.global_position
		var flat_v := Vector3(_target_player.velocity.x, 0.0, _target_player.velocity.z)
		_last_seen_dir = flat_v.normalized() if flat_v.length_squared() > 0.25 else Vector3.ZERO
		_chase_memory_timer = 2.4
		_time_since_clue = 0.0
		_scan_timer = 0.0
	else:
		_time_since_clue += delta
		if ai_state == AIState.CHASE:
			_chase_memory_timer -= delta
			if _chase_memory_timer <= 0.0:
				ai_state = AIState.INVESTIGATE
				_investigate_pos = _last_seen_pos
				_investigate_timer = 5.5

	# Update AI target path based on state
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		match ai_state:
			AIState.CHASE:
				_repath_timer = 0.14
				if _has_los:
					_nav_agent.target_position = _target_player.global_position
				else:
					_nav_agent.target_position = _last_seen_pos + _last_seen_dir * 2.5
			AIState.INVESTIGATE:
				_repath_timer = 0.35
				_nav_agent.target_position = _investigate_pos
			AIState.PATROL:
				_repath_timer = 0.55
				_nav_agent.target_position = _patrol_target

	# State timeouts & room scanning
	if ai_state == AIState.INVESTIGATE:
		_investigate_timer -= delta
		if global_position.distance_to(_investigate_pos) < 1.65:
			if _scan_timer <= 0.0:
				_scan_timer = 1.35
		if _scan_timer > 0.0:
			_scan_timer -= delta
			velocity.x = 0.0
			velocity.z = 0.0
			if not is_on_floor():
				velocity.y -= GRAVITY * delta
			move_and_slide()
			if is_fred and _fredbear_rig:
				_fredbear_rig.rotation.y += sin(t * 4.5) * delta * 1.8
				_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.IDLE)
				_fredbear_rig.update_animation(delta, 0.0, velocity.y)
			if _scan_timer <= 0.0:
				ai_state = AIState.PATROL
				_pick_next_patrol_target()
			_check_kill_player()
			return
		elif _investigate_timer <= 0.0:
			ai_state = AIState.PATROL
			_pick_next_patrol_target()
	elif ai_state == AIState.PATROL:
		_patrol_timer -= delta
		if global_position.distance_to(_patrol_target) < 1.8 or _patrol_timer <= 0.0:
			_pick_next_patrol_target()

	# Parabolic jump / link traversal across windows and balcony drop
	if _link_travel_timer > 0.0:
		_link_travel_timer = maxf(0.0, _link_travel_timer - delta)
		var alpha := 1.0 - (_link_travel_timer / _link_duration)
		var arc_h := 1.15 if is_fred else 0.15
		global_position = _link_start.lerp(_link_end, alpha) + Vector3.UP * sin(alpha * PI) * arc_h
		if is_fred and _fredbear_rig:
			var link_dir := _link_end - _link_start
			if Vector2(link_dir.x, link_dir.z).length_squared() > 0.01:
				_fredbear_rig.rotation.y = atan2(-link_dir.x, -link_dir.z)
			_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.JUMP)
			_fredbear_rig.update_animation(delta, base_speed, cos(alpha * PI) * 6.0)
			if _link_travel_timer <= 0.0:
				_fredbear_rig.trigger_landing()
		_check_kill_player()
		return

	# Smart Door Opening / Forced Entry
	if _opening_door:
		if not is_instance_valid(_opening_door) or _opening_door.is_open:
			_opening_door = null
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			if not is_on_floor():
				velocity.y -= GRAVITY * delta
			move_and_slide()
			_door_open_timer -= delta
			if _door_slam_mode:
				_bang_tick -= delta
				if _bang_tick <= 0.0:
					_bang_tick = 0.45 if is_fred else 0.55
					_opening_door.play_bang_effect()
			if _door_open_timer <= 0.0:
				_opening_door.ai_open_door(global_position, _door_slam_mode)
				_opening_door = null
			if is_fred and _fredbear_rig:
				_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.BASH if _door_slam_mode else Fredbear3DScript.AnimState.IDLE)
				_fredbear_rig.update_animation(delta, 0.0, velocity.y)
			return

	# Navigation direction
	var next_pt := _nav_agent.get_next_path_position()
	var to_next := next_pt - global_position
	var flat_dir := Vector3(to_next.x, 0.0, to_next.z)
	if flat_dir.length_squared() < 0.01:
		var target_fallback := _target_player.global_position if ai_state == AIState.CHASE else (_investigate_pos if ai_state == AIState.INVESTIGATE else _patrol_target)
		var direct := target_fallback - global_position
		flat_dir = Vector3(direct.x, 0.0, direct.z)
	if flat_dir.length_squared() > 0.0001:
		_glide_dir = _glide_dir.lerp(flat_dir.normalized(), clampf(delta * 10.0, 0.0, 1.0)).normalized()

	# Check if closed door is ahead -> AI opens it!
	_door_ray.target_position = Vector3(_glide_dir.x, 0.0, _glide_dir.z) * 1.55
	_door_ray.force_raycast_update()
	if _door_ray.is_colliding():
		var hit := _door_ray.get_collider()
		if hit and hit is Node and (hit as Node).has_meta("door_ref"):
			var door := (hit as Node).get_meta("door_ref") as SchoolDoor
			if door and not door.is_open:
				_opening_door = door
				# Slam briefly if player just shut it in his face during chase; otherwise open cleanly!
				_door_slam_mode = (ai_state == AIState.CHASE and door.was_closed_recently_by_player(3.5))
				if _door_slam_mode:
					_door_open_timer = 1.15 if is_fred else 1.45
				else:
					_door_open_timer = 0.42
				_bang_tick = 0.0
				return

	var on_floor := is_on_floor()
	if is_fred and not _was_on_floor and on_floor and _fredbear_rig:
		_fredbear_rig.trigger_landing()

	# Fredbear obstacle jump & predatory chase leap
	if is_fred and on_floor:
		_chase_jump_cooldown = maxf(0.0, _chase_jump_cooldown - delta)
		_jump_low_ray.target_position = Vector3(_glide_dir.x, 0.0, _glide_dir.z) * 1.35
		_jump_high_ray.target_position = Vector3(_glide_dir.x, 0.0, _glide_dir.z) * 1.35
		_jump_low_ray.force_raycast_update()
		_jump_high_ray.force_raycast_update()

		var obstacle_ahead := _jump_low_ray.is_colliding() and not _jump_high_ray.is_colliding()
		var player_jumped := not _target_player.is_on_floor() and _has_los and dist < 14.0
		var chase_pounce := _has_los and dist > 4.2 and dist < 14.5 and _chase_jump_cooldown <= 0.0

		if obstacle_ahead or (chase_pounce and randf() < 0.08) or (player_jumped and _chase_jump_cooldown <= 0.6):
			trigger_jump(6.7 if obstacle_ahead else 5.8)
			_chase_jump_cooldown = randf_range(2.0, 3.2)
			on_floor = false

	# Speed scaled by AI State
	var max_spd := base_speed + nightmare_bonus + _speed_ramp
	if ai_state == AIState.PATROL:
		max_spd *= 0.74
	elif ai_state == AIState.INVESTIGATE:
		max_spd *= 0.92
	if is_fred and not on_floor:
		max_spd += 1.4
	var accel_rate := 9.5 if is_fred else 6.5
	_current_speed = lerpf(_current_speed, max_spd, clampf(delta * accel_rate, 0.0, 1.0))

	velocity.x = _glide_dir.x * _current_speed
	velocity.z = _glide_dir.z * _current_speed
	if velocity.y > 0.1 or not on_floor:
		floor_snap_length = 0.0
		velocity.y -= GRAVITY * delta
	else:
		floor_snap_length = 0.15
		velocity.y = -0.5

	_was_on_floor = is_on_floor()
	move_and_slide()

	# Rotate & animate 3D Fredbear model
	if is_fred and _fredbear_rig:
		var target_yaw := atan2(-_glide_dir.x, -_glide_dir.z)
		_fredbear_rig.rotation.y = lerp_angle(_fredbear_rig.rotation.y, target_yaw, clampf(delta * 12.0, 0.0, 1.0))
		var horiz_spd := Vector2(velocity.x, velocity.z).length()
		if not is_on_floor():
			_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.JUMP)
		elif horiz_spd > 0.6:
			_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.RUN)
		else:
			_fredbear_rig.set_anim_state(Fredbear3DScript.AnimState.IDLE)
		_fredbear_rig.update_animation(delta, horiz_spd, velocity.y)

	# Anti-stuck watchdog
	_stuck_check_timer += delta
	if _stuck_check_timer >= 1.1:
		_stuck_check_timer = 0.0
		if global_position.distance_to(_stuck_last_pos) < 0.35:
			var nudge := next_pt - global_position
			nudge.y = 0.0
			if nudge.length_squared() > 0.01:
				global_position += nudge.normalized() * 0.65
			if is_fred and is_on_floor():
				trigger_jump(6.2)
			if ai_state == AIState.PATROL:
				_pick_next_patrol_target()
		_stuck_last_pos = global_position

	_check_kill_player()


func _check_sight(dist: float) -> bool:
	if not _target_player:
		return false
	var sight_range := 35.0
	if not _target_player.flashlight_on:
		sight_range = 10.5 if _target_player.is_crouching else 19.0
	if dist > sight_range:
		return false
	var space := get_world_3d().direct_space_state
	var from_pt := global_position + Vector3(0.0, 1.55, 0.0)
	var to_pt := _target_player.global_position + Vector3(0.0, 1.25 if not _target_player.is_crouching else 0.72, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1 | 4) # world | doors
	var res := space.intersect_ray(query)
	return res.is_empty()


func _check_kill_player() -> void:
	if not _target_player or not is_active:
		return
	var p_pos := _target_player.global_position
	var horiz_d := Vector2(p_pos.x - global_position.x, p_pos.z - global_position.z).length()
	var vert_d := absf(p_pos.y - global_position.y)
	if horiz_d <= KILL_DISTANCE and vert_d <= 1.85:
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0.0, 1.25, 0.0),
			p_pos + Vector3(0.0, 1.20, 0.0),
			1 | 4
		)
		if space.intersect_ray(query).is_empty():
			stop_hunting()
			caught_player.emit()
