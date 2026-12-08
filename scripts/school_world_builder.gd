class_name SchoolWorldBuilder
extends Node3D

const SchoolDoorScript = preload("res://scripts/door.gd")
const KeyPickupScript = preload("res://scripts/key_pickup.gd")
const ExitGateScript = preload("res://scripts/exit_gate.gd")
const FlickerLampScript = preload("res://scripts/flicker_lamp.gd")

const WALL_THICK := 0.26
const SLAB_THICK := 0.25
const FLOOR_1_Y := 0.25
const FLOOR_2_Y := 4.50
const FLOOR_3_Y := 8.75
const ROOF_Y := 12.75
const STORY_H := 4.25

var nav_region: NavigationRegion3D
var exit_gate: ExitGate
var player_spawn: Vector3 = Vector3(0.0, 0.05, 29.0)
var nextbot_spawn: Vector3 = Vector3(-24.0, 4.55, -22.0)
var key_spawn_candidates: Array[Dictionary] = []
var patrol_waypoints: Array[Vector3] = []

var _nav_source_root: Node3D
var _props_root: Node3D
var _doors_root: Node3D
var _lights_root: Node3D
var _links_root: Node3D

var _mat_asphalt: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_plaster: StandardMaterial3D
var _mat_tile: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D
var _mat_gym_floor: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_rust: StandardMaterial3D
var _mat_fence: StandardMaterial3D
var _mat_chalkboard: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_bus_yellow: StandardMaterial3D
var _mat_mat_blue: StandardMaterial3D
var _mat_tree_dark: StandardMaterial3D


func build_world() -> void:
	_init_materials()
	_create_environment()

	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion"
	add_child(nav_region)

	_nav_source_root = Node3D.new()
	_nav_source_root.name = "NavSource"
	nav_region.add_child(_nav_source_root)

	_props_root = Node3D.new()
	_props_root.name = "Props"
	add_child(_props_root)

	_doors_root = Node3D.new()
	_doors_root.name = "Doors"
	add_child(_doors_root)

	_lights_root = Node3D.new()
	_lights_root.name = "Lights"
	add_child(_lights_root)

	_links_root = Node3D.new()
	_links_root.name = "NavLinks"
	add_child(_links_root)

	_build_courtyard()
	_build_floor_1()
	_build_floor_2()
	_build_floor_3_and_roof()
	_build_stairwells()
	_build_fire_escape()
	_build_interior_props()
	_build_nav_links()
	_setup_key_candidates()
	_bake_navigation()


func _init_materials() -> void:
	_mat_asphalt = _make_tex_mat("res://assets/textures/tex_asphalt.png", Vector3(24, 24, 24), 0.92)
	_mat_brick = _make_tex_mat("res://assets/textures/tex_brick_dark.png", Vector3(0.45, 0.45, 0.45), 0.88, true)
	_mat_plaster = _make_tex_mat("res://assets/textures/tex_plaster_wall.png", Vector3(0.32, 0.24, 0.32), 0.90, true)
	_mat_tile = _make_tex_mat("res://assets/textures/tex_tile_corridor.png", Vector3(0.35, 0.35, 0.35), 0.72, true)
	_mat_gym_floor = _make_tex_mat("res://assets/textures/tex_wood_gym.png", Vector3(0.35, 0.35, 0.35), 0.58, true)
	_mat_wood = _make_tex_mat("res://assets/textures/tex_wood_desk.png", Vector3(1, 1, 1), 0.78)
	_mat_rust = _make_tex_mat("res://assets/textures/tex_metal_rust.png", Vector3(1, 1, 1), 0.65)
	_mat_rust.metallic = 0.52

	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_color = Color(0.20, 0.21, 0.20)
	_mat_ceiling.roughness = 0.95

	_mat_fence = StandardMaterial3D.new()
	_mat_fence.albedo_texture = load("res://assets/textures/tex_fence_alpha.png")
	_mat_fence.uv1_scale = Vector3(2.5, 1.4, 1.0)
	_mat_fence.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat_fence.alpha_scissor_threshold = 0.42
	_mat_fence.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_chalkboard = StandardMaterial3D.new()
	_mat_chalkboard.albedo_texture = load("res://assets/textures/tex_chalkboard.png")
	_mat_chalkboard.roughness = 0.85

	_mat_glass = StandardMaterial3D.new()
	_mat_glass.albedo_color = Color(0.55, 0.72, 0.78, 0.38)
	_mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_glass.roughness = 0.15
	_mat_glass.metallic = 0.2
	_mat_glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_bus_yellow = StandardMaterial3D.new()
	_mat_bus_yellow.albedo_texture = load("res://assets/textures/tex_metal_rust.png")
	_mat_bus_yellow.albedo_color = Color(0.66, 0.50, 0.16)
	_mat_bus_yellow.roughness = 0.78

	_mat_mat_blue = StandardMaterial3D.new()
	_mat_mat_blue.albedo_color = Color(0.14, 0.28, 0.56)
	_mat_mat_blue.roughness = 0.88

	_mat_tree_dark = StandardMaterial3D.new()
	_mat_tree_dark.albedo_color = Color(0.10, 0.08, 0.07)
	_mat_tree_dark.roughness = 0.95


func _make_tex_mat(path: String, uv_scale: Vector3, rough: float, triplanar: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(path)
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.roughness = rough
	return mat


func _create_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psky := ProceduralSkyMaterial.new()
	psky.sky_top_color = Color(0.012, 0.018, 0.042)
	psky.sky_horizon_color = Color(0.038, 0.052, 0.085)
	psky.ground_bottom_color = Color(0.01, 0.012, 0.018)
	psky.ground_horizon_color = Color(0.028, 0.036, 0.056)
	psky.sun_angle_max = 8.0
	sky.sky_material = psky
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.12, 0.15, 0.23)
	env.ambient_light_energy = 0.44

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.055, 0.075, 0.115)
	env.fog_density = 0.024
	env.fog_aerial_perspective = 0.5

	# Volumetric fog gives Source flashlight & streetlamps eerie night beams
	if DisplayServer.get_name() != "headless":
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.020
		env.volumetric_fog_albedo = Color(0.28, 0.35, 0.46)
		env.volumetric_fog_length = 46.0

	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Cold pale moon light
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.58, 0.70, 0.94)
	moon.light_energy = 0.46
	moon.shadow_enabled = true
	moon.shadow_bias = 0.05
	moon.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	add_child(moon)


# ---------- GEOMETRY HELPERS ----------

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, layer: int = 1, in_nav: bool = true, extra_group: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = layer
	body.collision_mask = 0
	if in_nav:
		body.add_to_group("nav_source")
	if not extra_group.is_empty():
		body.add_to_group(extra_group)
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = size
	col.shape = bshape
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = size
	mesh.mesh = bmesh
	mesh.material_override = mat
	body.add_child(mesh)
	return body


