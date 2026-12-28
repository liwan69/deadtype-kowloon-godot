extends Node3D
class_name MongKokAlley

## Builds the 30-second vertical slice 3D Mong Kok Rainy Neon Narrow Alley:
## - Segment 1: Narrow alley straight ahead (z = +4 to -24, width 6m)
## - 90-degree right corner turn at (0, 0, -24)
## - Segment 2: Side back-alley dead-end (x = 0 to +26, width 6m)
## - Wet reflective asphalt puddles, Tong Lau walls, metal shutters, HK Red Taxi,
##   glowing Cantonese neon signs, flickering corner neon, and storm lightning.

signal lightning_struck

var _flicker_light: OmniLight3D
var _flicker_mesh: MeshInstance3D
var _taxi_hazards: Array[OmniLight3D] = []
var _lightning_light: DirectionalLight3D
var _env: Environment

var _time: float = 0.0
var _next_lightning: float = 7.5
var _lightning_energy: float = 0.0


func _ready() -> void:
	_setup_environment()
	_build_alley_architecture()
	_build_neon_signs()
	_build_alley_props()
	_spawn_hk_taxi()


func _process(delta: float) -> void:
	_time += delta

	# Flickering corner pink neon ("桑拿夜市")
	if _flicker_light:
		var pulse := sin(_time * 19.0) * sin(_time * 43.0)
		var on_factor := 0.2 if pulse > 0.72 else 1.0
		_flicker_light.light_energy = 4.2 * on_factor
		if _flicker_mesh and _flicker_mesh.material_override is StandardMaterial3D:
			var mat := _flicker_mesh.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 2.6 * on_factor

	# Blinking HK Red Taxi hazard lights
	var hazard_on := fmod(_time, 0.9) < 0.42
	for h in _taxi_hazards:
		h.light_energy = 2.6 if hazard_on else 0.08

	# Periodic Hong Kong thunderstorm lightning flash
	_next_lightning -= delta
	if _next_lightning <= 0.0:
		_lightning_energy = 3.8
		_next_lightning = randf_range(9.0, 15.0)
		lightning_struck.emit()

	if _lightning_energy > 0.01:
		_lightning_energy = lerpf(_lightning_energy, 0.0, minf(1.0, delta * 9.0))
		if _lightning_light:
			_lightning_light.light_energy = 0.25 + _lightning_energy
		if _env:
			_env.ambient_light_energy = 0.35 + _lightning_energy * 0.22
	elif _lightning_light:
		_lightning_light.light_energy = 0.25


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.018, 0.022, 0.042)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.14, 0.17, 0.28)
	_env.ambient_light_energy = 0.38

	# Atmospheric rainy night fog
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.055, 0.045, 0.09)
	_env.fog_light_energy = 0.9
	_env.fog_density = 0.038
	_env.fog_sky_affect = 0.4

	# Filmic tonemap + neon HDR glow
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.12
	_env.glow_enabled = true
	_env.glow_intensity = 0.85
	_env.glow_strength = 1.15
	_env.glow_bloom = 0.32
	_env.glow_hdr_threshold = 0.95

	we.environment = _env
	add_child(we)

	# Faint cold moonlight / lightning directional light
	_lightning_light = DirectionalLight3D.new()
	_lightning_light.light_color = Color(0.65, 0.78, 1.0)
	_lightning_light.light_energy = 0.25
	_lightning_light.rotation_degrees = Vector3(-62, -28, 0)
	_lightning_light.shadow_enabled = false
	add_child(_lightning_light)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _make_wet_ground_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _load_tex("res://assets/textures/wet_asphalt_albedo.png")
	mat.roughness_texture = _load_tex("res://assets/textures/wet_asphalt_roughness.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/wet_asphalt_normal.png")
	mat.normal_scale = 0.85
	# Puddle reflections shimmer strongly under neon OmniLights
	mat.metallic = 0.28
	mat.roughness = 0.92
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.uv1_scale = uv_scale
	return mat


