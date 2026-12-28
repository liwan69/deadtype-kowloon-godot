extends Node3D
class_name MongKokAlley

## v5.0 Photorealistic 3-Segment Z-Shaped Mong Kok & Kowloon Wet Market (Mobile 60 FPS):
## - Segment 1: Narrow rainy Mong Kok neon alley + crashed HK Red Taxi + 金龍冰室 Cha Chaan Teng
## - Segment 2: 90° Right turn side alley with glowing shopfronts & hostage rescue beat
## - Segment 3: 90° Left turn into 九龍街市暴雨廣場 (ceramic wet-market tiled walls, Dai Pai Dong canopies,
##   FEHD 食環署 dumpsters, overhead warm market bulb strings, 旺角大排檔 & 封鎖疫區 neon signs)
## - Strict mobile light budget: <= 6 OmniLight3D nodes total across all 3 segments!

signal lightning_struck

var _flicker_light: OmniLight3D
var _flicker_mesh: MeshInstance3D
var _taxi_hazard_light: OmniLight3D
var _lightning_light: DirectionalLight3D
var _env: Environment

var lpg_root: Node3D
var lpg_light: OmniLight3D
var lpg_exploded: bool = false
var _explosion_light: OmniLight3D
var _explosion_energy: float = 0.0

var hostage_root: Node3D

var _time: float = 0.0
var _next_lightning: float = 8.5
var _lightning_energy: float = 0.0


func _ready() -> void:
	_setup_environment()
	_build_skyline_backdrops()
	_build_alley_architecture()
	_build_neon_signs()
	_build_alley_props()
	_spawn_hk_taxi()
	_build_interactive_lpg_tank()
	_build_hostage_prop()


func reset_interactive_props() -> void:
	relocate_lpg(Vector3(1.55, 0.0, -14.2))
	if hostage_root:
		hostage_root.visible = false


func relocate_lpg(world_pos: Vector3) -> void:
	lpg_exploded = false
	if lpg_root:
		lpg_root.position = world_pos
		lpg_root.visible = true
	if lpg_light:
		lpg_light.light_energy = 1.6


func show_hostage(show: bool) -> void:
	if hostage_root:
		hostage_root.visible = show


func get_lpg_world_position() -> Vector3:
	if lpg_root:
		return lpg_root.global_position + Vector3(0.0, 0.55, 0.0)
	return Vector3(1.55, 0.55, -14.2)


