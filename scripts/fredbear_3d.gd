class_name Fredbear3D
extends Node3D

signal footstep_impact

enum AnimState {
	IDLE,
	RUN,
	JUMP,
	BASH,
	JUMPSCARE,
}

var anim_state: int = AnimState.IDLE

var _pelvis: Node3D
var _spine: Node3D
var _head: Node3D
var _jaw: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _shoulder_l: Node3D
var _shoulder_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _face_light: OmniLight3D

var _run_phase: float = 0.0
var _last_step_half: int = 0
var _land_squash: float = 0.0
var _idle_time: float = 0.0
var _bash_time: float = 0.0
var _jumpscare_time: float = 0.0

var _mat_fur: StandardMaterial3D
var _mat_fur_dark: StandardMaterial3D
var _mat_endo: StandardMaterial3D
var _mat_purple: StandardMaterial3D
var _mat_tooth: StandardMaterial3D
var _mat_eye_socket: StandardMaterial3D
var _mat_pupil: StandardMaterial3D
var _mat_nose: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_build_rig()


func _init_materials() -> void:
	var fur_tex: Texture2D = load("res://assets/textures/tex_fredbear_fur.png")
	var purple_tex: Texture2D = load("res://assets/textures/tex_fredbear_purple.png")
	var rust_tex: Texture2D = load("res://assets/textures/tex_metal_rust.png")

	_mat_fur = StandardMaterial3D.new()
	_mat_fur.albedo_texture = fur_tex
	_mat_fur.albedo_color = Color(0.95, 0.88, 0.72)
	_mat_fur.roughness = 0.86
	_mat_fur.uv1_triplanar = true
	_mat_fur.uv1_scale = Vector3(1.6, 1.6, 1.6)

	_mat_fur_dark = StandardMaterial3D.new()
	_mat_fur_dark.albedo_texture = fur_tex
	_mat_fur_dark.albedo_color = Color(0.55, 0.42, 0.30)
	_mat_fur_dark.roughness = 0.92
	_mat_fur_dark.uv1_triplanar = true

	_mat_endo = StandardMaterial3D.new()
	_mat_endo.albedo_texture = rust_tex
	_mat_endo.albedo_color = Color(0.45, 0.46, 0.50)
	_mat_endo.metallic = 0.82
	_mat_endo.roughness = 0.38

	_mat_purple = StandardMaterial3D.new()
	_mat_purple.albedo_texture = purple_tex
	_mat_purple.albedo_color = Color(0.88, 0.55, 1.0)
	_mat_purple.roughness = 0.72
	_mat_purple.uv1_triplanar = true

	_mat_tooth = StandardMaterial3D.new()
	_mat_tooth.albedo_color = Color(0.84, 0.82, 0.78)
	_mat_tooth.metallic = 0.45
	_mat_tooth.roughness = 0.30

	_mat_eye_socket = StandardMaterial3D.new()
	_mat_eye_socket.albedo_color = Color(0.015, 0.012, 0.015)
	_mat_eye_socket.roughness = 0.95

	_mat_pupil = StandardMaterial3D.new()
	_mat_pupil.albedo_color = Color(1.0, 0.35, 0.65)
	_mat_pupil.emission_enabled = true
	_mat_pupil.emission = Color(1.0, 0.22, 0.58)
	_mat_pupil.emission_energy_multiplier = 4.6

	_mat_nose = StandardMaterial3D.new()
	_mat_nose.albedo_color = Color(0.08, 0.07, 0.08)
	_mat_nose.roughness = 0.25
	_mat_nose.metallic = 0.25


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_rig() -> void:
	# Pelvis root at ~1.02m off floor
	_pelvis = Node3D.new()
	_pelvis.name = "Pelvis"
	_pelvis.position = Vector3(0.0, 1.02, 0.0)
	add_child(_pelvis)

	# Torn brown-gold pelvic casing & steel endoskeleton hip shaft
	var pelvis_mesh := CylinderMesh.new()
	pelvis_mesh.top_radius = 0.34
	pelvis_mesh.bottom_radius = 0.29
	pelvis_mesh.height = 0.24
	_add_mesh(_pelvis, pelvis_mesh, Vector3(0.0, 0.04, 0.0), _mat_fur_dark, Vector3.ZERO, Vector3(1.15, 1.0, 0.88))

	var hip_bar := CylinderMesh.new()
	hip_bar.top_radius = 0.055
	hip_bar.bottom_radius = 0.055
	hip_bar.height = 0.62
	_add_mesh(_pelvis, hip_bar, Vector3(0.0, 0.02, 0.0), _mat_endo, Vector3(0.0, 0.0, PI * 0.5))

	# Spine endoskeleton rod creating iconic Nightmare torn waist gap
	var spine_rod := CylinderMesh.new()
	spine_rod.top_radius = 0.055
	spine_rod.bottom_radius = 0.065
	spine_rod.height = 0.30
	_add_mesh(_pelvis, spine_rod, Vector3(0.0, 0.24, 0.0), _mat_endo)

	# Side waist wires/ribs
	for sx in [-0.14, 0.14]:
		var wire := CylinderMesh.new()
		wire.top_radius = 0.015
		wire.bottom_radius = 0.015
		wire.height = 0.24
		_add_mesh(_pelvis, wire, Vector3(sx, 0.22, -0.04), _mat_endo, Vector3(0.1, 0.0, sx * 0.8))

	# Build Legs
	var legs := _build_leg(-0.24, "Left")
	_hip_l = legs[0]
	_knee_l = legs[1]
	_foot_l = legs[2]
	var legs_r := _build_leg(0.24, "Right")
	_hip_r = legs_r[0]
	_knee_r = legs_r[1]
	_foot_r = legs_r[2]

	# Spine / Upper Torso Pivot
	_spine = Node3D.new()
	_spine.name = "Spine"
	_spine.position = Vector3(0.0, 0.22, 0.0)
	_pelvis.add_child(_spine)

	# Bulky torn Nightmare Fredbear torso
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.38
	torso_mesh.bottom_radius = 0.45
	torso_mesh.height = 0.62
	_add_mesh(_spine, torso_mesh, Vector3(0.0, 0.42, 0.0), _mat_fur, Vector3.ZERO, Vector3(1.15, 1.0, 0.88))

	# Belly darker insert & purple rip patch
	var belly := CylinderMesh.new()
	belly.top_radius = 0.28
	belly.bottom_radius = 0.34
	belly.height = 0.46
	_add_mesh(_spine, belly, Vector3(0.0, 0.40, -0.08), _mat_fur_dark, Vector3.ZERO, Vector3(0.95, 1.0, 0.85))

	var stain := BoxMesh.new()
	stain.size = Vector3(0.18, 0.18, 0.04)
	_add_mesh(_spine, stain, Vector3(-0.14, 0.44, -0.34), _mat_purple, Vector3(0.12, 0.1, 0.4))

	# 4 Metallic Buttons down the chest (-Z front)
	var btn_mesh := SphereMesh.new()
	btn_mesh.radius = 0.032
	btn_mesh.height = 0.05
	for i in range(4):
		_add_mesh(_spine, btn_mesh, Vector3(0.0, 0.52 - float(i) * 0.09, -0.37), _mat_tooth)

	# White ribbed bib & Purple Bowtie
	var bib := BoxMesh.new()
	bib.size = Vector3(0.32, 0.12, 0.08)
	_add_mesh(_spine, bib, Vector3(0.0, 0.66, -0.31), _mat_tooth)

	var bow_center := BoxMesh.new()
	bow_center.size = Vector3(0.08, 0.07, 0.08)
	_add_mesh(_spine, bow_center, Vector3(0.0, 0.67, -0.35), _mat_purple)
	var bow_wing := BoxMesh.new()
	bow_wing.size = Vector3(0.14, 0.10, 0.05)
	_add_mesh(_spine, bow_wing, Vector3(-0.10, 0.67, -0.35), _mat_purple, Vector3(0.0, 0.15, -0.2))
	_add_mesh(_spine, bow_wing, Vector3(0.10, 0.67, -0.35), _mat_purple, Vector3(0.0, -0.15, 0.2))

	# Neck Endoskeleton rod (iconic floating head gap)
	var neck_rod := CylinderMesh.new()
	neck_rod.top_radius = 0.055
	neck_rod.bottom_radius = 0.055
	neck_rod.height = 0.24
	_add_mesh(_spine, neck_rod, Vector3(0.0, 0.78, 0.0), _mat_endo)

	# Head Pivot
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.88, 0.0)
	_spine.add_child(_head)
	_build_head()

	# Build Arms
	var arms_l := _build_arm(-0.50, -1.0, "Left")
	_shoulder_l = arms_l[0]
	_elbow_l = arms_l[1]
	var arms_r := _build_arm(0.50, 1.0, "Right")
	_shoulder_r = arms_r[0]
	_elbow_r = arms_r[1]

	# Dedicated face light for dramatic FNAF 4 3D jumpscare illumination
	_face_light = OmniLight3D.new()
	_face_light.position = Vector3(0.0, 0.12, -0.75)
	_face_light.light_color = Color(1.0, 0.62, 0.35)
	_face_light.light_energy = 0.0
	_face_light.omni_range = 2.6
	_face_light.shadow_enabled = false
	_head.add_child(_face_light)