func _add_slab(x1: float, x2: float, z1: float, z2: float, top_y: float, thick: float, mat: Material, extra_group: String = "") -> void:
	var cx := (x1 + x2) * 0.5
	var cz := (z1 + z2) * 0.5
	var sx := absf(x2 - x1)
	var sz := absf(z2 - z1)
	_add_box(_nav_source_root, Vector3(cx, top_y - thick * 0.5, cz), Vector3(sx, thick, sz), mat, 1, true, extra_group)


func _add_wall_x(x1: float, x2: float, z_pos: float, y_bot: float, height: float, mat: Material, openings: Array = []) -> void:
	## Wall parallel to X axis at fixed Z. Openings: Array of {x1, x2, y_bot, y_top, type="door"|"window"|"open", double=false, broken=false}
	openings.sort_custom(func(a, b): return a["x1"] < b["x1"])
	var cursor := x1
	for op in openings:
		var ox1: float = maxf(x1, op["x1"])
		var ox2: float = minf(x2, op["x2"])
		if ox1 > cursor + 0.02:
			_add_box(_nav_source_root, Vector3((cursor + ox1) * 0.5, y_bot + height * 0.5, z_pos), Vector3(ox1 - cursor, height, WALL_THICK), mat, 1, true)
		var obot: float = op.get("y_bot", 0.0)
		var otop: float = op.get("y_top", 2.5)
		# Sill below opening
		if obot > 0.02:
			_add_box(_nav_source_root, Vector3((ox1 + ox2) * 0.5, y_bot + obot * 0.5, z_pos), Vector3(ox2 - ox1, obot, WALL_THICK), mat, 1, true)
		# Header above opening
		if height - otop > 0.02:
			_add_box(_nav_source_root, Vector3((ox1 + ox2) * 0.5, y_bot + otop + (height - otop) * 0.5, z_pos), Vector3(ox2 - ox1, height - otop, WALL_THICK), mat, 1, true)

		var otype: String = op.get("type", "open")
		if otype == "door":
			_spawn_door(Vector3((ox1 + ox2) * 0.5, y_bot, z_pos), 0.0, ox2 - ox1, otop - obot, op.get("double", false))
		elif otype == "window":
			_add_window_shards(Vector3((ox1 + ox2) * 0.5, y_bot + obot, z_pos), 0.0, ox2 - ox1, otop - obot, op.get("broken", true))
		cursor = ox2

	if x2 > cursor + 0.02:
		_add_box(_nav_source_root, Vector3((cursor + x2) * 0.5, y_bot + height * 0.5, z_pos), Vector3(x2 - cursor, height, WALL_THICK), mat, 1, true)


func _add_wall_z(z1: float, z2: float, x_pos: float, y_bot: float, height: float, mat: Material, openings: Array = []) -> void:
	## Wall parallel to Z axis at fixed X.
	openings.sort_custom(func(a, b): return a["z1"] < b["z1"])
	var cursor := z1
	for op in openings:
		var oz1: float = maxf(z1, op["z1"])
		var oz2: float = minf(z2, op["z2"])
		if oz1 > cursor + 0.02:
			_add_box(_nav_source_root, Vector3(x_pos, y_bot + height * 0.5, (cursor + oz1) * 0.5), Vector3(WALL_THICK, height, oz1 - cursor), mat, 1, true)
		var obot: float = op.get("y_bot", 0.0)
		var otop: float = op.get("y_top", 2.5)
		if obot > 0.02:
			_add_box(_nav_source_root, Vector3(x_pos, y_bot + obot * 0.5, (oz1 + oz2) * 0.5), Vector3(WALL_THICK, obot, oz2 - oz1), mat, 1, true)
		if height - otop > 0.02:
			_add_box(_nav_source_root, Vector3(x_pos, y_bot + otop + (height - otop) * 0.5, (oz1 + oz2) * 0.5), Vector3(WALL_THICK, height - otop, oz2 - oz1), mat, 1, true)

		var otype: String = op.get("type", "open")
		if otype == "door":
			_spawn_door(Vector3(x_pos, y_bot, (oz1 + oz2) * 0.5), PI * 0.5, oz2 - oz1, otop - obot, op.get("double", false))
		elif otype == "window":
			_add_window_shards(Vector3(x_pos, y_bot + obot, (oz1 + oz2) * 0.5), PI * 0.5, oz2 - oz1, otop - obot, op.get("broken", true))
		cursor = oz2

	if z2 > cursor + 0.02:
		_add_box(_nav_source_root, Vector3(x_pos, y_bot + height * 0.5, (cursor + z2) * 0.5), Vector3(WALL_THICK, height, z2 - cursor), mat, 1, true)


func _spawn_door(pos: Vector3, rot_y: float, width: float, height: float, is_double: bool) -> void:
	var door: SchoolDoor = SchoolDoorScript.new()
	door.position = pos
	door.rotation.y = rot_y
	door.door_width = width - 0.04
	door.door_height = height - 0.03
	door.is_double_leaf = is_double
	door.door_label = "двойную дверь" if is_double else "дверь"
	_doors_root.add_child(door)


func _add_window_shards(sill_center: Vector3, rot_y: float, width: float, height: float, broken: bool) -> void:
	var frame := Node3D.new()
	frame.position = sill_center
	frame.rotation.y = rot_y
	_props_root.add_child(frame)

	# Wooden window sill & top frame
	var sill := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(width + 0.08, 0.07, WALL_THICK + 0.08)
	sill.mesh = smesh
	sill.material_override = _mat_wood
	sill.position = Vector3(0.0, 0.02, 0.0)
	frame.add_child(sill)

	if broken:
		# Jagged leftover glass shards at corners/top only -> free passage in the middle!
		for sx in [-1.0, 1.0]:
			var shard := MeshInstance3D.new()
			var qm := BoxMesh.new()
			qm.size = Vector3(width * 0.22, height * 0.28, 0.02)
			shard.mesh = qm
			shard.material_override = _mat_glass
			shard.position = Vector3(sx * width * 0.37, height * 0.84, 0.0)
			shard.rotation.z = sx * 0.24
			frame.add_child(shard)
	else:
		# Intact dirty glass pane with collision
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, height, 0.06)
		col.shape = box
		col.position = Vector3(0.0, height * 0.5, 0.0)
		body.add_child(col)
		var pane := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(width, height, 0.02)
		pane.mesh = pm
		pane.material_override = _mat_glass
		pane.position = Vector3(0.0, height * 0.5, 0.0)
		body.add_child(pane)
		frame.add_child(body)


