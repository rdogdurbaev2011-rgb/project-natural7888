class_name ExitGate
extends Node3D

signal escaped

var is_unlocked: bool = false
var _door_left: Node3D
var _door_right: Node3D
var _status_light: OmniLight3D
var _unlock_audio: AudioStreamPlayer3D
var _open_amount: float = 0.0
var _escaped_triggered: bool = false


func _ready() -> void:
	_build_gate()


func _build_gate() -> void:
	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_texture = load("res://assets/textures/tex_metal_rust.png")
	rust_mat.metallic = 0.55
	rust_mat.roughness = 0.65

	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_texture = load("res://assets/textures/tex_fence_alpha.png")
	grate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	grate_mat.alpha_scissor_threshold = 0.4
	grate_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Gate posts
	for sx in [-2.6, 2.6]:
		var post := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.45, 3.6, 0.45)
		post.mesh = pmesh
		post.material_override = rust_mat
		post.position = Vector3(sx, 1.8, 0.0)
		add_child(post)

		var pbody := StaticBody3D.new()
		pbody.collision_layer = 1
		var pcol := CollisionShape3D.new()
		var pbox := BoxShape3D.new()
		pbox.size = Vector3(0.45, 3.6, 0.45)
		pcol.shape = pbox
		pcol.position = Vector3(sx, 1.8, 0.0)
		pbody.add_child(pcol)
		add_child(pbody)

	# Overhead sign bar
	var header := MeshInstance3D.new()
	var hmesh := BoxMesh.new()
	hmesh.size = Vector3(5.65, 0.35, 0.35)
	header.mesh = hmesh
	header.material_override = rust_mat
	header.position = Vector3(0.0, 3.55, 0.0)
	add_child(header)

	# Gate status beacon
	_status_light = OmniLight3D.new()
	_status_light.position = Vector3(0.0, 3.2, -0.5)
	_status_light.light_color = Color(1.0, 0.16, 0.12)
	_status_light.light_energy = 2.2
	_status_light.omni_range = 8.5
	add_child(_status_light)

	_door_left = _make_gate_wing(-2.35, 1.0, rust_mat, grate_mat)
	_door_right = _make_gate_wing(2.35, -1.0, rust_mat, grate_mat)

	# Interaction / trigger zone
	var zone := Area3D.new()
	zone.collision_layer = 8 # interactable
	zone.collision_mask = 16 # player
	zone.set_meta("gate_ref", self)
	zone.add_to_group("exit_gate")
	var zcol := CollisionShape3D.new()
	var zbox := BoxShape3D.new()
	zbox.size = Vector3(4.8, 3.0, 2.4)
	zcol.shape = zbox
	zcol.position = Vector3(0.0, 1.5, 0.0)
	zone.add_child(zcol)
	add_child(zone)
	zone.body_entered.connect(_on_zone_body_entered)

	_unlock_audio = AudioStreamPlayer3D.new()
	_unlock_audio.stream = load("res://assets/audio/sfx_gate_unlock.wav")
	_unlock_audio.max_distance = 75.0
	_unlock_audio.unit_size = 6.0
	add_child(_unlock_audio)


func _make_gate_wing(pivot_x: float, dir_sign: float, rust_mat: Material, grate_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(pivot_x, 0.0, 0.0)
	add_child(pivot)

	var body := StaticBody3D.new()
	body.collision_layer = 1 # world blocker while locked
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.35, 3.2, 0.16)
	col.shape = box
	col.position = Vector3(dir_sign * 1.175, 1.6, 0.0)
	body.add_child(col)
	pivot.add_child(body)

	var frame_top := MeshInstance3D.new()
	var ft := BoxMesh.new()
	ft.size = Vector3(2.35, 0.12, 0.12)
	frame_top.mesh = ft
	frame_top.material_override = rust_mat
	frame_top.position = Vector3(dir_sign * 1.175, 3.15, 0.0)
	pivot.add_child(frame_top)

	var frame_bot := MeshInstance3D.new()
	frame_bot.mesh = ft
	frame_bot.material_override = rust_mat
	frame_bot.position = Vector3(dir_sign * 1.175, 0.12, 0.0)
	pivot.add_child(frame_bot)

	var mesh := MeshInstance3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(2.35, 3.0, 0.06)
	mesh.mesh = qm
	mesh.material_override = grate_mat
	mesh.position = Vector3(dir_sign * 1.175, 1.62, 0.0)
	pivot.add_child(mesh)

	return pivot


func _process(delta: float) -> void:
	if is_unlocked and _open_amount < 1.0:
		_open_amount = minf(1.0, _open_amount + delta * 1.35)
		var ang := deg_to_rad(88.0) * _open_amount
		_door_left.rotation.y = ang
		_door_right.rotation.y = -ang


func unlock_gate() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	_status_light.light_color = Color(0.22, 1.0, 0.42)
	_status_light.light_energy = 3.5
	if _unlock_audio:
		_unlock_audio.play()


func get_prompt_text(keys_found: int, keys_total: int) -> String:
	if is_unlocked:
		return "[E] Выйти за ворота и сбежать!"
	return "Ворота заперты! Соберите ключи: %d / %d" % [keys_found, keys_total]


func interact() -> void:
	if is_unlocked and not _escaped_triggered:
		_escaped_triggered = true
		escaped.emit()


func _on_zone_body_entered(body: Node3D) -> void:
	if is_unlocked and not _escaped_triggered and body.is_in_group("player"):
		_escaped_triggered = true
		escaped.emit()
