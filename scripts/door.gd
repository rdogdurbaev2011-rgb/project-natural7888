class_name SchoolDoor
extends Node3D

@export var door_width: float = 1.25
@export var door_height: float = 2.45
@export var door_thickness: float = 0.08
@export var open_angle_deg: float = 92.0
@export var swing_speed: float = 8.5
@export var is_double_leaf: bool = false
@export var door_label: String = "дверь"

var is_open: bool = false
var breach_lock_timer: float = 0.0
var last_player_close_time: float = -100.0

var _target_angle: float = 0.0
var _current_angle: float = 0.0
var _shake_timer: float = 0.0
var _hinge_a: Node3D
var _hinge_b: Node3D
var _audio: AudioStreamPlayer3D

var _sfx_open: AudioStream
var _sfx_slam: AudioStream
var _sfx_bang: AudioStream


func _ready() -> void:
	_sfx_open = load("res://assets/audio/sfx_door_open.wav")
	_sfx_slam = load("res://assets/audio/sfx_door_slam.wav")
	_sfx_bang = load("res://assets/audio/sfx_door_bang.wav")
	_build_visuals_and_collision()


func _build_visuals_and_collision() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_texture = load("res://assets/textures/tex_wood_desk.png")
	wood_mat.albedo_color = Color(0.58, 0.48, 0.42)
	wood_mat.roughness = 0.82

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_texture = load("res://assets/textures/tex_metal_rust.png")
	metal_mat.metallic = 0.45
	metal_mat.roughness = 0.6

	_audio = AudioStreamPlayer3D.new()
	_audio.position = Vector3(0.0, door_height * 0.5, 0.0)
	_audio.max_distance = 32.0
	_audio.unit_size = 3.5
	add_child(_audio)

	if is_double_leaf:
		var leaf_w := door_width * 0.5 - 0.015
		_hinge_a = _create_leaf("LeafLeft", Vector3(-door_width * 0.5, 0.0, 0.0), leaf_w, 1.0, wood_mat, metal_mat)
		_hinge_b = _create_leaf("LeafRight", Vector3(door_width * 0.5, 0.0, 0.0), leaf_w, -1.0, wood_mat, metal_mat)
	else:
		_hinge_a = _create_leaf("LeafSingle", Vector3(-door_width * 0.5, 0.0, 0.0), door_width, 1.0, wood_mat, metal_mat)


func _create_leaf(leaf_name: String, hinge_pos: Vector3, leaf_w: float, dir_sign: float, wood_mat: Material, metal_mat: Material) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = leaf_name
	hinge.position = hinge_pos
	add_child(hinge)

	var body := StaticBody3D.new()
	# Layer 3 (bit 4) = doors
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_meta("door_ref", self)
	body.add_to_group("door_collider")
	hinge.add_child(body)

	var center_x := dir_sign * leaf_w * 0.5
	var center_y := door_height * 0.5

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(leaf_w, door_height, door_thickness)
	col.shape = box
	col.position = Vector3(center_x, center_y, 0.0)
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(leaf_w, door_height, door_thickness)
	mesh_inst.mesh = mesh
	mesh_inst.material_override = wood_mat
	mesh_inst.position = Vector3(center_x, center_y, 0.0)
	hinge.add_child(mesh_inst)

	# Door handle + window slit bar accent
	var handle := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.14, 0.04, door_thickness + 0.07)
	handle.mesh = hbox
	handle.material_override = metal_mat
	handle.position = Vector3(dir_sign * (leaf_w - 0.14), 1.05, 0.0)
	hinge.add_child(handle)

	return hinge


func _process(delta: float) -> void:
	if breach_lock_timer > 0.0:
		breach_lock_timer = maxf(0.0, breach_lock_timer - delta)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)

	_current_angle = lerpf(_current_angle, _target_angle, clampf(swing_speed * delta, 0.0, 1.0))
	var jitter := 0.0
	if _shake_timer > 0.0 and not is_open:
		jitter = sin(Time.get_ticks_msec() * 0.065) * deg_to_rad(4.2)

	if _hinge_a:
		_hinge_a.rotation.y = _current_angle + jitter
	if _hinge_b:
		_hinge_b.rotation.y = -_current_angle - jitter


func get_prompt_text() -> String:
	if breach_lock_timer > 0.0:
		return "Петли заклинило..."
	return "[E] Закрыть " + door_label if is_open else "[E] Открыть " + door_label


func interact(actor_pos: Vector3) -> void:
	if breach_lock_timer > 0.0:
		return
	if is_open:
		close_door()
	else:
		open_door(actor_pos)


func open_door(actor_pos: Vector3) -> void:
	is_open = true
	var local_actor := to_local(actor_pos)
	# Swing away from whoever opened it
	var sign_dir := -1.0 if local_actor.z >= 0.0 else 1.0
	if is_double_leaf:
		sign_dir = -1.0 if local_actor.z >= 0.0 else 1.0
	_target_angle = deg_to_rad(open_angle_deg) * sign_dir
	swing_speed = 8.5
	_play_sfx(_sfx_open, randf_range(0.92, 1.08))


func close_door(by_player: bool = true) -> void:
	is_open = false
	_target_angle = 0.0
	swing_speed = 10.5
	if by_player:
		last_player_close_time = Time.get_ticks_msec() * 0.001
	_play_sfx(_sfx_slam, randf_range(0.95, 1.05))


func was_closed_recently_by_player(window_sec: float = 3.5) -> bool:
	return (Time.get_ticks_msec() * 0.001 - last_player_close_time) <= window_sec


func ai_open_door(ai_pos: Vector3, aggressive_slam: bool = false) -> void:
	is_open = true
	breach_lock_timer = 1.15 if aggressive_slam else 0.45
	var local_ai := to_local(ai_pos)
	var sign_dir := -1.0 if local_ai.z >= 0.0 else 1.0
	_target_angle = deg_to_rad(open_angle_deg + (12.0 if aggressive_slam else 0.0)) * sign_dir
	swing_speed = 18.0 if aggressive_slam else 9.0
	_play_sfx(_sfx_slam if aggressive_slam else _sfx_open, 0.88 if aggressive_slam else randf_range(0.94, 1.06))


func play_bang_effect() -> void:
	_shake_timer = 0.28
	_play_sfx(_sfx_bang, randf_range(0.88, 1.05))


func force_breach_open(enemy_pos: Vector3) -> void:
	is_open = true
	breach_lock_timer = 1.6
	var local_enemy := to_local(enemy_pos)
	var sign_dir := -1.0 if local_enemy.z >= 0.0 else 1.0
	_target_angle = deg_to_rad(open_angle_deg + 14.0) * sign_dir
	swing_speed = 24.0
	_play_sfx(_sfx_slam, 0.82)


func _play_sfx(stream: AudioStream, pitch: float) -> void:
	if _audio and stream:
		_audio.stream = stream
		_audio.pitch_scale = pitch
		_audio.play()
