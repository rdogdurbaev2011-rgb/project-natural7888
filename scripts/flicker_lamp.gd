class_name FlickerLamp
extends Node3D

@export var base_energy: float = 4.2
@export var light_color: Color = Color(1.0, 0.82, 0.56)
@export var light_range: float = 16.0
@export var is_outdoor_pole: bool = true
@export var flicker_speed: float = 11.0
@export var seed_offset: float = 0.0

var _light: Light3D
var _bulb_mat: StandardMaterial3D
var _buzz: AudioStreamPlayer3D
var _phase: float = 0.0


func _ready() -> void:
	_phase = seed_offset
	_build_lamp()


func _exit_tree() -> void:
	if _buzz:
		_buzz.stop()


func _build_lamp() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_texture = load("res://assets/textures/tex_metal_rust.png")
	pole_mat.metallic = 0.5
	pole_mat.roughness = 0.7

	_bulb_mat = StandardMaterial3D.new()
	_bulb_mat.albedo_color = light_color
	_bulb_mat.emission_enabled = true
	_bulb_mat.emission = light_color
	_bulb_mat.emission_energy_multiplier = 2.6

	if is_outdoor_pole:
		var pole := MeshInstance3D.new()
		var pmesh := CylinderMesh.new()
		pmesh.top_radius = 0.08
		pmesh.bottom_radius = 0.13
		pmesh.height = 5.4
		pole.mesh = pmesh
		pole.material_override = pole_mat
		pole.position = Vector3(0.0, 2.7, 0.0)
		add_child(pole)

		var arm := MeshInstance3D.new()
		var amesh := BoxMesh.new()
		amesh.size = Vector3(0.12, 0.12, 1.3)
		arm.mesh = amesh
		arm.material_override = pole_mat
		arm.position = Vector3(0.0, 5.32, 0.55)
		add_child(arm)

		var bulb := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.32, 0.12, 0.45)
		bulb.mesh = bmesh
		bulb.material_override = _bulb_mat
		bulb.position = Vector3(0.0, 5.20, 1.05)
		add_child(bulb)

		var spot := SpotLight3D.new()
		spot.position = Vector3(0.0, 5.10, 1.05)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		spot.light_color = light_color
		spot.light_energy = base_energy
		spot.spot_range = light_range
		spot.spot_angle = 58.0
		spot.spot_attenuation = 1.25
		spot.shadow_enabled = false # keep courtyard FPS high alongside player shadow flashlight
		add_child(spot)
		_light = spot

		_buzz = AudioStreamPlayer3D.new()
		_buzz.stream = load("res://assets/audio/sfx_lamp_buzz.wav")
		_buzz.position = Vector3(0.0, 4.5, 0.5)
		_buzz.max_distance = 13.0
		_buzz.unit_size = 2.0
		_buzz.volume_db = -14.0
		_buzz.autoplay = true
		add_child(_buzz)
	else:
		# Indoor ceiling fluorescent fixture
		var housing := MeshInstance3D.new()
		var hmesh := BoxMesh.new()
		hmesh.size = Vector3(1.4, 0.08, 0.24)
		housing.mesh = hmesh
		housing.material_override = pole_mat
		add_child(housing)

		var tube := MeshInstance3D.new()
		var tmesh := BoxMesh.new()
		tmesh.size = Vector3(1.26, 0.06, 0.14)
		tube.mesh = tmesh
		tube.material_override = _bulb_mat
		tube.position = Vector3(0.0, -0.05, 0.0)
		add_child(tube)

		var omni := OmniLight3D.new()
		omni.position = Vector3(0.0, -0.25, 0.0)
		omni.light_color = light_color
		omni.light_energy = base_energy
		omni.omni_range = light_range
		omni.omni_attenuation = 1.5
		omni.shadow_enabled = false
		add_child(omni)
		_light = omni


func _process(delta: float) -> void:
	_phase += delta * flicker_speed
	# Deterministic chaotic electrical flicker
	var w1 := sin(_phase * 1.7 + 0.5)
	var w2 := sin(_phase * 4.3 + 2.1)
	var w3 := sin(_phase * 11.9)
	var combined := w1 * 0.45 + w2 * 0.35 + w3 * 0.20
	var intensity := 1.0
	if combined < -0.45:
		intensity = 0.08
	elif combined < -0.15:
		intensity = 0.42
	else:
		intensity = 0.88 + 0.12 * sin(_phase * 0.6)

	if _light:
		_light.light_energy = base_energy * intensity
	if _bulb_mat:
		_bulb_mat.emission_energy_multiplier = 2.6 * intensity
	if _buzz:
		_buzz.volume_db = -14.0 if intensity > 0.3 else -28.0