func _build_head() -> void:
	# Cranium
	var cranium := SphereMesh.new()
	cranium.radius = 0.32
	cranium.height = 0.56
	_add_mesh(_head, cranium, Vector3(0.0, 0.24, 0.0), _mat_fur, Vector3.ZERO, Vector3(1.08, 0.96, 1.0))

	# Brow ridge
	var brow := BoxMesh.new()
	brow.size = Vector3(0.52, 0.11, 0.20)
	_add_mesh(_head, brow, Vector3(0.0, 0.30, -0.25), _mat_fur_dark, Vector3(0.15, 0.0, 0.0))

	# Wide upper muzzle/snout facing -Z
	var muzzle := SphereMesh.new()
	muzzle.radius = 0.24
	muzzle.height = 0.26
	_add_mesh(_head, muzzle, Vector3(0.0, 0.10, -0.24), _mat_fur, Vector3.ZERO, Vector3(1.38, 0.88, 1.05))

	# Bear Nose
	var nose := SphereMesh.new()
	nose.radius = 0.068
	nose.height = 0.09
	_add_mesh(_head, nose, Vector3(0.0, 0.16, -0.47), _mat_nose, Vector3.ZERO, Vector3(1.35, 0.9, 0.85))

	# Deep Sunken Pitch-Black Eye Sockets + Glowing Pinpoint Pink Pupils
	var socket := SphereMesh.new()
	socket.radius = 0.088
	socket.height = 0.16
	var pupil := SphereMesh.new()
	pupil.radius = 0.025
	pupil.height = 0.05
	for sx in [-0.135, 0.135]:
		_add_mesh(_head, socket, Vector3(sx, 0.23, -0.27), _mat_eye_socket)
		_add_mesh(_head, pupil, Vector3(sx, 0.23, -0.345), _mat_pupil)

	# Ears
	var ear := CylinderMesh.new()
	ear.top_radius = 0.105
	ear.bottom_radius = 0.105
	ear.height = 0.06
	var ear_in := CylinderMesh.new()
	ear_in.top_radius = 0.065
	ear_in.bottom_radius = 0.065
	ear_in.height = 0.068
	for sx in [-1.0, 1.0]:
		_add_mesh(_head, ear, Vector3(sx * 0.34, 0.48, -0.02), _mat_fur_dark, Vector3(PI * 0.5, 0.0, sx * -0.28))
		_add_mesh(_head, ear_in, Vector3(sx * 0.34, 0.48, -0.025), _mat_purple, Vector3(PI * 0.5, 0.0, sx * -0.28))

	# Iconic Purple Top Hat
	var brim := CylinderMesh.new()
	brim.top_radius = 0.18
	brim.bottom_radius = 0.18
	brim.height = 0.03
	_add_mesh(_head, brim, Vector3(0.0, 0.51, -0.02), _mat_purple, Vector3(0.08, 0.0, 0.05))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.12
	crown.bottom_radius = 0.11
	crown.height = 0.20
	_add_mesh(_head, crown, Vector3(0.0, 0.61, -0.01), _mat_purple, Vector3(0.08, 0.0, 0.05))

	# Upper row of razor teeth
	_add_teeth_row(_head, Vector3(0.0, 0.02, -0.34), 11, 0.42, true)

	# Hinged Lower Jaw
	_jaw = Node3D.new()
	_jaw.name = "Jaw"
	_jaw.position = Vector3(0.0, 0.00, -0.04)
	_head.add_child(_jaw)

	var jaw_box := BoxMesh.new()
	jaw_box.size = Vector3(0.46, 0.11, 0.42)
	_add_mesh(_jaw, jaw_box, Vector3(0.0, -0.07, -0.22), _mat_fur_dark)
	# Endoskeleton jaw bars
	for sx in [-0.21, 0.21]:
		var jrod := CylinderMesh.new()
		jrod.top_radius = 0.025
		jrod.bottom_radius = 0.025
		jrod.height = 0.22
		_add_mesh(_jaw, jrod, Vector3(sx, -0.01, -0.08), _mat_endo)

	# Lower row of razor teeth pointing UP
	_add_teeth_row(_jaw, Vector3(0.0, -0.01, -0.30), 11, 0.38, false)