func trigger_lpg_explosion() -> void:
	if lpg_exploded:
		return
	lpg_exploded = true
	if lpg_root:
		lpg_root.visible = false
	if lpg_light:
		lpg_light.light_energy = 0.0

	var pos := get_lpg_world_position()
	_explosion_energy = 12.0
	if _explosion_light:
		_explosion_light.global_position = pos + Vector3(0.0, 0.8, 0.0)
		_explosion_light.light_energy = _explosion_energy

	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 48
	p.lifetime = 0.72
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 85.0
	p.gravity = Vector3(0.0, -9.5, 0.0)
	p.initial_velocity_min = 3.5
	p.initial_velocity_max = 9.0
	p.scale_amount_min = 0.9
	p.scale_amount_max = 2.6

	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.06)
	mat.emission_energy_multiplier = 3.5
	sm.material = mat
	p.mesh = sm

	add_child(p)
	p.global_position = pos
	p.emitting = true

	var cleanup := get_tree().create_timer(1.0)
	cleanup.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func _process(delta: float) -> void:
	_time += delta

	# Flickering corner pink neon ("桑拿夜市")
	if _flicker_light:
		var pulse := sin(_time * 18.0) * sin(_time * 41.0)
		var on_factor := 0.25 if pulse > 0.74 else 1.0
		_flicker_light.light_energy = 3.4 * on_factor
		if _flicker_mesh and _flicker_mesh.material_override is StandardMaterial3D:
			var mat := _flicker_mesh.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.65 * on_factor

	if _taxi_hazard_light:
		var hazard_on := fmod(_time, 0.95) < 0.42
		_taxi_hazard_light.light_energy = 1.6 if hazard_on else 0.05

	if lpg_light and not lpg_exploded:
		lpg_light.light_energy = 1.2 + 0.8 * (0.5 + 0.5 * sin(_time * 7.5))

	if _explosion_energy > 0.02:
		_explosion_energy = lerpf(_explosion_energy, 0.0, minf(1.0, delta * 5.5))
		if _explosion_light:
			_explosion_light.light_energy = _explosion_energy
	elif _explosion_light:
		_explosion_light.light_energy = 0.0

	_next_lightning -= delta
	if _next_lightning <= 0.0:
		_lightning_energy = 2.6
		_next_lightning = randf_range(10.0, 16.0)
		lightning_struck.emit()

	if _lightning_energy > 0.01:
		_lightning_energy = lerpf(_lightning_energy, 0.0, minf(1.0, delta * 8.5))
		if _lightning_light:
			_lightning_light.light_energy = 0.34 + _lightning_energy
	elif _lightning_light:
		_lightning_light.light_energy = 0.34


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.028, 0.036, 0.062)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.24, 0.27, 0.38)
	_env.ambient_light_energy = 0.68

	# Lighter atmospheric rainy haze so photorealistic Tong Lau details pop clearly
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.08, 0.065, 0.13)
	_env.fog_light_energy = 0.95
	_env.fog_density = 0.024
	_env.fog_sky_affect = 0.30

	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.10
	_env.glow_enabled = true
	_env.glow_intensity = 0.48
	_env.glow_strength = 0.88
	_env.glow_bloom = 0.14
	_env.glow_hdr_threshold = 1.12

	we.environment = _env
	add_child(we)

	_lightning_light = DirectionalLight3D.new()
	_lightning_light.light_color = Color(0.72, 0.82, 1.0)
	_lightning_light.light_energy = 0.34
	_lightning_light.rotation_degrees = Vector3(-58, -28, 0)
	_lightning_light.shadow_enabled = false
	add_child(_lightning_light)

	_explosion_light = OmniLight3D.new()
	_explosion_light.light_color = Color(1.0, 0.52, 0.12)
	_explosion_light.light_energy = 0.0
	_explosion_light.omni_range = 14.0
	add_child(_explosion_light)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _build_skyline_backdrops() -> void:
	# Towering rainy Mong Kok night skyline visible above the narrow alley & at corridor ends!
	var sky_tex := _load_tex("res://assets/textures/hk_skyline.jpg")
	if sky_tex == null:
		return

	var sky_mat := StandardMaterial3D.new()
	sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.albedo_texture = sky_tex
	sky_mat.albedo_color = Color(0.85, 0.88, 1.0)
	sky_mat.fog_enabled = false

	# Far backdrop beyond Segment 1 (behind the corner building, rising high into the storm clouds)
	var b1 := MeshInstance3D.new()
	var q1 := QuadMesh.new()
	q1.size = Vector2(36.0, 21.0)
	b1.mesh = q1
	b1.material_override = sky_mat
	b1.position = Vector3(0.0, 14.5, -34.0)
	add_child(b1)

	# Far backdrop beyond Segment 2 east wall
	var b2 := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(36.0, 21.0)
	b2.mesh = q2
	b2.material_override = sky_mat
	b2.position = Vector3(36.0, 14.5, -24.0)
	b2.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	add_child(b2)

	# Far backdrop beyond Segment 3 Wet Market Courtyard dead-end
	var b3 := MeshInstance3D.new()
	var q3 := QuadMesh.new()
	q3.size = Vector2(40.0, 22.0)
	b3.mesh = q3
	b3.material_override = sky_mat
	b3.position = Vector3(26.0, 15.0, -64.0)
	add_child(b3)

	# Extended overhead dark storm sky canopy closing the top void across all 3 segments
	var top_mat := StandardMaterial3D.new()
	top_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	top_mat.albedo_texture = sky_tex
	top_mat.albedo_color = Color(0.45, 0.52, 0.68)
	var top := MeshInstance3D.new()
	var pt := PlaneMesh.new()
	pt.size = Vector2(58.0, 82.0)
	top.mesh = pt
	top.material_override = top_mat
	top.position = Vector3(14.0, 14.2, -26.0)
	top.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	add_child(top)


func _make_wet_ground_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.94, 1.0)
	mat.albedo_texture = _load_tex("res://assets/textures/wet_asphalt_albedo.png")
	mat.roughness_texture = _load_tex("res://assets/textures/wet_asphalt_roughness.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/wet_asphalt_normal.png")
	mat.normal_scale = 0.9
	mat.metallic = 0.22
	mat.roughness = 0.85
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.uv1_scale = uv_scale
	return mat


func _make_wall_material(uv_scale: Vector3, tint: Color = Color(0.92, 0.94, 0.98)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _load_tex("res://assets/textures/hk_wall_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/hk_wall_normal.png")
	mat.normal_scale = 1.15
	# Warmly glowing Hong Kong Tong Lau apartment windows baked into emission mask!
	var em_tex := _load_tex("res://assets/textures/hk_wall_emission.png")
	if em_tex != null:
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = em_tex
		mat.emission = Color(1.0, 0.92, 0.72)
		mat.emission_energy_multiplier = 1.75
	mat.roughness = 0.56
	mat.metallic = 0.08
	mat.uv1_scale = uv_scale
	return mat


func _make_shutter_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.96, 0.98)
	mat.albedo_texture = _load_tex("res://assets/textures/shutter_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/shutter_normal.png")
	mat.normal_scale = 1.2
	mat.metallic = 0.40
	mat.roughness = 0.44
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	return mat


func _make_ac_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _load_tex("res://assets/textures/ac_unit_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/ac_unit_normal.png")
	mat.normal_scale = 1.3
	mat.metallic = 0.42
	mat.roughness = 0.52
	return mat