func _add_ramp(p_start: Vector3, p_end: Vector3, width: float, mat: Material, add_steps: bool = true) -> void:
	var dir := p_end - p_start
	var length := dir.length()
	var mid := (p_start + p_end) * 0.5
	var horiz := Vector2(dir.x, dir.z)
	var yaw := atan2(horiz.x, horiz.y)
	var pitch := -asin(clampf(dir.y / length, -0.99, 0.99))

	var body := StaticBody3D.new()
	body.position = mid + Vector3(0.0, -0.06, 0.0)
	body.rotation = Vector3(pitch, yaw, 0.0)
	body.collision_layer = 1
	body.add_to_group("nav_source")
	if add_steps:
		body.add_to_group("wood_floor")
	_nav_source_root.add_child(body)

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(width, 0.14, length)
	col.shape = bshape
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(width, 0.12, length)
	mesh.mesh = bmesh
	mesh.material_override = mat
	body.add_child(mesh)

	if add_steps:
		var steps := maxi(4, int(length * 2.2))
		for i in range(steps):
			var t := (float(i) + 0.5) / float(steps)
			var step_pos := p_start.lerp(p_end, t)
			var step_m := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(width - 0.06, 0.12, (length / float(steps)) * 0.92)
			step_m.mesh = sb
			step_m.material_override = _mat_wood
			step_m.position = step_pos + Vector3(0.0, 0.03, 0.0)
			step_m.rotation.y = yaw
			_props_root.add_child(step_m)


func _add_lamp(pos: Vector3, outdoor: bool, color: Color = Color(1.0, 0.80, 0.52), energy: float = 4.2, rng: float = 16.0, rot_y: float = 0.0, seed_off: float = 0.0) -> void:
	var lamp: FlickerLamp = FlickerLampScript.new()
	lamp.position = pos
	lamp.rotation.y = rot_y
	lamp.is_outdoor_pole = outdoor
	lamp.light_color = color
	lamp.base_energy = energy
	lamp.light_range = rng
	lamp.seed_offset = seed_off
	_lights_root.add_child(lamp)


# ---------- COURTYARD ----------

func _build_courtyard() -> void:
	# Asphalt yard spanning X: -48..+48, Z: -42..+44
	_add_slab(-48.0, 48.0, -42.0, 44.0, 0.0, 0.6, _mat_asphalt)

	# Perimeter rusty fence at X = +-45, Z = -39 and +40 (with Exit Gate at X=0, Z=40)
	_build_fence_line(Vector3(-45, 0, 40), Vector3(-2.8, 0, 40), true)
	_build_fence_line(Vector3(2.8, 0, 40), Vector3(45, 0, 40), true)
	_build_fence_line(Vector3(-45, 0, -39), Vector3(45, 0, -39), true)
	_build_fence_line(Vector3(-45, 0, -39), Vector3(-45, 0, 40), false)
	_build_fence_line(Vector3(45, 0, -39), Vector3(45, 0, 40), false)

	# Courtyard Exit Gate at X=0, Z=40
	exit_gate = ExitGateScript.new()
	exit_gate.position = Vector3(0.0, 0.0, 40.0)
	add_child(exit_gate)

	# Entry ramps into school doors
	_add_ramp(Vector3(0.0, 0.0, 1.8), Vector3(0.0, FLOOR_1_Y, 0.0), 3.4, _mat_asphalt, false)
	_add_ramp(Vector3(-33.6, 0.0, -21.0), Vector3(-32.0, FLOOR_1_Y, -21.0), 2.0, _mat_asphalt, false)
	_add_ramp(Vector3(33.6, 0.0, -21.0), Vector3(32.0, FLOOR_1_Y, -21.0), 2.0, _mat_asphalt, false)
	_add_ramp(Vector3(11.0, 0.0, -29.6), Vector3(11.0, FLOOR_1_Y, -28.0), 2.2, _mat_asphalt, false)

	# Parkour crates / step stones under broken front windows for smooth courtyard entry
	_add_box(_props_root, Vector3(-20.0, 0.34, 0.95), Vector3(1.4, 0.68, 1.1), _mat_wood, 2, false)
	_add_box(_props_root, Vector3(11.0, 0.34, 0.95), Vector3(1.4, 0.68, 1.1), _mat_wood, 2, false)
	_add_box(_props_root, Vector3(21.0, 0.34, 0.95), Vector3(1.4, 0.68, 1.1), _mat_wood, 2, false)

	# Abandoned rusty school bus parked on the left side of the yard
	_build_school_bus(Vector3(-17.0, 0.0, 19.0), deg_to_rad(18.0))

	# Outdoor basketball hoop & benches on right side of yard
	_build_outdoor_hoop(Vector3(18.0, 0.0, 16.0))
	for bz in [12.0, 22.0, 31.0]:
		_add_box(_props_root, Vector3(8.5, 0.25, bz), Vector3(2.4, 0.5, 0.6), _mat_wood, 2, true)
		_add_box(_props_root, Vector3(-8.5, 0.25, bz), Vector3(2.4, 0.5, 0.6), _mat_wood, 2, true)

	# Dumpsters near West side for parkour
	_add_box(_props_root, Vector3(-35.5, 0.62, -6.0), Vector3(2.2, 1.24, 3.2), _mat_rust, 2, true)
	_add_box(_props_root, Vector3(-37.2, 0.38, -3.8), Vector3(1.2, 0.76, 1.2), _mat_wood, 2, false)

	# Dead creepy trees around perimeter
	var tree_spots := [
		Vector3(-34, 0, 26), Vector3(-28, 0, 10), Vector3(-37, 0, 35),
		Vector3(31, 0, 26), Vector3(36, 0, 9), Vector3(28, 0, 35),
		Vector3(-39, 0, -32), Vector3(39, 0, -33)
	]
	for i in range(tree_spots.size()):
		_build_dead_tree(tree_spots[i], float(i) * 1.1)

	# Flickering streetlamps across courtyard
	_add_lamp(Vector3(-7.5, 0.0, 29.0), true, Color(1.0, 0.76, 0.44), 5.0, 18.0, deg_to_rad(110.0), 0.3)
	_add_lamp(Vector3(7.5, 0.0, 19.0), true, Color(1.0, 0.78, 0.48), 4.6, 17.5, deg_to_rad(-110.0), 1.9)
	_add_lamp(Vector3(-12.0, 0.0, 6.5), true, Color(0.95, 0.80, 0.58), 4.4, 16.5, deg_to_rad(155.0), 3.1)
	_add_lamp(Vector3(12.0, 0.0, 6.5), true, Color(1.0, 0.72, 0.42), 4.2, 16.5, deg_to_rad(-155.0), 4.7)
	_add_lamp(Vector3(-36.5, 0.0, -14.0), true, Color(0.85, 0.88, 1.0), 3.6, 15.0, deg_to_rad(90.0), 2.4)
	_add_lamp(Vector3(36.5, 0.0, -14.0), true, Color(0.85, 0.88, 1.0), 3.6, 15.0, deg_to_rad(-90.0), 5.6)

	# Dim porch light above school main entrance
	_add_lamp(Vector3(0.0, 3.85, 0.65), false, Color(1.0, 0.68, 0.40), 3.5, 11.0, 0.0, 6.1)


func _build_fence_line(a: Vector3, b: Vector3, along_x: bool) -> void:
	var length := a.distance_to(b)
	var mid := (a + b) * 0.5
	var size := Vector3(length, 3.1, 0.12) if along_x else Vector3(0.12, 3.1, length)
	_add_box(_nav_source_root, mid + Vector3(0.0, 1.55, 0.0), size, _mat_fence, 1, false)
	# Posts every ~5m
	var steps := maxi(2, int(length / 5.0))
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		_add_box(_props_root, p + Vector3(0.0, 1.65, 0.0), Vector3(0.24, 3.3, 0.24), _mat_rust, 1, false)