func _make_wall_material(uv_scale: Vector3, tint: Color = Color(0.85, 0.88, 0.95)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _load_tex("res://assets/textures/hk_wall_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/hk_wall_normal.png")
	mat.normal_scale = 1.1
	mat.roughness = 0.58
	mat.metallic = 0.08
	mat.uv1_scale = uv_scale
	return mat


func _make_shutter_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _load_tex("res://assets/textures/shutter_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/shutter_normal.png")
	mat.normal_scale = 1.2
	mat.metallic = 0.45
	mat.roughness = 0.42
	mat.uv1_scale = uv_scale
	return mat


func _add_box(size: Vector3, pos: Vector3, mat: Material, rot_y_deg: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(mi)
	return mi


func _build_alley_architecture() -> void:
	# --- WET REFLECTIVE GROUND ---
	# Segment 1 floor: x in [-3.4, +3.4], z in [-27.6, +6.0]
	var floor_mat1 := _make_wet_ground_material(Vector3(2.2, 10.5, 1.0))
	var f1 := MeshInstance3D.new()
	var pm1 := PlaneMesh.new()
	pm1.size = Vector2(6.8, 33.6)
	f1.mesh = pm1
	f1.material_override = floor_mat1
	f1.position = Vector3(0.0, 0.0, -10.8)
	add_child(f1)

	# Segment 2 floor (after 90° right turn): x in [+3.4, +27.4], z in [-27.6, -20.4]
	var floor_mat2 := _make_wet_ground_material(Vector3(7.5, 2.2, 1.0))
	var f2 := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(24.0, 7.2)
	f2.mesh = pm2
	f2.material_override = floor_mat2
	f2.position = Vector3(15.4, 0.0, -24.0)
	add_child(f2)

	# Raised wet concrete kerbs along alley edges
	var kerb_mat := StandardMaterial3D.new()
	kerb_mat.albedo_color = Color(0.16, 0.17, 0.2)
	kerb_mat.roughness = 0.32
	kerb_mat.metallic = 0.15
	_add_box(Vector3(0.45, 0.16, 33.0), Vector3(-3.1, 0.08, -10.5), kerb_mat)
	_add_box(Vector3(0.45, 0.16, 26.5), Vector3(3.1, 0.08, -7.25), kerb_mat)
	_add_box(Vector3(23.5, 0.16, 0.45), Vector3(15.0, 0.08, -27.2), kerb_mat)
	_add_box(Vector3(23.5, 0.16, 0.45), Vector3(15.0, 0.08, -20.8), kerb_mat)

	# --- TONG LAU TENEMENT WALLS (14m tall enclosing narrow alley) ---
	var wall_h := 14.0
	# Seg 1 Left wall (x = -3.6, z from +6 to -27.8)
	_add_box(Vector3(0.6, wall_h, 34.0), Vector3(-3.6, wall_h * 0.5, -10.9),
		_make_wall_material(Vector3(8.5, 3.2, 1.0), Color(0.82, 0.85, 0.92)))
	# Seg 1 Right wall stops at corner z = -20.5
	_add_box(Vector3(0.6, wall_h, 26.5), Vector3(3.6, wall_h * 0.5, -7.25),
		_make_wall_material(Vector3(6.6, 3.2, 1.0), Color(0.86, 0.84, 0.88)))
	# Behind player wall (closes entrance vista)
	_add_box(Vector3(7.8, wall_h, 0.6), Vector3(0.0, wall_h * 0.5, 6.2),
		_make_wall_material(Vector3(2.0, 3.2, 1.0)))

	# Seg 2 Far-North wall (runs from x = -3.6 to +27.5 at z = -27.7)
	_add_box(Vector3(31.2, wall_h, 0.6), Vector3(11.95, wall_h * 0.5, -27.7),
		_make_wall_material(Vector3(7.8, 3.2, 1.0), Color(0.80, 0.85, 0.92)))
	# Seg 2 Near-South wall (runs from x = +3.6 to +27.5 at z = -20.5)
	_add_box(Vector3(24.0, wall_h, 0.6), Vector3(15.6, wall_h * 0.5, -20.5),
		_make_wall_material(Vector3(6.0, 3.2, 1.0), Color(0.88, 0.83, 0.86)))
	# Dead-end alley wall at x = +27.4
	_add_box(Vector3(0.6, wall_h, 7.8), Vector3(27.4, wall_h * 0.5, -24.1),
		_make_wall_material(Vector3(2.0, 3.2, 1.0), Color(0.75, 0.78, 0.82)))

	# --- GROUND-FLOOR METAL SHOP SHUTTERS ---
	var shut_mat := _make_shutter_material(Vector3(1.5, 1.0, 1.0))
	for z_pos in [-2.5, -8.5, -14.5, -20.0]:
		_add_box(Vector3(0.14, 3.1, 3.8), Vector3(-3.26, 1.55, z_pos), shut_mat)
	for z_pos in [-3.5, -11.5, -17.5]:
		_add_box(Vector3(0.14, 3.1, 3.8), Vector3(3.26, 1.55, z_pos), shut_mat)
	for x_pos in [8.0, 14.5, 21.0]:
		_add_box(Vector3(3.8, 3.1, 0.14), Vector3(x_pos, 1.55, -27.36), shut_mat)
		_add_box(Vector3(3.8, 3.1, 0.14), Vector3(x_pos, 1.55, -20.84), shut_mat)
	# Big dead-end shutter gate
	_add_box(Vector3(0.18, 3.8, 5.4), Vector3(27.05, 1.9, -24.1), _make_shutter_material(Vector3(2.2, 1.3, 1.0)))


func _add_neon_sign(tex_path: String, pos: Vector3, size: Vector2, rot_y_deg: float, light_col: Color, light_energy: float, light_range: float, make_flicker: bool = false) -> void:
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.08, 0.09, 0.12)
	frame_mat.metallic = 0.7
	frame_mat.roughness = 0.35

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(holder)

	# Dark metal neon housing
	var box_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x + 0.12, size.y + 0.12, 0.16)
	box_mi.mesh = bm
	box_mi.material_override = frame_mat
	holder.add_child(box_mi)

	# Glowing emissive sign face (front + back)
	var sign_mat := StandardMaterial3D.new()
	var tex := _load_tex(tex_path)
	sign_mat.albedo_texture = tex
	sign_mat.emission_enabled = true
	sign_mat.emission_texture = tex
	sign_mat.emission = Color(1.0, 1.0, 1.0)
	sign_mat.emission_energy_multiplier = 2.6
	sign_mat.roughness = 0.2

	for side in [-1.0, 1.0]:
		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = size
		face.mesh = qm
		face.material_override = sign_mat
		face.position = Vector3(0.0, 0.0, side * 0.09)
		if side < 0.0:
			face.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		holder.add_child(face)
		if make_flicker and side > 0.0:
			_flicker_mesh = face

	# Real colored OmniLight3D casting reflections onto wet asphalt & walls
	var light := OmniLight3D.new()
	light.light_color = light_col
	light.light_energy = light_energy
	light.omni_range = light_range
	light.omni_attenuation = 1.35
	light.position = Vector3(0.0, -0.35, 0.55)
	holder.add_child(light)
	if make_flicker:
		_flicker_light = light