func _make_cafe_shopfront_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.98, 1.0)
	mat.albedo_texture = _load_tex("res://assets/textures/cafe_shopfront_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/cafe_shopfront_normal.png")
	mat.normal_scale = 1.15
	var em_tex := _load_tex("res://assets/textures/cafe_shopfront_emission.png")
	if em_tex != null:
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = em_tex
		mat.emission = Color(1.0, 0.94, 0.80)
		mat.emission_energy_multiplier = 2.0
	mat.metallic = 0.25
	mat.roughness = 0.34
	return mat


func _make_wet_market_wall_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.94, 0.95, 0.97)
	mat.albedo_texture = _load_tex("res://assets/textures/wet_market_wall_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/wet_market_wall_normal.png")
	mat.normal_scale = 1.25
	mat.metallic = 0.14
	mat.roughness = 0.38
	mat.uv1_scale = uv_scale
	return mat


func _make_dumpster_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.97, 0.96)
	mat.albedo_texture = _load_tex("res://assets/textures/dumpster_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/dumpster_normal.png")
	mat.normal_scale = 1.2
	mat.metallic = 0.48
	mat.roughness = 0.46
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


func _add_wall_quad(size: Vector2, pos: Vector3, rot_y_deg: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(mi)
	return mi


func _build_alley_architecture() -> void:
	# Photorealistic wet HK alley tarmac floor across all 3 Z-shaped segments (non-overlapping, zero z-fighting!)
	# Segment 1: X in [-3.4, +3.4], Z in [-27.6, +6.0]
	var f1 := MeshInstance3D.new()
	var pm1 := PlaneMesh.new()
	pm1.size = Vector2(6.8, 33.6)
	f1.mesh = pm1
	f1.material_override = _make_wet_ground_material(Vector3(1.6, 8.0, 1.0))
	f1.position = Vector3(0.0, 0.0, -10.8)
	add_child(f1)

	# Segment 2: X in [+3.4, +22.5], Z in [-27.6, -20.4]
	var f2 := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(19.1, 7.2)
	f2.mesh = pm2
	f2.material_override = _make_wet_ground_material(Vector3(4.5, 1.6, 1.0))
	f2.position = Vector3(12.95, 0.0, -24.0)
	add_child(f2)

	# Segment 3 (九龍街市暴雨廣場): X in [+22.5, +29.5] (width 7.0m, center X=26.0), Z in [-56.5, -20.5] (length 36.0m)
	var f3 := MeshInstance3D.new()
	var pm3 := PlaneMesh.new()
	pm3.size = Vector2(7.0, 36.2)
	f3.mesh = pm3
	f3.material_override = _make_wet_ground_material(Vector3(1.65, 8.5, 1.0))
	f3.position = Vector3(26.0, 0.0, -38.5)
	add_child(f3)

	# Raised wet concrete kerbs across Segments 1, 2, 3
	var kerb_mat := StandardMaterial3D.new()
	kerb_mat.albedo_color = Color(0.24, 0.25, 0.28)
	kerb_mat.roughness = 0.36
	kerb_mat.metallic = 0.14
	_add_box(Vector3(0.45, 0.16, 33.0), Vector3(-3.1, 0.08, -10.5), kerb_mat)
	_add_box(Vector3(0.45, 0.16, 26.5), Vector3(3.1, 0.08, -7.25), kerb_mat)
	_add_box(Vector3(19.2, 0.16, 0.45), Vector3(12.9, 0.08, -27.2), kerb_mat)
	_add_box(Vector3(26.0, 0.16, 0.45), Vector3(16.3, 0.08, -20.72), kerb_mat)
	_add_box(Vector3(0.45, 0.16, 29.0), Vector3(22.72, 0.08, -41.9), kerb_mat)
	_add_box(Vector3(0.45, 0.16, 35.8), Vector3(29.28, 0.08, -38.5), kerb_mat)

	# Photorealistic Tong Lau Tenement Walls (clean vertical quads, zero stretched UVs)
	var wall_h: float = 13.5
	# Seg 1 Left wall (faces +X)
	_add_wall_quad(Vector2(34.0, wall_h), Vector3(-3.3, wall_h * 0.5, -10.9), 90.0,
		_make_wall_material(Vector3(4.8, 2.0, 1.0), Color(0.92, 0.94, 0.98)))
	# Seg 1 Right wall (faces -X, stops at corner z = -20.5)
	_add_wall_quad(Vector2(26.5, wall_h), Vector3(3.3, wall_h * 0.5, -7.25), -90.0,
		_make_wall_material(Vector3(3.8, 2.0, 1.0), Color(0.95, 0.92, 0.96)))
	# Seg 2 North wall (faces +Z, stops cleanly at X = 22.5 to open up Segment 3!)
	_add_wall_quad(Vector2(25.8, wall_h), Vector3(9.6, wall_h * 0.5, -27.4), 0.0,
		_make_wall_material(Vector3(3.7, 2.0, 1.0), Color(0.90, 0.94, 0.98)))
	# Seg 2 South wall (faces -Z, runs from X = 3.3 to X = 29.5 meeting Seg 3 East wall)
	_add_wall_quad(Vector2(26.2, wall_h), Vector3(16.4, wall_h * 0.5, -20.5), 180.0,
		_make_wall_material(Vector3(3.7, 2.0, 1.0), Color(0.94, 0.91, 0.95)))

	# Seg 2 gritty wet-market ceramic tile accent panels between shopfronts
	var seg2_tile_mat := _make_wet_market_wall_material(Vector3(0.85, 1.0, 1.0))
	for x_tile in [11.2, 18.0]:
		_add_wall_quad(Vector2(3.0, 4.2), Vector3(float(x_tile), 2.1, -27.37), 0.0, seg2_tile_mat)
		_add_wall_quad(Vector2(3.0, 4.2), Vector3(float(x_tile), 2.1, -20.53), 180.0, seg2_tile_mat)

	# Segment 3 (九龍街市暴雨廣場): lower 4.5m wet-market ceramic tiles + upper 9.5m Tong Lau tenements
	var lower_h: float = 4.5
	var upper_h: float = 9.5
	var upper_y: float = lower_h + upper_h * 0.5
	# Seg 3 West wall (X = 22.5, faces +X, Z = -27.4 to -56.5, len = 29.1)
	_add_wall_quad(Vector2(29.1, lower_h), Vector3(22.5, lower_h * 0.5, -41.95), 90.0,
		_make_wet_market_wall_material(Vector3(6.5, 1.0, 1.0)))
	_add_wall_quad(Vector2(29.1, upper_h), Vector3(22.5, upper_y, -41.95), 90.0,
		_make_wall_material(Vector3(4.2, 1.5, 1.0), Color(0.90, 0.93, 0.97)))
	# Seg 3 East wall (X = 29.5, faces -X, Z = -20.5 to -56.5, len = 36.0)
	_add_wall_quad(Vector2(36.0, lower_h), Vector3(29.5, lower_h * 0.5, -38.5), -90.0,
		_make_wet_market_wall_material(Vector3(8.0, 1.0, 1.0)))
	_add_wall_quad(Vector2(36.0, upper_h), Vector3(29.5, upper_y, -38.5), -90.0,
		_make_wall_material(Vector3(5.2, 1.5, 1.0), Color(0.93, 0.91, 0.96)))
	# Seg 3 North dead-end Quarantine wall (Z = -56.5, faces +Z, X = 22.5..29.5)
	_add_wall_quad(Vector2(7.2, lower_h), Vector3(26.0, lower_h * 0.5, -56.5), 0.0,
		_make_wet_market_wall_material(Vector3(1.6, 1.0, 1.0)))
	_add_wall_quad(Vector2(7.2, upper_h), Vector3(26.0, upper_y, -56.5), 0.0,
		_make_wall_material(Vector3(1.2, 1.5, 1.0), Color(0.88, 0.90, 0.95)))

	# Ground-floor Shopfronts: Alternating Authentic HK Shutters & Glowing 金龍冰室 Cha Chaan Teng!
	var shut_mat := _make_shutter_material()
	var cafe_mat := _make_cafe_shopfront_material()

	# Seg 1 West (hero 金龍冰室 right at Beat 3: X = -3.24, Z = -15.6!)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(-3.24, 1.62, -2.8), 90.0, shut_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(-3.24, 1.62, -9.2), 90.0, shut_mat)
	_add_wall_quad(Vector2(4.0, 3.4), Vector3(-3.24, 1.72, -15.6), 90.0, cafe_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(-3.24, 1.62, -22.2), 90.0, shut_mat)

	# Seg 1 East
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(3.24, 1.62, -3.8), -90.0, shut_mat)
	_add_wall_quad(Vector2(3.8, 3.3), Vector3(3.24, 1.67, -11.5), -90.0, cafe_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(3.24, 1.62, -17.6), -90.0, shut_mat)

	# Seg 2 North (hero 金龍冰室 right at Beat 5/6: X = 14.6, Z = -27.34!)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(7.8, 1.62, -27.34), 0.0, shut_mat)
	_add_wall_quad(Vector2(4.0, 3.4), Vector3(14.6, 1.72, -27.34), 0.0, cafe_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(20.2, 1.62, -27.34), 0.0, shut_mat)

	# Seg 2 South
	_add_wall_quad(Vector2(3.8, 3.3), Vector3(7.8, 1.67, -20.56), 180.0, cafe_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(14.6, 1.62, -20.56), 180.0, shut_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(21.2, 1.62, -20.56), 180.0, shut_mat)

	# Seg 3 West (hero 金龍冰室 right at Beat 7: X = 22.56, Z = -36.5!)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(22.56, 1.62, -30.5), 90.0, shut_mat)
	_add_wall_quad(Vector2(4.0, 3.4), Vector3(22.56, 1.72, -36.5), 90.0, cafe_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(22.56, 1.62, -43.5), 90.0, shut_mat)
	_add_wall_quad(Vector2(3.8, 3.3), Vector3(22.56, 1.67, -50.5), 90.0, cafe_mat)

	# Seg 3 East
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(29.44, 1.62, -24.5), -90.0, shut_mat)
	_add_wall_quad(Vector2(3.8, 3.3), Vector3(29.44, 1.67, -31.5), -90.0, cafe_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(29.44, 1.62, -39.5), -90.0, shut_mat)
	_add_wall_quad(Vector2(3.6, 3.2), Vector3(29.44, 1.62, -47.5), -90.0, shut_mat)

	# Seg 3 North dead-end Quarantine shutter gate
	_add_wall_quad(Vector2(4.8, 3.8), Vector3(26.0, 1.9, -56.44), 0.0, shut_mat)

	# Glowing white-cyan HK alley fluorescent bulkhead lamps mounted above shutters (0 OmniLights!)
	var tube_mat := StandardMaterial3D.new()
	tube_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tube_mat.albedo_color = Color(0.92, 0.97, 1.0)
	tube_mat.emission_enabled = true
	tube_mat.emission = Color(0.85, 0.94, 1.0)
	tube_mat.emission_energy_multiplier = 2.6
	for z_t in [-3.8, -11.5, -17.6]:
		_add_box(Vector3(0.08, 0.07, 1.15), Vector3(3.2, 3.35, float(z_t)), tube_mat)
	for z_t in [-2.8, -15.6]:
		_add_box(Vector3(0.08, 0.07, 1.15), Vector3(-3.2, 3.35, float(z_t)), tube_mat)
	for x_t in [7.8, 14.6, 20.2]:
		_add_box(Vector3(1.15, 0.07, 0.08), Vector3(float(x_t), 3.35, -27.28), tube_mat)
	for z_t in [-30.5, -36.5, -43.5, -50.5]:
		_add_box(Vector3(0.08, 0.07, 1.15), Vector3(22.62, 3.55, float(z_t)), tube_mat)
	for z_t in [-31.5, -39.5, -47.5]:
		_add_box(Vector3(0.08, 0.07, 1.15), Vector3(29.38, 3.55, float(z_t)), tube_mat)