func _build_school_bus(pos: Vector3, rot_y: float) -> void:
	var bus := Node3D.new()
	bus.position = pos
	bus.rotation.y = rot_y
	_props_root.add_child(bus)
	_add_box(bus, Vector3(0.0, 1.35, 0.0), Vector3(2.6, 2.2, 8.2), _mat_bus_yellow, 2, true)
	_add_box(bus, Vector3(0.0, 0.85, 4.7), Vector3(2.4, 1.3, 1.4), _mat_bus_yellow, 2, true)
	# Wheels
	for wx in [-1.25, 1.25]:
		for wz in [-2.6, 2.6]:
			_add_box(bus, Vector3(wx, 0.42, wz), Vector3(0.35, 0.84, 0.84), _mat_tree_dark, 2, false)


func _build_outdoor_hoop(pos: Vector3) -> void:
	_add_box(_props_root, pos + Vector3(0.0, 1.8, 0.0), Vector3(0.22, 3.6, 0.22), _mat_rust, 2, true)
	_add_box(_props_root, pos + Vector3(0.0, 3.35, 0.45), Vector3(1.6, 1.0, 0.08), _mat_wood, 2, false)


func _build_dead_tree(pos: Vector3, rot_y: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.rotation.y = rot_y
	_props_root.add_child(tree)
	_add_box(tree, Vector3(0.0, 2.4, 0.0), Vector3(0.45, 4.8, 0.45), _mat_tree_dark, 2, true)
	var b1 := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 2.8, 0.2)
	b1.mesh = bm
	b1.material_override = _mat_tree_dark
	b1.position = Vector3(0.6, 4.6, 0.2)
	b1.rotation = Vector3(0.2, 0.0, -0.75)
	tree.add_child(b1)
	var b2 := MeshInstance3D.new()
	b2.mesh = bm
	b2.material_override = _mat_tree_dark
	b2.position = Vector3(-0.7, 4.2, -0.3)
	b2.rotation = Vector3(-0.25, 0.0, 0.72)
	tree.add_child(b2)


# ---------- FLOOR 1 (Y = 0.25 .. 4.50) ----------

func _build_floor_1() -> void:
	# Floor 1 main slabs (Gym has wood floor)
	_add_slab(-32.0, -2.0, -28.0, 0.0, FLOOR_1_Y, SLAB_THICK, _mat_tile)
	_add_slab(-2.0, 24.0, -14.0, 0.0, FLOOR_1_Y, SLAB_THICK, _mat_tile)
	_add_slab(-2.0, 24.0, -28.0, -14.0, FLOOR_1_Y, SLAB_THICK, _mat_gym_floor, "wood_floor")
	_add_slab(24.0, 32.0, -28.0, 0.0, FLOOR_1_Y, SLAB_THICK, _mat_tile)

	# Front exterior facade Z = 0
	_add_wall_x(-32.0, 32.0, 0.0, FLOOR_1_Y, STORY_H, _mat_brick, [
		{"x1": -21.0, "x2": -19.0, "y_bot": 0.65, "y_top": 2.35, "type": "window", "broken": true},
		{"x1": -11.0, "x2": -9.2, "y_bot": 0.95, "y_top": 2.55, "type": "window", "broken": false},
		{"x1": -1.3, "x2": 1.3, "y_bot": 0.0, "y_top": 2.75, "type": "door", "double": true},
		{"x1": 10.0, "x2": 12.0, "y_bot": 0.65, "y_top": 2.35, "type": "window", "broken": true},
		{"x1": 20.0, "x2": 22.0, "y_bot": 0.65, "y_top": 2.35, "type": "window", "broken": true},
	])

	# Corridor south wall Z = -10
	_add_wall_x(-32.0, 32.0, -10.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"x1": -31.7, "x2": -26.3, "y_bot": 0.0, "y_top": 3.2, "type": "open"}, # West stairs open arch
		{"x1": -22.6, "x2": -21.2, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": -10.7, "x2": -9.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": -1.8, "x2": 1.8, "y_bot": 0.0, "y_top": 3.1, "type": "open"},   # Lobby arch
		{"x1": 9.3, "x2": 10.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 21.3, "x2": 22.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 26.3, "x2": 31.7, "y_bot": 0.0, "y_top": 3.2, "type": "open"},  # East stairs open arch
	])

	# Front classroom dividers (Z = -10 .. 0)
	_add_wall_z(-10.0, 0.0, -26.0, FLOOR_1_Y, STORY_H, _mat_plaster) # West stairwell wall
	_add_wall_z(-10.0, 0.0, -14.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-10.0, 0.0, -6.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-10.0, 0.0, 6.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-10.0, 0.0, 16.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-10.0, 0.0, 26.0, FLOOR_1_Y, STORY_H, _mat_plaster) # East stairwell wall

	# Corridor north wall Z = -14
	_add_wall_x(-32.0, 32.0, -14.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"x1": -27.2, "x2": -25.4, "y_bot": 0.0, "y_top": 2.6, "type": "door"}, # Cafeteria west
		{"x1": -17.0, "x2": -15.4, "y_bot": 0.0, "y_top": 2.6, "type": "door"}, # Cafeteria east
		{"x1": -7.8, "x2": -6.4, "y_bot": 0.0, "y_top": 2.5, "type": "door"},   # Locker room
		{"x1": 3.0, "x2": 5.4, "y_bot": 0.0, "y_top": 2.7, "type": "door", "double": true}, # Gym west
		{"x1": 17.0, "x2": 19.4, "y_bot": 0.0, "y_top": 2.7, "type": "door", "double": true}, # Gym east
		{"x1": 27.3, "x2": 28.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},   # Utility
	])

	# Back wing partitions (Z = -28 .. -14)
	_add_wall_z(-28.0, -14.0, -12.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -21.8, "z2": -20.2, "y_bot": 0.0, "y_top": 2.5, "type": "door"}, # Cafeteria <-> Locker
	])
	_add_wall_z(-28.0, -14.0, -2.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -22.2, "z2": -19.8, "y_bot": 0.0, "y_top": 2.65, "type": "door", "double": true}, # Locker <-> Gym
	])
	_add_wall_z(-28.0, -14.0, 24.0, FLOOR_1_Y, STORY_H, _mat_plaster, [
		{"z1": -21.8, "z2": -20.2, "y_bot": 0.0, "y_top": 2.5, "type": "door"}, # Gym <-> Utility
	])

	# Exterior West/East/Back walls Floor 1
	_add_wall_z(-28.0, 0.0, -32.0, FLOOR_1_Y, STORY_H, _mat_brick, [
		{"z1": -21.8, "z2": -20.2, "y_bot": 0.0, "y_top": 2.6, "type": "door"}, # Cafeteria exterior
	])
	_add_wall_z(-28.0, 0.0, 32.0, FLOOR_1_Y, STORY_H, _mat_brick, [
		{"z1": -21.8, "z2": -20.2, "y_bot": 0.0, "y_top": 2.6, "type": "door"}, # Utility exterior
	])
	_add_wall_x(-32.0, 32.0, -28.0, FLOOR_1_Y, STORY_H, _mat_brick, [
		{"x1": -26.0, "x2": -23.6, "y_bot": 1.0, "y_top": 2.6, "type": "window", "broken": false},
		{"x1": 9.8, "x2": 12.2, "y_bot": 0.0, "y_top": 2.65, "type": "door", "double": true}, # Gym rear exit
	])

	# Interior flickering lights Floor 1
	_add_lamp(Vector3(-22.0, FLOOR_1_Y + 4.05, -12.0), false, Color(0.75, 0.88, 0.92), 2.5, 13.0, 0.0, 0.8)
	_add_lamp(Vector3(0.0, FLOOR_1_Y + 4.05, -12.0), false, Color(0.78, 0.88, 0.90), 2.8, 14.0, 0.0, 2.2)
	_add_lamp(Vector3(22.0, FLOOR_1_Y + 4.05, -12.0), false, Color(0.75, 0.88, 0.92), 2.5, 13.0, 0.0, 4.1)
	_add_lamp(Vector3(-22.0, FLOOR_1_Y + 4.05, -21.0), false, Color(0.85, 0.82, 0.72), 2.4, 14.0, 0.0, 1.4)
	# Double-height gym lights mounted high at Y = 8.4
	_add_lamp(Vector3(5.0, FLOOR_2_Y + 4.0, -22.0), false, Color(0.82, 0.90, 1.0), 4.2, 22.0, 0.0, 3.6)
	_add_lamp(Vector3(17.0, FLOOR_2_Y + 4.0, -22.0), false, Color(0.82, 0.90, 1.0), 4.2, 22.0, 0.0, 5.1)