func _build_neon_signs() -> void:
	# Segment 1 overhead protruding Hong Kong neon signs
	_add_neon_sign("res://assets/textures/neon_pawn.png",
		Vector3(-2.15, 4.7, -5.5), Vector2(1.4, 2.8), 0.0,
		Color(1.0, 0.22, 0.28), 4.4, 15.0)
	_add_neon_sign("res://assets/textures/neon_cafe.png",
		Vector3(2.15, 4.2, -11.0), Vector2(1.3, 2.6), 0.0,
		Color(0.08, 0.88, 1.0), 4.6, 16.0)
	_add_neon_sign("res://assets/textures/neon_mahjong.png",
		Vector3(-2.1, 5.1, -17.5), Vector2(1.4, 2.8), 0.0,
		Color(0.2, 1.0, 0.52), 4.0, 15.0)

	# 90-degree corner hero flickering pink neon ("桑拿夜市")
	_add_neon_sign("res://assets/textures/neon_sauna.png",
		Vector3(-0.2, 4.4, -26.8), Vector2(1.5, 3.0), 0.0,
		Color(1.0, 0.14, 0.68), 4.5, 18.0, true)

	# Segment 2 side alley neon signs
	_add_neon_sign("res://assets/textures/neon_club.png",
		Vector3(9.5, 4.8, -21.9), Vector2(1.4, 2.8), -90.0,
		Color(0.82, 0.28, 1.0), 4.4, 16.0)
	_add_neon_sign("res://assets/textures/neon_cafe.png",
		Vector3(16.8, 4.5, -26.1), Vector2(1.3, 2.6), -90.0,
		Color(0.05, 0.85, 1.0), 4.2, 15.0)

	# Dead-end Quarantine Warning Banner ("封鎖疫區")
	_add_neon_sign("res://assets/textures/neon_danger.png",
		Vector3(26.7, 4.9, -24.1), Vector2(4.4, 1.6), -90.0,
		Color(1.0, 0.16, 0.14), 5.2, 18.0)