func _add_neon_sign(tex_path: String, pos: Vector3, size: Vector2, rot_y_deg: float, light_col: Color, light_energy: float, light_range: float, make_flicker: bool = false, add_light: bool = true, bracket_dir: Vector3 = Vector3.ZERO) -> void:
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.08, 0.09, 0.12)
	frame_mat.metallic = 0.72
	frame_mat.roughness = 0.35

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(holder)

	# Steel mounting truss arms bolting the sign solidly to the Tong Lau wall!
	if bracket_dir != Vector3.ZERO:
		for by in [-size.y * 0.32, size.y * 0.32]:
			var arm := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(1.35, 0.06, 0.06)
			arm.mesh = am
			arm.material_override = frame_mat
			arm.position = Vector3(bracket_dir.x * (size.x * 0.5 + 0.62), by, 0.0)
			holder.add_child(arm)

	var box_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x + 0.12, size.y + 0.12, 0.16)
	box_mi.mesh = bm
	box_mi.material_override = frame_mat
	holder.add_child(box_mi)

	var sign_mat := StandardMaterial3D.new()
	var tex := _load_tex(tex_path)
	sign_mat.albedo_color = Color(1.0, 1.0, 1.0)
	sign_mat.albedo_texture = tex
	sign_mat.emission_enabled = true
	sign_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	sign_mat.emission_texture = tex
	sign_mat.emission = Color(1.0, 1.0, 1.0)
	sign_mat.emission_energy_multiplier = 1.65
	sign_mat.roughness = 0.25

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

	if add_light:
		var light := OmniLight3D.new()
		light.light_color = light_col
		light.light_energy = light_energy
		light.omni_range = light_range
		light.omni_attenuation = 1.4
		light.position = Vector3(0.0, -0.35, 0.55)
		holder.add_child(light)
		if make_flicker:
			_flicker_light = light