func _add_teeth_row(parent: Node3D, center: Vector3, count: int, arc_width: float, point_down: bool) -> void:
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.002 if not point_down else 0.020
	tooth.bottom_radius = 0.020 if not point_down else 0.002
	tooth.height = 0.085
	for i in range(count):
		var t := (float(i) / float(count - 1)) * 2.0 - 1.0 # -1 .. +1
		var tx := t * (arc_width * 0.5)
		var tz := -cos(t * 1.15) * 0.11 + 0.05
		var pos := center + Vector3(tx, -0.035 if point_down else 0.035, tz)
		_add_mesh(parent, tooth, pos, _mat_tooth)


func _build_leg(hip_x: float, side: String) -> Array[Node3D]:
	var hip := Node3D.new()
	hip.name = "Hip" + side
	hip.position = Vector3(hip_x, -0.02, 0.0)
	_pelvis.add_child(hip)

	# Endoskeleton femur shaft
	var endo_femur := CylinderMesh.new()
	endo_femur.top_radius = 0.045
	endo_femur.bottom_radius = 0.045
	endo_femur.height = 0.46
	_add_mesh(hip, endo_femur, Vector3(0.0, -0.22, 0.0), _mat_endo)

	# Bulky weathered thigh suit
	var thigh := CylinderMesh.new()
	thigh.top_radius = 0.16
	thigh.bottom_radius = 0.14
	thigh.height = 0.34
	_add_mesh(hip, thigh, Vector3(0.0, -0.21, 0.0), _mat_fur)

	# Knee Pivot
	var knee := Node3D.new()
	knee.name = "Knee" + side
	knee.position = Vector3(0.0, -0.45, 0.0)
	hip.add_child(knee)

	var knee_cap := SphereMesh.new()
	knee_cap.radius = 0.075
	knee_cap.height = 0.13
	_add_mesh(knee, knee_cap, Vector3.ZERO, _mat_endo)

	# Endoskeleton shin shaft
	var endo_shin := CylinderMesh.new()
	endo_shin.top_radius = 0.042
	endo_shin.bottom_radius = 0.042
	endo_shin.height = 0.46
	_add_mesh(knee, endo_shin, Vector3(0.0, -0.22, 0.0), _mat_endo)

	# Shin suit casing
	var shin := CylinderMesh.new()
	shin.top_radius = 0.14
	shin.bottom_radius = 0.125
	shin.height = 0.32
	_add_mesh(knee, shin, Vector3(0.0, -0.21, 0.0), _mat_fur)

	# Foot Pivot
	var foot := Node3D.new()
	foot.name = "Foot" + side
	foot.position = Vector3(0.0, -0.46, 0.0)
	knee.add_child(foot)

	var foot_box := BoxMesh.new()
	foot_box.size = Vector3(0.24, 0.12, 0.34)
	_add_mesh(foot, foot_box, Vector3(0.0, -0.02, -0.08), _mat_fur_dark)

	# 3 Toe Claws pointing forward (-Z)
	var claw := CylinderMesh.new()
	claw.top_radius = 0.002
	claw.bottom_radius = 0.022
	claw.height = 0.11
	for tx in [-0.08, 0.0, 0.08]:
		_add_mesh(foot, claw, Vector3(tx, -0.03, -0.28), _mat_tooth, Vector3(-PI * 0.46, 0.0, 0.0))

	return [hip, knee, foot]