func _build_alley_props() -> void:
	var ac_mat := StandardMaterial3D.new()
	ac_mat.albedo_color = Color(0.45, 0.47, 0.50)
	ac_mat.roughness = 0.6
	ac_mat.metallic = 0.35

	var bamboo_mat := StandardMaterial3D.new()
	bamboo_mat.albedo_color = Color(0.32, 0.38, 0.22)
	bamboo_mat.roughness = 0.72

	var dumpster_mat := StandardMaterial3D.new()
	dumpster_mat.albedo_color = Color(0.11, 0.22, 0.16)
	dumpster_mat.roughness = 0.45
	dumpster_mat.metallic = 0.5

	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.22, 0.24, 0.28)
	pipe_mat.metallic = 0.75
	pipe_mat.roughness = 0.38

	# Protruding HK air-conditioner units along upper walls
	for z_ac in [-4.0, -9.0, -15.5, -21.5]:
		_add_box(Vector3(0.65, 0.52, 0.85), Vector3(-2.98, 3.65, z_ac), ac_mat)
		_add_box(Vector3(0.65, 0.52, 0.85), Vector3(2.98, 4.05, z_ac + 1.4), ac_mat)
	for x_ac in [6.5, 13.0, 19.5]:
		_add_box(Vector3(0.85, 0.52, 0.65), Vector3(x_ac, 3.8, -27.05), ac_mat)
		_add_box(Vector3(0.85, 0.52, 0.65), Vector3(x_ac + 1.2, 3.6, -21.15), ac_mat)

	# Bamboo scaffolding cluster at the corner building
	for i in range(6):
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.05
		cm.height = 9.0
		pole.mesh = cm
		pole.material_override = bamboo_mat
		pole.position = Vector3(-3.0, 4.5, -20.5 - i * 1.1)
		add_child(pole)
	for y_bar in [2.6, 4.4, 6.2, 8.0]:
		var bar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = 6.2
		bar.mesh = cm
		bar.material_override = bamboo_mat
		bar.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		bar.position = Vector3(-2.92, y_bar, -23.3)
		add_child(bar)

	# Dumpsters & cover crates along narrow alley walls
	_add_box(Vector3(1.15, 1.15, 1.9), Vector3(2.45, 0.58, -14.8), dumpster_mat, 4.0)
	_add_box(Vector3(1.85, 1.15, 1.15), Vector3(6.8, 0.58, -26.4), dumpster_mat, -6.0)
	_add_box(Vector3(1.5, 1.05, 1.1), Vector3(18.5, 0.53, -21.7), dumpster_mat, 8.0)

	# Overhead cables & utility pipes spanning across narrow alley
	for z_pipe in [-6.5, -13.5, -19.5]:
		_add_box(Vector3(6.8, 0.08, 0.08), Vector3(0.0, 6.3 + fmod(abs(z_pipe), 1.3), z_pipe), pipe_mat)
	for x_pipe in [7.5, 14.5, 21.5]:
		_add_box(Vector3(0.08, 0.08, 6.8), Vector3(x_pipe, 6.2, -24.1), pipe_mat)


func _spawn_hk_taxi() -> void:
	var taxi_path := "res://assets/models/hk_taxi.glb"
	var taxi_root := Node3D.new()
	taxi_root.position = Vector3(-1.35, 0.0, -9.2)
	taxi_root.rotation_degrees = Vector3(0.0, 24.0, 0.0)
	add_child(taxi_root)

	if ResourceLoader.exists(taxi_path):
		var packed := load(taxi_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			taxi_root.add_child(inst)
			# Auto-scale taxi cleanly to ~1.55m height
			var aabb := _compute_aabb(inst)
			if aabb.size.y > 0.01:
				var s := 1.55 / aabb.size.y
				inst.scale = Vector3.ONE * s
				inst.position.y = -aabb.position.y * s
	else:
		# Fallback HK red taxi box
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.75, 0.08, 0.1)
		red.metallic = 0.6
		red.roughness = 0.25
		var fallback := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.75, 1.35, 4.1)
		fallback.mesh = bm
		fallback.material_override = red
		fallback.position = Vector3(0.0, 0.68, 0.0)
		taxi_root.add_child(fallback)

	# Headlight cone piercing through rain fog
	var head := SpotLight3D.new()
	head.light_color = Color(1.0, 0.94, 0.78)
	head.light_energy = 7.5
	head.spot_range = 16.0
	head.spot_angle = 36.0
	head.position = Vector3(0.0, 0.72, 1.95)
	head.rotation_degrees = Vector3(-8.0, 180.0, 0.0)
	taxi_root.add_child(head)

	# Blinking amber hazard lights
	for hx in [-0.75, 0.75]:
		var hz := OmniLight3D.new()
		hz.light_color = Color(1.0, 0.58, 0.05)
		hz.light_energy = 2.5
		hz.omni_range = 4.2
		hz.position = Vector3(hx, 0.7, 1.9)
		taxi_root.add_child(hz)
		_taxi_hazards.append(hz)


func _compute_aabb(node: Node, parent_xf: Transform3D = Transform3D.IDENTITY) -> AABB:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	var result := AABB()
	var has_any := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			result = xf * mi.mesh.get_aabb()
			has_any = true
	for child in node.get_children():
		var sub := _compute_aabb(child, xf)
		if sub.size != Vector3.ZERO:
			if not has_any:
				result = sub
				has_any = true
			else:
				result = result.merge(sub)
	return result