func _build_neon_signs() -> void:
	# Light budget discipline: ONLY 3 neon OmniLights (sauna + market + danger) + taxi + lpg + explosion = 6 total!
	_add_neon_sign("res://assets/textures/neon_pawn.png",
		Vector3(-2.05, 4.4, -5.8), Vector2(1.35, 2.7), 0.0,
		Color(1.0, 0.22, 0.30), 3.4, 12.0, false, false, Vector3(-1, 0, 0))
	_add_neon_sign("res://assets/textures/neon_cafe.png",
		Vector3(2.05, 4.0, -11.5), Vector2(1.25, 2.5), 0.0,
		Color(0.08, 0.88, 1.0), 3.6, 12.5, false, false, Vector3(1, 0, 0))
	_add_neon_sign("res://assets/textures/neon_mahjong.png",
		Vector3(-2.0, 4.8, -17.8), Vector2(1.35, 2.7), 0.0,
		Color(0.2, 1.0, 0.52), 2.8, 10.0, false, false, Vector3(-1, 0, 0))

	# 90-degree Seg 1->2 corner hero flickering pink neon ("桑拿夜市") [OmniLight #1 of 3 neons]
	_add_neon_sign("res://assets/textures/neon_sauna.png",
		Vector3(-0.2, 4.2, -26.8), Vector2(1.45, 2.9), 0.0,
		Color(1.0, 0.14, 0.68), 3.8, 15.0, true, true, Vector3.ZERO)

	# Segment 2 side alley neon signs (pure emissive glow, 0 extra OmniLights)
	_add_neon_sign("res://assets/textures/neon_club.png",
		Vector3(10.2, 4.5, -21.9), Vector2(1.35, 2.7), -90.0,
		Color(0.82, 0.28, 1.0), 3.6, 12.5, false, false, Vector3(1, 0, 0))
	_add_neon_sign("res://assets/textures/neon_cafe.png",
		Vector3(17.5, 4.4, -26.1), Vector2(1.25, 2.5), -90.0,
		Color(0.05, 0.85, 1.0), 3.0, 10.0, false, false, Vector3(-1, 0, 0))

	# Segment 2->3 corner hero Wet Market Neon ("旺角大排檔") [OmniLight #2 of 3 neons]
	_add_neon_sign("res://assets/textures/neon_market.png",
		Vector3(24.0, 4.9, -24.1), Vector2(3.6, 2.2), -90.0,
		Color(1.0, 0.70, 0.24), 4.0, 16.5, false, true, Vector3.ZERO)

	# Segment 3 Kowloon Wet Market decorative hanging neon signs (0 extra OmniLights)
	_add_neon_sign("res://assets/textures/neon_mahjong.png",
		Vector3(23.85, 5.2, -33.5), Vector2(1.35, 2.7), 0.0,
		Color(0.2, 1.0, 0.52), 2.8, 10.0, false, false, Vector3(-1, 0, 0))
	_add_neon_sign("res://assets/textures/neon_pawn.png",
		Vector3(28.15, 5.0, -44.0), Vector2(1.35, 2.7), 0.0,
		Color(1.0, 0.22, 0.30), 3.0, 10.0, false, false, Vector3(1, 0, 0))

	# Segment 3 Dead-end Quarantine Warning Banner ("封鎖疫區") [OmniLight #3 of 3 neons]
	_add_neon_sign("res://assets/textures/neon_danger.png",
		Vector3(26.0, 4.8, -56.0), Vector2(4.2, 1.5), 0.0,
		Color(1.0, 0.16, 0.14), 4.4, 18.0, false, true, Vector3.ZERO)