# ---------- FLOOR 2 (Y = 4.50 .. 8.75) ----------

func _build_floor_2() -> void:
	# Slabs (leaving open stairwell shafts X=-32..-26 Z=-9.5..0 and X=+26..+32 Z=-9.5..0, and Gym airspace Z=-28..-17)
	_add_slab(-26.0, 26.0, -14.0, 0.0, FLOOR_2_Y, SLAB_THICK, _mat_tile)
	_add_slab(-32.0, -26.0, -14.0, -8.8, FLOOR_2_Y, SLAB_THICK, _mat_tile) # West stair landing
	_add_slab(26.0, 32.0, -14.0, -8.8, FLOOR_2_Y, SLAB_THICK, _mat_tile)   # East stair landing
	_add_slab(-32.0, -2.0, -28.0, -14.0, FLOOR_2_Y, SLAB_THICK, _mat_tile)  # Library & Upper Locker
	_add_slab(-2.0, 24.0, -17.0, -14.0, FLOOR_2_Y, SLAB_THICK, _mat_tile)   # Gym Overlook Catwalk!
	_add_slab(24.0, 32.0, -28.0, -14.0, FLOOR_2_Y, SLAB_THICK, _mat_tile)   # East Upper Utility

	# Gym Balcony Railing at Z = -17 with jump-gap X = +8..+12
	_add_box(_nav_source_root, Vector3(3.0, FLOOR_2_Y + 0.52, -16.9), Vector3(10.0, 1.04, 0.16), _mat_rust, 1, true)
	_add_box(_nav_source_root, Vector3(18.0, FLOOR_2_Y + 0.52, -16.9), Vector3(12.0, 1.04, 0.16), _mat_rust, 1, true)

	# Front facade Floor 2
	_add_wall_x(-32.0, 32.0, 0.0, FLOOR_2_Y, STORY_H, _mat_brick, [
		{"x1": -21.0, "x2": -19.0, "y_bot": 0.95, "y_top": 2.6, "type": "window", "broken": true},
		{"x1": -10.5, "x2": -8.5, "y_bot": 0.95, "y_top": 2.6, "type": "window", "broken": false},
		{"x1": -1.2, "x2": 1.2, "y_bot": 0.95, "y_top": 2.6, "type": "window", "broken": true},
		{"x1": 10.0, "x2": 12.0, "y_bot": 0.95, "y_top": 2.6, "type": "window", "broken": false},
		{"x1": 20.0, "x2": 22.0, "y_bot": 0.95, "y_top": 2.6, "type": "window", "broken": true},
	])

	# Corridor south wall Z = -10
	_add_wall_x(-32.0, 32.0, -10.0, FLOOR_2_Y, STORY_H, _mat_plaster, [
		{"x1": -31.7, "x2": -26.3, "y_bot": 0.0, "y_top": 3.2, "type": "open"},
		{"x1": -21.7, "x2": -20.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": -9.7, "x2": -8.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 0.3, "x2": 1.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 10.3, "x2": 11.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 20.3, "x2": 21.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 26.3, "x2": 31.7, "y_bot": 0.0, "y_top": 3.2, "type": "open"},
	])

	# Classroom dividers Floor 2 (with connecting doors all the way across!)
	_add_wall_z(-10.0, 0.0, -26.0, FLOOR_2_Y, STORY_H, _mat_plaster)
	for dx in [-14.0, -4.0, 6.0, 16.0]:
		_add_wall_z(-10.0, 0.0, dx, FLOOR_2_Y, STORY_H, _mat_plaster, [
			{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		])
	_add_wall_z(-10.0, 0.0, 26.0, FLOOR_2_Y, STORY_H, _mat_plaster)

	# Corridor north wall Z = -14
	_add_wall_x(-32.0, 32.0, -14.0, FLOOR_2_Y, STORY_H, _mat_plaster, [
		{"x1": -27.2, "x2": -25.6, "y_bot": 0.0, "y_top": 2.5, "type": "door"}, # Library W
		{"x1": -17.0, "x2": -15.4, "y_bot": 0.0, "y_top": 2.5, "type": "door"}, # Library E
		{"x1": -7.8, "x2": -6.4, "y_bot": 0.0, "y_top": 2.5, "type": "door"},   # Upper Locker
		{"x1": 9.3, "x2": 11.3, "y_bot": 0.0, "y_top": 2.6, "type": "door", "double": true}, # Gym balcony
		{"x1": 27.3, "x2": 28.7, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])

	# Back partitions Floor 2
	_add_wall_z(-28.0, -14.0, -12.0, FLOOR_2_Y, STORY_H, _mat_plaster, [
		{"z1": -21.8, "z2": -20.2, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-17.0, -14.0, -2.0, FLOOR_2_Y, STORY_H, _mat_plaster, [
		{"z1": -16.4, "z2": -14.8, "y_bot": 0.0, "y_top": 2.7, "type": "open"},
	])
	_add_wall_z(-17.0, -14.0, 24.0, FLOOR_2_Y, STORY_H, _mat_plaster, [
		{"z1": -16.4, "z2": -14.8, "y_bot": 0.0, "y_top": 2.7, "type": "open"},
	])
	# Gym upper back wall & side walls continuing from Floor 1 up to 8.75
	_add_wall_z(-28.0, -17.0, -2.0, FLOOR_2_Y, STORY_H, _mat_plaster)
	_add_wall_z(-28.0, -17.0, 24.0, FLOOR_2_Y, STORY_H, _mat_plaster)

	# Exterior West/East/Back walls Floor 2
	_add_wall_z(-28.0, 0.0, -32.0, FLOOR_2_Y, STORY_H, _mat_brick, [
		{"z1": -25.8, "z2": -24.2, "y_bot": 0.0, "y_top": 2.5, "type": "door"}, # Library <-> Fire Escape!
	])
	_add_wall_z(-28.0, 0.0, 32.0, FLOOR_2_Y, STORY_H, _mat_brick)
	_add_wall_x(-32.0, 32.0, -28.0, FLOOR_2_Y, STORY_H, _mat_brick, [
		{"x1": -25.0, "x2": -22.5, "y_bot": 1.0, "y_top": 2.8, "type": "window", "broken": true},
		{"x1": 4.0, "x2": 8.0, "y_bot": 1.4, "y_top": 3.2, "type": "window", "broken": false},
		{"x1": 14.0, "x2": 18.0, "y_bot": 1.4, "y_top": 3.2, "type": "window", "broken": false},
	])

	_add_lamp(Vector3(-18.0, FLOOR_2_Y + 4.05, -12.0), false, Color(0.76, 0.86, 0.94), 2.3, 13.0, 0.0, 1.1)
	_add_lamp(Vector3(14.0, FLOOR_2_Y + 4.05, -12.0), false, Color(0.76, 0.86, 0.94), 2.3, 13.0, 0.0, 3.8)
	_add_lamp(Vector3(-22.0, FLOOR_2_Y + 4.05, -21.0), false, Color(0.90, 0.78, 0.65), 2.2, 13.0, 0.0, 5.4)


# ---------- FLOOR 3 & ACCESSIBLE ROOF TERRACE (Y = 8.75 .. 12.75) ----------

func _build_floor_3_and_roof() -> void:
	# Floor 3 main front wing slab (leaving stairwell shafts open)
	_add_slab(-26.0, 26.0, -14.0, 0.0, FLOOR_3_Y, SLAB_THICK, _mat_tile)
	_add_slab(-32.0, -26.0, -14.0, -8.8, FLOOR_3_Y, SLAB_THICK, _mat_tile)
	_add_slab(26.0, 32.0, -14.0, -8.8, FLOOR_3_Y, SLAB_THICK, _mat_tile)
	# Roof over back wing (walkable Roof Terrace on West half + roof over Gym/East)
	_add_slab(-32.0, 32.0, -28.0, -14.0, FLOOR_3_Y, 0.30, _mat_asphalt)

	# Roof terrace perimeter parapet walls (1.05m high, open at fire-escape entry X=-32, Z=-17.2..-14.8)
	_add_wall_z(-28.0, -14.0, -32.0, FLOOR_3_Y, 1.05, _mat_brick, [
		{"z1": -17.2, "z2": -14.8, "y_bot": 0.0, "y_top": 1.05, "type": "open"},
	])
	_add_wall_x(-32.0, 32.0, -28.0, FLOOR_3_Y, 1.05, _mat_brick)
	_add_wall_z(-28.0, -14.0, 32.0, FLOOR_3_Y, 1.05, _mat_brick)

	# Front facade Floor 3
	_add_wall_x(-32.0, 32.0, 0.0, FLOOR_3_Y, 4.0, _mat_brick, [
		{"x1": -18.0, "x2": -16.0, "y_bot": 1.0, "y_top": 2.6, "type": "window", "broken": true},
		{"x1": -1.5, "x2": 1.5, "y_bot": 1.0, "y_top": 2.6, "type": "window", "broken": false},
		{"x1": 16.0, "x2": 18.0, "y_bot": 1.0, "y_top": 2.6, "type": "window", "broken": true},
	])
	_add_wall_z(-14.0, 0.0, -32.0, FLOOR_3_Y, 4.0, _mat_brick)
	_add_wall_z(-14.0, 0.0, 32.0, FLOOR_3_Y, 4.0, _mat_brick)

	# Corridor south wall Z = -10
	_add_wall_x(-32.0, 32.0, -10.0, FLOOR_3_Y, 4.0, _mat_plaster, [
		{"x1": -31.7, "x2": -26.3, "y_bot": 0.0, "y_top": 3.2, "type": "open"},
		{"x1": -19.0, "x2": -17.4, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": -1.0, "x2": 0.6, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 17.4, "x2": 19.0, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 26.3, "x2": 31.7, "y_bot": 0.0, "y_top": 3.2, "type": "open"},
	])
	_add_wall_z(-10.0, 0.0, -26.0, FLOOR_3_Y, 4.0, _mat_plaster)
	_add_wall_z(-10.0, 0.0, -10.0, FLOOR_3_Y, 4.0, _mat_plaster, [
		{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-10.0, 0.0, 8.0, FLOOR_3_Y, 4.0, _mat_plaster, [
		{"z1": -5.7, "z2": -4.3, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
	])
	_add_wall_z(-10.0, 0.0, 26.0, FLOOR_3_Y, 4.0, _mat_plaster)

	# Corridor north wall Z = -14 with Roof Terrace access door at X = -20
	_add_wall_x(-32.0, 32.0, -14.0, FLOOR_3_Y, 4.0, _mat_brick, [
		{"x1": -21.0, "x2": -19.2, "y_bot": 0.0, "y_top": 2.5, "type": "door"},
		{"x1": 4.0, "x2": 6.5, "y_bot": 1.1, "y_top": 2.6, "type": "window", "broken": false},
	])

	# Top roof over Floor 3 front wing
	_add_slab(-32.5, 32.5, -14.3, 0.3, ROOF_Y, 0.35, _mat_asphalt)

	# Rooftop HVAC / vents for cover & atmosphere
	_add_box(_props_root, Vector3(-14.0, FLOOR_3_Y + 0.65, -21.0), Vector3(2.4, 1.3, 2.0), _mat_rust, 2, true)
	_add_box(_props_root, Vector3(6.0, FLOOR_3_Y + 0.65, -22.0), Vector3(3.0, 1.3, 2.4), _mat_rust, 2, true)

	_add_lamp(Vector3(-8.0, FLOOR_3_Y + 3.8, -12.0), false, Color(0.85, 0.72, 0.68), 2.1, 13.0, 0.0, 2.5)
	_add_lamp(Vector3(12.0, FLOOR_3_Y + 3.8, -12.0), false, Color(0.85, 0.72, 0.68), 2.1, 13.0, 0.0, 4.9)


# ---------- STAIRWELLS & FIRE ESCAPE ----------

func _build_stairwells() -> void:
	# West Stairwell X=-32..-26, Z=-10..0
	_build_stair_stack(-30.4, -27.6, FLOOR_1_Y, FLOOR_2_Y)
	_build_stair_stack(-30.4, -27.6, FLOOR_2_Y, FLOOR_3_Y)
	# East Stairwell X=+26..+32, Z=-10..0
	_build_stair_stack(27.6, 30.4, FLOOR_1_Y, FLOOR_2_Y)
	_build_stair_stack(27.6, 30.4, FLOOR_2_Y, FLOOR_3_Y)


func _build_stair_stack(x_low: float, x_high: float, y_from: float, y_to: float) -> void:
	var y_mid := (y_from + y_to) * 0.5
	# Lower flight Z=-8.8 -> -2.0 (leaving 1.2m clear landing at Z=-10..-8.8)
	_add_ramp(Vector3(x_low, y_from, -8.8), Vector3(x_low, y_mid, -2.0), 2.55, _mat_tile, true)
	# Mid landing Z=-2.0 .. -0.15 spanning both halves
	_add_slab(minf(x_low, x_high) - 1.35, maxf(x_low, x_high) + 1.35, -2.0, -0.15, y_mid, 0.22, _mat_tile)
	# Upper flight Z=-2.0 -> -8.8
	_add_ramp(Vector3(x_high, y_mid, -2.0), Vector3(x_high, y_to, -8.8), 2.55, _mat_tile, true)
	# Center guardrail divider
	var x_center := (x_low + x_high) * 0.5
	_add_box(_props_root, Vector3(x_center, y_mid + 0.55, -5.4), Vector3(0.12, 1.0, 6.4), _mat_rust, 1, false)


func _build_fire_escape() -> void:
	# Exterior fire escape outside West wall (X = -35.2 .. -32.0, Z = -27 .. -14.8)
	# Top landing at Roof Terrace (Y = FLOOR_3_Y, Z = -17.2 .. -14.8)
	_add_slab(-35.2, -32.0, -17.2, -14.8, FLOOR_3_Y, 0.16, _mat_rust)
	# Upper flight down from Z=-17.2 (Y=8.75) to Z=-24.4 (Y=4.50)
	_add_ramp(Vector3(-33.6, FLOOR_3_Y, -17.2), Vector3(-33.6, FLOOR_2_Y, -24.4), 2.4, _mat_rust, true)
	# Mid landing at Floor 2 Library door (Y=4.50, Z=-26.6 .. -24.2)
	_add_slab(-35.2, -32.0, -26.6, -24.2, FLOOR_2_Y, 0.16, _mat_rust)
	# Lower flight down from Z=-24.2 (Y=4.50, shifted slightly West X=-35.8? No, shift X=-35.8 or run parallel? Actually run X=-35.8 so zero head conflict, or below!)
	# Running outer flight at X=-36.0 from Z=-24.2 (Y=4.50) -> Z=-16.5 (Y=0.0) gives open sky & 4.25m clearance!
	_add_slab(-37.2, -35.2, -26.6, -24.2, FLOOR_2_Y, 0.16, _mat_rust)
	_add_ramp(Vector3(-36.2, FLOOR_2_Y, -24.2), Vector3(-36.2, 0.0, -16.5), 2.0, _mat_rust, true)
	# Steel support legs
	for lz in [-26.2, -15.2]:
		_add_box(_props_root, Vector3(-35.0, FLOOR_3_Y * 0.5, lz), Vector3(0.18, FLOOR_3_Y, 0.18), _mat_rust, 2, false)


# ---------- INTERIOR PROPS (DESKS, CAFETERIA, LOCKERS, GYM, LIBRARY) ----------

func _build_interior_props() -> void:
	# Classrooms Floor 1 (101, 102, 103, 104)
	_populate_classroom(Vector3(-20.0, FLOOR_1_Y, -5.0), true)
	_populate_classroom(Vector3(-10.0, FLOOR_1_Y, -5.0), false)
	_populate_classroom(Vector3(11.0, FLOOR_1_Y, -5.0), true)
	_populate_classroom(Vector3(21.0, FLOOR_1_Y, -5.0), false)

	# Classrooms Floor 2 (201, 202, Lounge, 203, 204)
	_populate_classroom(Vector3(-20.0, FLOOR_2_Y, -5.0), false)
	_populate_classroom(Vector3(-9.0, FLOOR_2_Y, -5.0), true)
	_populate_classroom(Vector3(1.0, FLOOR_2_Y, -5.0), false)
	_populate_classroom(Vector3(11.0, FLOOR_2_Y, -5.0), true)
	_populate_classroom(Vector3(21.0, FLOOR_2_Y, -5.0), false)

	# Classrooms Floor 3
	_populate_classroom(Vector3(-18.0, FLOOR_3_Y, -5.0), true)
	_populate_classroom(Vector3(-1.0, FLOOR_3_Y, -5.0), false)
	_populate_classroom(Vector3(17.0, FLOOR_3_Y, -5.0), true)

	# Cafeteria (X=-32..-12, Z=-28..-14)
	_add_box(_props_root, Vector3(-22.0, FLOOR_1_Y + 0.52, -25.8), Vector3(14.0, 1.04, 1.1), _mat_rust, 2, true) # Serving counter
	for cx in [-27.0, -21.0, -15.5]:
		for cz in [-17.5, -21.5]:
			var tilt := 0.0 if (int(absf(cx + cz)) % 2 == 0) else 0.72
			_add_table(Vector3(cx, FLOOR_1_Y, cz), tilt)

	# Locker Room (X=-12..-2, Z=-28..-14)
	for lx in [-9.5, -5.0]:
		_add_box(_props_root, Vector3(lx, FLOOR_1_Y + 1.05, -21.0), Vector3(0.65, 2.1, 6.2), _mat_rust, 2, true)
	_add_box(_props_root, Vector3(-7.2, FLOOR_1_Y + 0.25, -21.0), Vector3(0.55, 0.5, 4.4), _mat_wood, 2, true)

	# Gymnasium (X=-2..+24, Z=-28..-14)
	# Basketball hoops at X=-1.4 and X=+23.4
	for hx in [-1.3, 23.3]:
		var s := 1.0 if hx < 10.0 else -1.0
		_add_box(_props_root, Vector3(hx, FLOOR_1_Y + 3.2, -21.0), Vector3(0.12, 1.2, 1.8), _mat_wood, 2, false)
		_add_box(_props_root, Vector3(hx + s * 0.45, FLOOR_1_Y + 2.85, -21.0), Vector3(0.55, 0.06, 0.55), _mat_rust, 2, false)
	# Bleachers along Z = -26.8
	_add_box(_props_root, Vector3(16.0, FLOOR_1_Y + 0.35, -27.2), Vector3(9.5, 0.70, 1.3), _mat_wood, 2, true)
	_add_box(_props_root, Vector3(16.0, FLOOR_1_Y + 0.75, -27.55), Vector3(9.5, 0.70, 0.7), _mat_wood, 2, true)
	# Blue crash mats under 2nd-floor Gym Balcony drop (X=+8..+12, Z=-17.5)
	_add_box(_props_root, Vector3(10.0, FLOOR_1_Y + 0.16, -17.6), Vector3(4.2, 0.32, 2.6), _mat_mat_blue, 2, true)

	# Library Floor 2 (X=-32..-12, Z=-28..-14) -> bookshelf maze aisles
	for bx in [-28.5, -24.5, -20.5, -16.5]:
		_add_box(_props_root, Vector3(bx, FLOOR_2_Y + 1.15, -20.5), Vector3(0.65, 2.3, 5.8), _mat_wood, 2, true)

	# Corridor lockers along Floor 1 & 2 corridors
	for lx in [-24.0, -15.0, 5.0, 15.0]:
		_add_box(_props_root, Vector3(lx, FLOOR_1_Y + 1.0, -10.35), Vector3(2.8, 2.0, 0.48), _mat_rust, 2, true)
		_add_box(_props_root, Vector3(lx, FLOOR_2_Y + 1.0, -10.35), Vector3(2.8, 2.0, 0.48), _mat_rust, 2, true)


func _populate_classroom(center: Vector3, flip_variant: bool) -> void:
	# Chalkboard on East/West wall
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.4, 1.4, 0.08)
	board.mesh = bm
	board.material_override = _mat_chalkboard
	board.position = center + Vector3(0.0, 1.85, 4.82)
	_props_root.add_child(board)

	# Teacher desk
	_add_box(_props_root, center + Vector3(0.0, 0.40, 3.2), Vector3(1.8, 0.80, 0.85), _mat_wood, 2, true)

	# 4 student desks, 2 overturned!
	var offsets: Array[Vector3] = [Vector3(-2.1, 0, 0.8), Vector3(2.1, 0, 0.8), Vector3(-2.1, 0, -1.8), Vector3(2.1, 0, -1.8)]
	for i in range(offsets.size()):
		var overturned := (i == 1) or (flip_variant and i == 2) or (not flip_variant and i == 3)
		var dpos: Vector3 = center + offsets[i]
		if overturned:
			# Tipped desk creating parkour/cover obstacle
			var desk := _add_box(_props_root, dpos + Vector3(0.0, 0.45, 0.0), Vector3(1.25, 0.90, 0.72), _mat_wood, 2, true)
			desk.rotation = Vector3(0.35, 0.42 if i % 2 == 0 else -0.5, 1.32)
		else:
			_add_box(_props_root, dpos + Vector3(0.0, 0.38, 0.0), Vector3(1.25, 0.76, 0.65), _mat_wood, 2, true)


func _add_table(pos: Vector3, tilt_z: float) -> void:
	var table := _add_box(_props_root, pos + Vector3(0.0, 0.40, 0.0), Vector3(3.2, 0.78, 1.15), _mat_wood, 2, true)
	if tilt_z > 0.05:
		table.position.y += 0.15
		table.rotation = Vector3(0.0, 0.2, tilt_z)


# ---------- NAVIGATION LINKS & MESH ----------

func _build_nav_links() -> void:
	# Broken window bidirectional vault links (Courtyard <-> Floor 1 Classrooms)
	_add_nav_link(Vector3(-20.0, 0.05, 1.8), Vector3(-20.0, FLOOR_1_Y + 0.05, -1.3), true)
	_add_nav_link(Vector3(11.0, 0.05, 1.8), Vector3(11.0, FLOOR_1_Y + 0.05, -1.3), true)
	_add_nav_link(Vector3(21.0, 0.05, 1.8), Vector3(21.0, FLOOR_1_Y + 0.05, -1.3), true)
	# One-way drop from 2nd floor Gym Balcony onto crash mats in Gym!
	_add_nav_link(Vector3(10.0, FLOOR_2_Y + 0.05, -16.2), Vector3(10.0, FLOOR_1_Y + 0.35, -18.2), false)


func _add_nav_link(p_start: Vector3, p_end: Vector3, bidirectional: bool) -> void:
	var link := NavigationLink3D.new()
	link.start_position = p_start
	link.end_position = p_end
	link.bidirectional = bidirectional
	link.enter_cost = 1.6
	link.travel_cost = 1.6
	_links_root.add_child(link)


func _setup_key_candidates() -> void:
	key_spawn_candidates = [
		{"pos": Vector3(-20.0, FLOOR_1_Y + 1.05, -1.8), "hint": "Кабинет 101"},
		{"pos": Vector3(21.0, FLOOR_1_Y + 1.05, -1.8), "hint": "Кабинет 104"},
		{"pos": Vector3(-22.0, FLOOR_1_Y + 1.25, -25.8), "hint": "Столовая"},
		{"pos": Vector3(-7.2, FLOOR_1_Y + 0.90, -21.0), "hint": "Раздевалка"},
		{"pos": Vector3(16.0, FLOOR_1_Y + 1.25, -27.2), "hint": "Спортзал"},
		{"pos": Vector3(-22.5, FLOOR_2_Y + 0.95, -23.5), "hint": "Библиотека (2 эт.)"},
		{"pos": Vector3(10.0, FLOOR_2_Y + 0.95, -15.6), "hint": "Балкон спортзала (2 эт.)"},
		{"pos": Vector3(1.0, FLOOR_2_Y + 1.05, -1.8), "hint": "Учительская (2 эт.)"},
		{"pos": Vector3(-1.0, FLOOR_3_Y + 1.05, -2.2), "hint": "Чердачный класс (3 эт.)"},
		{"pos": Vector3(-16.0, FLOOR_3_Y + 0.95, -20.5), "hint": "Крыша школы (3 эт.)"},
	]

	patrol_waypoints = [
		Vector3(0.0, 0.05, 16.0),
		Vector3(-12.0, 0.05, 19.0),
		Vector3(0.0, 0.05, 34.0),
		Vector3(0.0, FLOOR_1_Y + 0.05, -5.0),
		Vector3(-22.0, FLOOR_1_Y + 0.05, -12.0),
		Vector3(22.0, FLOOR_1_Y + 0.05, -12.0),
		Vector3(-20.0, FLOOR_1_Y + 0.05, -5.0),
		Vector3(21.0, FLOOR_1_Y + 0.05, -5.0),
		Vector3(-22.0, FLOOR_1_Y + 0.05, -21.0),
		Vector3(-7.0, FLOOR_1_Y + 0.05, -21.0),
		Vector3(10.0, FLOOR_1_Y + 0.05, -21.0),
		Vector3(-22.0, FLOOR_2_Y + 0.05, -12.0),
		Vector3(22.0, FLOOR_2_Y + 0.05, -12.0),
		Vector3(-22.0, FLOOR_2_Y + 0.05, -21.0),
		Vector3(1.0, FLOOR_2_Y + 0.05, -5.0),
		Vector3(10.0, FLOOR_2_Y + 0.05, -15.5),
		Vector3(0.0, FLOOR_3_Y + 0.05, -12.0),
		Vector3(-16.0, FLOOR_3_Y + 0.05, -20.0),
	]


func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_radius = 0.50
	nav_mesh.agent_height = 2.00
	nav_mesh.agent_max_climb = 0.50
	nav_mesh.agent_max_slope = 54.0
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_mesh.geometry_source_group_name = &"nav_source"

	nav_region.navigation_mesh = nav_mesh
	nav_region.bake_navigation_mesh(false)
