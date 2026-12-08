class_name KeyPickup
extends Area3D

signal collected(key_node: KeyPickup)

@export var room_hint: String = "Класс"

var is_collected: bool = false
var _mesh_pivot: Node3D
var _light: OmniLight3D
var _base_y: float = 0.0


func _ready() -> void:
	collision_layer = 8 # Layer 4 = interactable
	collision_mask = 16 # Layer 5 = player
	monitoring = true
	monitorable = true
	_base_y = position.y

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.05
	col.shape = sphere
	add_child(col)

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.96, 0.78, 0.25)
	gold_mat.metallic = 0.9
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.95, 0.72, 0.18)
	gold_mat.emission_energy_multiplier = 1.8

	# Key bow (ring)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.08
	torus.outer_radius = 0.16
	ring.mesh = torus
	ring.material_override = gold_mat
	ring.position = Vector3(0.0, 0.16, 0.0)
	ring.rotation.x = PI * 0.5
	_mesh_pivot.add_child(ring)

	# Key shaft
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.03
	cyl.height = 0.34
	shaft.mesh = cyl
	shaft.material_override = gold_mat
	shaft.position = Vector3(0.0, -0.05, 0.0)
	_mesh_pivot.add_child(shaft)

	# Key teeth
	var teeth := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.11, 0.08, 0.04)
	teeth.mesh = tbox
	teeth.material_override = gold_mat
	teeth.position = Vector3(0.06, -0.17, 0.0)
	_mesh_pivot.add_child(teeth)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.85, 0.35)
	_light.light_energy = 1.35
	_light.omni_range = 4.2
	_light.omni_attenuation = 1.4
	add_child(_light)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if is_collected:
		return
	var t := Time.get_ticks_msec() * 0.001
	_mesh_pivot.rotate_y(delta * 2.1)
	_mesh_pivot.position.y = sin(t * 2.6) * 0.09
	_light.light_energy = 1.1 + 0.45 * sin(t * 4.5)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		collect()


func get_prompt_text() -> String:
	return "[E] Взять ключ (%s)" % room_hint


func collect() -> void:
	if is_collected:
		return
	is_collected = true
	collected.emit(self)
	queue_free()