func _add_textured_ac_unit(pos: Vector3, rot_y_deg: float, ac_mat: Material, bracket_mat: Material) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(holder)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.82, 0.62, 0.48)
	body.mesh = bm
	body.material_override = ac_mat
	holder.add_child(body)

	# Steel support brackets underneath
	for bx in [-0.30, 0.30]:
		var br := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.05, 0.05, 0.56)
		br.mesh = m
		br.material_override = bracket_mat
		br.position = Vector3(bx, -0.34, -0.04)
		holder.add_child(br)


func _build_alley_props() -> void:
	var ac_mat := _make_ac_material()
	var dumpster_mat := _make_dumpster_material()

	var bracket_mat := StandardMaterial3D.new()
	bracket_mat.albedo_color = Color(0.16, 0.17, 0.19)
	bracket_mat.metallic = 0.78
	bracket_mat.roughness = 0.42

	var bamboo_mat := StandardMaterial3D.new()
	bamboo_mat.albedo_color = Color(0.36, 0.40, 0.24)
	bamboo_mat.roughness = 0.72

	# Detailed textured HK AC condenser units across all 3 segments
	for z_ac in [-4.5, -10.5, -16.5, -22.0]:
		_add_textured_ac_unit(Vector3(-3.02, 3.75, float(z_ac)), 90.0, ac_mat, bracket_mat)
		_add_textured_ac_unit(Vector3(3.02, 4.10, float(z_ac) + 1.5), -90.0, ac_mat, bracket_mat)
	for x_ac in [6.8, 13.5, 19.6]:
		_add_textured_ac_unit(Vector3(float(x_ac), 3.85, -27.1), 0.0, ac_mat, bracket_mat)
		_add_textured_ac_unit(Vector3(float(x_ac) + 1.4, 3.65, -20.8), 180.0, ac_mat, bracket_mat)
	for z_ac3 in [-31.0, -39.0, -47.0, -53.0]:
		_add_textured_ac_unit(Vector3(22.78, 4.95, float(z_ac3)), 90.0, ac_mat, bracket_mat)
		_add_textured_ac_unit(Vector3(29.22, 5.15, float(z_ac3) + 1.8), -90.0, ac_mat, bracket_mat)

	# Bamboo scaffolding cluster #1: Seg 1->2 corner Tong Lau
	for i in range(5):
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.05
		cm.height = 8.8
		pole.mesh = cm
		pole.material_override = bamboo_mat
		pole.position = Vector3(-3.05, 4.4, -20.8 - i * 1.15)
		add_child(pole)
	for y_bar in [2.6, 4.6, 6.6]:
		var bar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = 5.6
		bar.mesh = cm
		bar.material_override = bamboo_mat
		bar.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		bar.position = Vector3(-2.96, float(y_bar), -23.1)
		add_child(bar)

	# Bamboo scaffolding cluster #2: Seg 3 Kowloon Wet Market East wall
	for i in range(5):
		var pole3 := MeshInstance3D.new()
		var cm3 := CylinderMesh.new()
		cm3.top_radius = 0.045
		cm3.bottom_radius = 0.05
		cm3.height = 9.0
		pole3.mesh = cm3
		pole3.material_override = bamboo_mat
		pole3.position = Vector3(29.24, 4.5, -33.2 - i * 1.2)
		add_child(pole3)
	for y_bar3 in [3.2, 5.2, 7.2]:
		var bar3 := MeshInstance3D.new()
		var cm3b := CylinderMesh.new()
		cm3b.top_radius = 0.04
		cm3b.bottom_radius = 0.04
		cm3b.height = 5.6
		bar3.mesh = cm3b
		bar3.material_override = bamboo_mat
		bar3.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		bar3.position = Vector3(29.16, float(y_bar3), -35.6)
		add_child(bar3)

	# FEHD 食環署 Textured Weathered Green Steel Dumpsters along all 3 segments
	for dspec in [
		{"pos": Vector3(2.45, 0.52, -14.8), "size": Vector3(1.05, 1.04, 1.8), "rot": 4.0},
		{"pos": Vector3(6.8, 0.52, -26.4), "size": Vector3(1.8, 1.04, 1.05), "rot": -5.0},
		{"pos": Vector3(18.5, 0.50, -21.6), "size": Vector3(1.45, 1.0, 1.0), "rot": 7.0},
		{"pos": Vector3(23.38, 0.52, -32.6), "size": Vector3(1.05, 1.04, 1.8), "rot": 3.0},
		{"pos": Vector3(28.62, 0.52, -42.4), "size": Vector3(1.05, 1.04, 1.8), "rot": -4.0},
		{"pos": Vector3(23.42, 0.50, -49.2), "size": Vector3(1.05, 1.0, 1.65), "rot": 6.0},
	]:
		var dpos: Vector3 = dspec["pos"] as Vector3
		var dsz: Vector3 = dspec["size"] as Vector3
		var drot: float = float(dspec["rot"])
		_add_box(dsz, dpos, dumpster_mat, drot)
		_add_box(Vector3(dsz.x + 0.06, 0.10, dsz.z + 0.06), dpos + Vector3(0.0, dsz.y * 0.5 + 0.05, 0.0), bracket_mat, drot)

	# Seg 3 Dai Pai Dong red & blue canvas market canopies lining both kerbs (leaving center lane clear!)
	var canopy_red := StandardMaterial3D.new()
	canopy_red.albedo_color = Color(0.76, 0.14, 0.12)
	canopy_red.roughness = 0.78
	var canopy_blue := StandardMaterial3D.new()
	canopy_blue.albedo_color = Color(0.10, 0.34, 0.72)
	canopy_blue.roughness = 0.78

	var canopies: Array[Dictionary] = [
		{"x": 23.35, "z": -30.5, "tilt": -12.0, "mat": canopy_red},
		{"x": 28.65, "z": -31.5, "tilt": 12.0, "mat": canopy_blue},
		{"x": 23.35, "z": -43.5, "tilt": -12.0, "mat": canopy_blue},
		{"x": 28.65, "z": -47.5, "tilt": 12.0, "mat": canopy_red},
	]
	for cap in canopies:
		var cx: float = float(cap["x"])
		var cz: float = float(cap["z"])
		var ctilt: float = float(cap["tilt"])
		var cmat: Material = cap["mat"] as Material
		var awning := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(1.65, 0.06, 3.8)
		awning.mesh = am
		awning.material_override = cmat
		awning.position = Vector3(cx, 3.18, cz)
		awning.rotation_degrees = Vector3(0.0, 0.0, ctilt)
		add_child(awning)
		# Thin outer support poles
		var pole_x: float = cx + (0.72 if cx < 26.0 else -0.72)
		for dz in [-1.65, 1.65]:
			_add_box(Vector3(0.06, 3.0, 0.06), Vector3(pole_x, 1.5, cz + float(dz)), bracket_mat)

	# Seg 3 Overhead string of warm glowing market bulbs (unshaded low-poly spheres, 0 OmniLights!)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.58)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.32)
	bulb_mat.emission_energy_multiplier = 3.2
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.075
	bulb_mesh.height = 0.15
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 4

	for z_str in [-29.0, -34.5, -40.0, -45.5, -51.0]:
		var zs: float = float(z_str)
		_add_box(Vector3(7.0, 0.035, 0.035), Vector3(26.0, 4.72, zs), bracket_mat)
		for bx in [23.8, 24.9, 26.0, 27.1, 28.2]:
			var bx_f: float = float(bx)
			var sag: float = (1.0 - absf(bx_f - 26.0) / 3.5) * 0.24
			var bulb := MeshInstance3D.new()
			bulb.mesh = bulb_mesh
			bulb.material_override = bulb_mat
			bulb.position = Vector3(bx_f, 4.62 - sag, zs)
			add_child(bulb)

	# Overhead cables & utility pipes across all 3 segments
	for z_pipe in [-6.5, -13.5, -19.5]:
		var zp: float = float(z_pipe)
		_add_box(Vector3(6.6, 0.07, 0.07), Vector3(0.0, 6.2 + fmod(absf(zp), 1.2), zp), bracket_mat)
	for x_pipe in [8.0, 15.0, 20.8]:
		_add_box(Vector3(0.07, 0.07, 6.6), Vector3(float(x_pipe), 6.1, -24.0), bracket_mat)
	for z_pipe3 in [-32.0, -42.0, -52.0]:
		_add_box(Vector3(7.0, 0.07, 0.07), Vector3(26.0, 6.4, float(z_pipe3)), bracket_mat)