func _build_arm(sh_x: float, side_sign: float, side: String) -> Array[Node3D]:
	var shoulder := Node3D.new()
	shoulder.name = "Shoulder" + side
	shoulder.position = Vector3(sh_x, 0.58, 0.0)
	_spine.add_child(shoulder)

	var s_joint := SphereMesh.new()
	s_joint.radius = 0.07
	s_joint.height = 0.13
	_add_mesh(shoulder, s_joint, Vector3.ZERO, _mat_endo)

	# Endoskeleton humerus
	var endo_arm := CylinderMesh.new()
	endo_arm.top_radius = 0.038
	endo_arm.bottom_radius = 0.038
	endo_arm.height = 0.40
	_add_mesh(shoulder, endo_arm, Vector3(side_sign * 0.06, -0.18, 0.0), _mat_endo, Vector3(0.0, 0.0, side_sign * 0.14))

	# Upper arm fur casing
	var upper_arm := CylinderMesh.new()
	upper_arm.top_radius = 0.125
	upper_arm.bottom_radius = 0.105
	upper_arm.height = 0.28
	_add_mesh(shoulder, upper_arm, Vector3(side_sign * 0.06, -0.18, 0.0), _mat_fur, Vector3(0.0, 0.0, side_sign * 0.14))

	# Elbow Pivot
	var elbow := Node3D.new()
	elbow.name = "Elbow" + side
	elbow.position = Vector3(side_sign * 0.10, -0.37, 0.0)
	shoulder.add_child(elbow)

	var e_joint := SphereMesh.new()
	e_joint.radius = 0.06
	e_joint.height = 0.11
	_add_mesh(elbow, e_joint, Vector3.ZERO, _mat_endo)

	# Forearm endoskeleton & suit
	var endo_fore := CylinderMesh.new()
	endo_fore.top_radius = 0.034
	endo_fore.bottom_radius = 0.034
	endo_fore.height = 0.36
	_add_mesh(elbow, endo_fore, Vector3(0.0, -0.16, 0.0), _mat_endo)

	var forearm := CylinderMesh.new()
	forearm.top_radius = 0.105
	forearm.bottom_radius = 0.09
	forearm.height = 0.24
	_add_mesh(elbow, forearm, Vector3(0.0, -0.15, 0.0), _mat_fur)

	# Paw + 4 Razor Claws
	var paw := BoxMesh.new()
	paw.size = Vector3(0.14, 0.12, 0.16)
	_add_mesh(elbow, paw, Vector3(0.0, -0.34, -0.02), _mat_fur_dark)

	var claw := CylinderMesh.new()
	claw.top_radius = 0.002
	claw.bottom_radius = 0.015
	claw.height = 0.13
	for ci in range(4):
		var cx := (float(ci) - 1.5) * 0.036
		_add_mesh(elbow, claw, Vector3(cx, -0.44, -0.05), _mat_tooth, Vector3(PI * 0.88, 0.0, 0.0))

	return [shoulder, elbow]