func _spawn_hk_taxi() -> void:
	var taxi_path := "res://assets/models/hk_taxi.glb"
	var taxi_root := Node3D.new()
	taxi_root.position = Vector3(-1.82, 0.0, -8.8)
	taxi_root.rotation_degrees = Vector3(0.0, 16.0, 0.0)
	add_child(taxi_root)

	if ResourceLoader.exists(taxi_path):
		var packed := load(taxi_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			taxi_root.add_child(inst)
			var aabb := _compute_aabb(inst)
			if aabb.size.y > 0.01:
				var s := 1.48 / aabb.size.y
				inst.scale = Vector3.ONE * s
				inst.position.y = -aabb.position.y * s
	else:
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

	_taxi_hazard_light = OmniLight3D.new()
	_taxi_hazard_light.light_color = Color(1.0, 0.56, 0.08)
	_taxi_hazard_light.light_energy = 1.6
	_taxi_hazard_light.omni_range = 4.5
	_taxi_hazard_light.position = Vector3(0.4, 0.72, 1.8)
	taxi_root.add_child(_taxi_hazard_light)


func _build_interactive_lpg_tank() -> void:
	lpg_root = Node3D.new()
	lpg_root.position = Vector3(1.55, 0.0, -14.2)
	add_child(lpg_root)

	var tank_mat := StandardMaterial3D.new()
	tank_mat.albedo_color = Color(0.86, 0.12, 0.10)
	tank_mat.metallic = 0.55
	tank_mat.roughness = 0.32

	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.26
	cm.bottom_radius = 0.26
	cm.height = 0.85
	body.mesh = cm
	body.material_override = tank_mat
	body.position = Vector3(0.0, 0.44, 0.0)
	lpg_root.add_child(body)

	var collar := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 0.16
	c2.bottom_radius = 0.18
	c2.height = 0.16
	collar.mesh = c2
	collar.material_override = tank_mat
	collar.position = Vector3(0.0, 0.92, 0.0)
	lpg_root.add_child(collar)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.30
	tm.outer_radius = 0.35
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.75, 0.1)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.65, 0.08)
	rmat.emission_energy_multiplier = 2.0
	ring.mesh = tm
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.55, 0.0)
	lpg_root.add_child(ring)

	lpg_light = OmniLight3D.new()
	lpg_light.light_color = Color(1.0, 0.52, 0.08)
	lpg_light.light_energy = 1.6
	lpg_light.omni_range = 4.2
	lpg_light.position = Vector3(0.0, 0.75, 0.25)
	lpg_root.add_child(lpg_light)


func _build_hostage_prop() -> void:
	hostage_root = Node3D.new()
	hostage_root.position = Vector3(16.2, 0.0, -25.8)
	hostage_root.visible = false
	add_child(hostage_root)

	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.18, 0.52, 0.85)
	coat_mat.roughness = 0.65

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.88, 0.72, 0.58)
	skin_mat.roughness = 0.55

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.22
	tm.height = 0.82
	torso.mesh = tm
	torso.material_override = coat_mat
	torso.position = Vector3(0.0, 0.48, 0.0)
	hostage_root.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.16
	head.mesh = hm
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.02, 0.0)
	hostage_root.add_child(head)

	var beacon := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.24
	bm.outer_radius = 0.28
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(0.15, 0.95, 1.0)
	bmat.emission_enabled = true
	bmat.emission = Color(0.15, 0.95, 1.0)
	bmat.emission_energy_multiplier = 2.2
	beacon.mesh = bm
	beacon.material_override = bmat
	beacon.position = Vector3(0.0, 1.48, 0.0)
	hostage_root.add_child(beacon)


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