func set_anim_state(new_state: int) -> void:
	if anim_state == new_state:
		return
	anim_state = new_state
	if new_state == AnimState.JUMPSCARE:
		_jumpscare_time = 0.0
		if _face_light:
			_face_light.light_energy = 5.5
	else:
		if _face_light:
			_face_light.light_energy = 0.0


func trigger_landing() -> void:
	_land_squash = 0.20
	footstep_impact.emit()


func update_animation(delta: float, horiz_speed: float, vertical_vel: float) -> void:
	if not _pelvis:
		return

	_land_squash = lerpf(_land_squash, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	var blend := clampf(delta * 14.0, 0.0, 1.0)

	match anim_state:
		AnimState.IDLE:
			_idle_time += delta
			_pelvis.position.y = lerpf(_pelvis.position.y, 1.02 + sin(_idle_time * 2.2) * 0.02 - _land_squash, blend)
			_spine.rotation = _spine.rotation.lerp(Vector3(-0.06, sin(_idle_time * 0.8) * 0.06, 0.0), blend)
			_head.rotation = _head.rotation.lerp(Vector3(0.06, sin(_idle_time * 1.1) * 0.12, sin(_idle_time * 3.1) * 0.06), blend)
			_jaw.rotation.x = lerpf(_jaw.rotation.x, -0.14 - absf(sin(_idle_time * 1.8)) * 0.16, blend)
			_hip_l.rotation.x = lerpf(_hip_l.rotation.x, 0.0, blend)
			_hip_r.rotation.x = lerpf(_hip_r.rotation.x, 0.0, blend)
			_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.08, blend)
			_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.08, blend)
			_foot_l.rotation.x = lerpf(_foot_l.rotation.x, 0.0, blend)
			_foot_r.rotation.x = lerpf(_foot_r.rotation.x, 0.0, blend)
			_shoulder_l.rotation = _shoulder_l.rotation.lerp(Vector3(0.12, 0.0, -0.12), blend)
			_shoulder_r.rotation = _shoulder_r.rotation.lerp(Vector3(0.12, 0.0, 0.12), blend)
			_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.35, blend)
			_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.35, blend)

		AnimState.RUN:
			var rate := maxf(6.5, horiz_speed * 1.45)
			_run_phase += delta * rate
			var half_idx := int(floor(_run_phase / PI))
			if half_idx != _last_step_half:
				_last_step_half = half_idx
				footstep_impact.emit()

			var s := sin(_run_phase)
			var c := cos(_run_phase)
			_pelvis.position.y = lerpf(_pelvis.position.y, 1.00 + absf(c) * 0.11 - _land_squash, blend)
			_spine.rotation = _spine.rotation.lerp(Vector3(-0.28 + sin(_run_phase * 2.0) * 0.06, -s * 0.18, c * 0.05), blend)
			_head.rotation = _head.rotation.lerp(Vector3(0.24 + sin(_run_phase * 2.0) * 0.05, s * 0.08, sin(_run_phase * 0.5) * 0.09), blend)
			_jaw.rotation.x = lerpf(_jaw.rotation.x, -0.22 - absf(sin(_run_phase * 1.5)) * 0.34, blend)

			var hip_swing := s * 0.78
			_hip_l.rotation.x = lerpf(_hip_l.rotation.x, hip_swing, blend)
			_hip_r.rotation.x = lerpf(_hip_r.rotation.x, -hip_swing, blend)
			_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.16 - maxf(0.0, -sin(_run_phase + 0.55)) * 1.05, blend)
			_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.16 - maxf(0.0, sin(_run_phase + 0.55)) * 1.05, blend)
			_foot_l.rotation.x = lerpf(_foot_l.rotation.x, -s * 0.25, blend)
			_foot_r.rotation.x = lerpf(_foot_r.rotation.x, s * 0.25, blend)

			# Predatory pumping arms with claws forward
			_shoulder_l.rotation = _shoulder_l.rotation.lerp(Vector3(-hip_swing * 0.85 + 0.55, 0.0, -0.14), blend)
			_shoulder_r.rotation = _shoulder_r.rotation.lerp(Vector3(hip_swing * 0.85 + 0.55, 0.0, 0.14), blend)
			_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.72 + c * 0.26, blend)
			_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.72 - c * 0.26, blend)

		AnimState.JUMP:
			var rise_t := clampf((vertical_vel + 4.0) / 10.0, 0.0, 1.0)
			_pelvis.position.y = lerpf(_pelvis.position.y, 1.08, blend)
			_spine.rotation = _spine.rotation.lerp(Vector3(lerpf(-0.18, -0.36, rise_t), 0.0, 0.0), blend)
			_head.rotation = _head.rotation.lerp(Vector3(lerpf(0.14, 0.30, rise_t), 0.0, 0.0), blend)
			_jaw.rotation.x = lerpf(_jaw.rotation.x, -0.62, blend)

			# Staggered mid-air leap pose: front knee tucked high, rear leg trailing, both clawed arms reaching!
			_hip_l.rotation.x = lerpf(_hip_l.rotation.x, lerpf(0.45, 0.92, rise_t), blend)
			_knee_l.rotation.x = lerpf(_knee_l.rotation.x, lerpf(-0.55, -1.25, rise_t), blend)
			_hip_r.rotation.x = lerpf(_hip_r.rotation.x, lerpf(-0.18, -0.48, rise_t), blend)
			_knee_r.rotation.x = lerpf(_knee_r.rotation.x, lerpf(-0.35, -0.65, rise_t), blend)
			_foot_l.rotation.x = lerpf(_foot_l.rotation.x, -0.35, blend)
			_foot_r.rotation.x = lerpf(_foot_r.rotation.x, -0.45, blend)

			_shoulder_l.rotation = _shoulder_l.rotation.lerp(Vector3(lerpf(1.05, 1.48, rise_t), 0.0, -0.25), blend)
			_shoulder_r.rotation = _shoulder_r.rotation.lerp(Vector3(lerpf(1.05, 1.48, rise_t), 0.0, 0.25), blend)
			_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.45, blend)
			_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.45, blend)

		AnimState.BASH:
			_bash_time += delta * 14.0
			var b := sin(_bash_time)
			_pelvis.position.y = lerpf(_pelvis.position.y, 1.00, blend)
			_spine.rotation = _spine.rotation.lerp(Vector3(-0.32 + absf(b) * 0.14, b * 0.12, 0.0), blend)
			_head.rotation = _head.rotation.lerp(Vector3(0.24, 0.0, b * 0.12), blend)
			_jaw.rotation.x = lerpf(_jaw.rotation.x, -0.48, blend)
			_shoulder_l.rotation = _shoulder_l.rotation.lerp(Vector3(1.15 + b * 0.55, 0.0, -0.15), blend)
			_shoulder_r.rotation = _shoulder_r.rotation.lerp(Vector3(1.15 - b * 0.55, 0.0, 0.15), blend)
			_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.65, blend)
			_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.65, blend)

		AnimState.JUMPSCARE:
			_jumpscare_time += delta
			# Authentic FNAF 4 frantic seizure jaw-snap & head shake
			var jw := sin(_jumpscare_time * 38.0)
			_pelvis.position.y = 1.02
			_spine.rotation = Vector3(-0.18 + randf_range(-0.08, 0.08), randf_range(-0.12, 0.12), randf_range(-0.08, 0.08))
			_head.rotation = Vector3(0.14 + randf_range(-0.14, 0.14), randf_range(-0.18, 0.18), randf_range(-0.18, 0.18))
			_jaw.rotation.x = -0.38 - absf(jw) * 0.44
			_shoulder_l.rotation = Vector3(1.45 + randf_range(-0.2, 0.2), 0.0, -0.35)
			_shoulder_r.rotation = Vector3(1.45 + randf_range(-0.2, 0.2), 0.0, 0.35)
			_elbow_l.rotation.x = 0.55
			_elbow_r.rotation.x = 0.55
			if _face_light:
				var strobe := int(float(Time.get_ticks_msec()) / 35.0) % 2 == 0
				_face_light.light_energy = 8.5 if strobe else 2.2
				_face_light.light_color = Color(1.0, 0.35, 0.10) if strobe else Color(0.95, 0.12, 0.08)
