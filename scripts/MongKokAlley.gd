extends Node3D
class_name MongKokAlley

## 5-Beat 3D Mong Kok Rainy Neon Narrow Alley (Mobile 60 FPS optimized):
## - Fixed crisp glowing Cantonese Neon Signs (EMISSION_OP_MULTIPLY so letters never wash out!)
## - Wet reflective puddle asphalt with 5 balanced colored OmniLights (zero iPhone GPU lag)
## - Interactive Explosive HK Red LPG Gas Tank ("BOOM") in Beat 2
## - Crouching Hostage Citizen prop in Beat 4
## - Crashed HK Red Taxi with subtle headlights & blinking hazard lights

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
	_build_alley_architecture()
	_build_neon_signs()
	_build_alley_props()
	_spawn_hk_taxi()
	_build_interactive_lpg_tank()
	_build_hostage_prop()


func reset_interactive_props() -> void:
	lpg_exploded = false
	if lpg_root:
		lpg_root.visible = true
	if lpg_light:
		lpg_light.light_energy = 1.6
	if hostage_root:
		hostage_root.visible = false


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

	# Dramatic 3D fireball + fiery debris burst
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
		var on_factor := 0.22 if pulse > 0.72 else 1.0
		_flicker_light.light_energy = 3.2 * on_factor
		if _flicker_mesh and _flicker_mesh.material_override is StandardMaterial3D:
			var mat := _flicker_mesh.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.65 * on_factor

	# Blinking HK Red Taxi hazard light
	if _taxi_hazard_light:
		var hazard_on := fmod(_time, 0.95) < 0.42
		_taxi_hazard_light.light_energy = 1.6 if hazard_on else 0.05

	# Pulsing LPG tank amber warning glow
	if lpg_light and not lpg_exploded:
		lpg_light.light_energy = 1.2 + 0.8 * (0.5 + 0.5 * sin(_time * 7.5))

	# Explosion flash decay
	if _explosion_energy > 0.02:
		_explosion_energy = lerpf(_explosion_energy, 0.0, minf(1.0, delta * 5.5))
		if _explosion_light:
			_explosion_light.light_energy = _explosion_energy
	elif _explosion_light:
		_explosion_light.light_energy = 0.0

	# Periodic Hong Kong thunderstorm lightning flash
	_next_lightning -= delta
	if _next_lightning <= 0.0:
		_lightning_energy = 2.6
		_next_lightning = randf_range(10.0, 16.0)
		lightning_struck.emit()

	if _lightning_energy > 0.01:
		_lightning_energy = lerpf(_lightning_energy, 0.0, minf(1.0, delta * 8.5))
		if _lightning_light:
			_lightning_light.light_energy = 0.24 + _lightning_energy
	elif _lightning_light:
		_lightning_light.light_energy = 0.24


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.015, 0.02, 0.038)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.14, 0.17, 0.27)
	_env.ambient_light_energy = 0.42

	# Atmospheric rainy night fog
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.05, 0.042, 0.085)
	_env.fog_light_energy = 0.85
	_env.fog_density = 0.036
	_env.fog_sky_affect = 0.35

	# Balanced ACES tonemap + subtle crisp neon glow (keeps Cantonese characters sharp!)
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.52
	_env.glow_strength = 0.92
	_env.glow_bloom = 0.14
	_env.glow_hdr_threshold = 1.15

	we.environment = _env
	add_child(we)

	_lightning_light = DirectionalLight3D.new()
	_lightning_light.light_color = Color(0.68, 0.80, 1.0)
	_lightning_light.light_energy = 0.24
	_lightning_light.rotation_degrees = Vector3(-62, -28, 0)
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


func _make_wet_ground_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _load_tex("res://assets/textures/wet_asphalt_albedo.png")
	mat.roughness_texture = _load_tex("res://assets/textures/wet_asphalt_roughness.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/wet_asphalt_normal.png")
	mat.normal_scale = 0.8
	mat.metallic = 0.26
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.uv1_scale = uv_scale
	return mat


func _make_wall_material(uv_scale: Vector3, tint: Color = Color(0.85, 0.88, 0.95)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _load_tex("res://assets/textures/hk_wall_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/hk_wall_normal.png")
	mat.normal_scale = 1.0
	mat.roughness = 0.6
	mat.metallic = 0.08
	mat.uv1_scale = uv_scale
	return mat


func _make_shutter_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _load_tex("res://assets/textures/shutter_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = _load_tex("res://assets/textures/shutter_normal.png")
	mat.normal_scale = 1.1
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
	# Segment 1 floor
	var f1 := MeshInstance3D.new()
	var pm1 := PlaneMesh.new()
	pm1.size = Vector2(6.8, 33.6)
	f1.mesh = pm1
	f1.material_override = _make_wet_ground_material(Vector3(2.2, 10.5, 1.0))
	f1.position = Vector3(0.0, 0.0, -10.8)
	add_child(f1)

	# Segment 2 floor (after 90° right turn)
	var f2 := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(24.0, 7.2)
	f2.mesh = pm2
	f2.material_override = _make_wet_ground_material(Vector3(7.5, 2.2, 1.0))
	f2.position = Vector3(15.4, 0.0, -24.0)
	add_child(f2)

	# Raised wet concrete kerbs
	var kerb_mat := StandardMaterial3D.new()
	kerb_mat.albedo_color = Color(0.16, 0.17, 0.2)
	kerb_mat.roughness = 0.32
	kerb_mat.metallic = 0.15
	_add_box(Vector3(0.45, 0.16, 33.0), Vector3(-3.1, 0.08, -10.5), kerb_mat)
	_add_box(Vector3(0.45, 0.16, 26.5), Vector3(3.1, 0.08, -7.25), kerb_mat)
	_add_box(Vector3(23.5, 0.16, 0.45), Vector3(15.0, 0.08, -27.2), kerb_mat)
	_add_box(Vector3(23.5, 0.16, 0.45), Vector3(15.0, 0.08, -20.8), kerb_mat)

	# Tong Lau Tenement Walls
	var wall_h := 14.0
	_add_box(Vector3(0.6, wall_h, 34.0), Vector3(-3.6, wall_h * 0.5, -10.9),
		_make_wall_material(Vector3(8.5, 3.2, 1.0), Color(0.82, 0.85, 0.92)))
	_add_box(Vector3(0.6, wall_h, 26.5), Vector3(3.6, wall_h * 0.5, -7.25),
		_make_wall_material(Vector3(6.6, 3.2, 1.0), Color(0.86, 0.84, 0.88)))
	_add_box(Vector3(7.8, wall_h, 0.6), Vector3(0.0, wall_h * 0.5, 6.2),
		_make_wall_material(Vector3(2.0, 3.2, 1.0)))
	_add_box(Vector3(31.2, wall_h, 0.6), Vector3(11.95, wall_h * 0.5, -27.7),
		_make_wall_material(Vector3(7.8, 3.2, 1.0), Color(0.80, 0.85, 0.92)))
	_add_box(Vector3(24.0, wall_h, 0.6), Vector3(15.6, wall_h * 0.5, -20.5),
		_make_wall_material(Vector3(6.0, 3.2, 1.0), Color(0.88, 0.83, 0.86)))
	_add_box(Vector3(0.6, wall_h, 7.8), Vector3(27.4, wall_h * 0.5, -24.1),
		_make_wall_material(Vector3(2.0, 3.2, 1.0), Color(0.75, 0.78, 0.82)))

	# Corrugated metal shop shutters
	var shut_mat := _make_shutter_material(Vector3(1.5, 1.0, 1.0))
	for z_pos in [-2.5, -8.5, -14.5, -20.0]:
		_add_box(Vector3(0.14, 3.1, 3.8), Vector3(-3.26, 1.55, z_pos), shut_mat)
	for z_pos in [-3.5, -11.5, -17.5]:
		_add_box(Vector3(0.14, 3.1, 3.8), Vector3(3.26, 1.55, z_pos), shut_mat)
	for x_pos in [8.0, 14.5, 21.0]:
		_add_box(Vector3(3.8, 3.1, 0.14), Vector3(x_pos, 1.55, -27.36), shut_mat)
		_add_box(Vector3(3.8, 3.1, 0.14), Vector3(x_pos, 1.55, -20.84), shut_mat)
	_add_box(Vector3(0.18, 3.8, 5.4), Vector3(27.05, 1.9, -24.1), _make_shutter_material(Vector3(2.2, 1.3, 1.0)))


func _add_neon_sign(tex_path: String, pos: Vector3, size: Vector2, rot_y_deg: float, light_col: Color, light_energy: float, light_range: float, make_flicker: bool = false, add_light: bool = true) -> void:
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.06, 0.07, 0.10)
	frame_mat.metallic = 0.7
	frame_mat.roughness = 0.35

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(holder)

	var box_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x + 0.12, size.y + 0.12, 0.16)
	box_mi.mesh = bm
	box_mi.material_override = frame_mat
	holder.add_child(box_mi)

	# CRITICAL FIX: Use EMISSION_OP_MULTIPLY so dark sign backing stays dark
	# and ONLY the glowing Cantonese characters shine crisply without washing out white!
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
		light.omni_attenuation = 1.45
		light.position = Vector3(0.0, -0.35, 0.55)
		holder.add_child(light)
		if make_flicker:
			_flicker_light = light


func _build_neon_signs() -> void:
	# 7 iconic Cantonese neon signs with 5 well-spaced OmniLights for 60 FPS on iPhone!
	_add_neon_sign("res://assets/textures/neon_pawn.png",
		Vector3(-2.1, 4.4, -5.8), Vector2(1.35, 2.7), 0.0,
		Color(1.0, 0.22, 0.30), 3.4, 11.5, false, true)
	_add_neon_sign("res://assets/textures/neon_cafe.png",
		Vector3(2.1, 4.0, -11.5), Vector2(1.25, 2.5), 0.0,
		Color(0.08, 0.88, 1.0), 3.6, 12.0, false, true)
	_add_neon_sign("res://assets/textures/neon_mahjong.png",
		Vector3(-2.05, 4.9, -17.8), Vector2(1.35, 2.7), 0.0,
		Color(0.2, 1.0, 0.52), 2.8, 10.0, false, false)

	# 90-degree corner hero flickering pink neon ("桑拿夜市")
	_add_neon_sign("res://assets/textures/neon_sauna.png",
		Vector3(-0.2, 4.2, -26.8), Vector2(1.45, 2.9), 0.0,
		Color(1.0, 0.14, 0.68), 3.4, 13.0, true, true)

	# Segment 2 side alley neon signs
	_add_neon_sign("res://assets/textures/neon_club.png",
		Vector3(10.2, 4.5, -21.9), Vector2(1.35, 2.7), -90.0,
		Color(0.82, 0.28, 1.0), 3.4, 12.0, false, true)
	_add_neon_sign("res://assets/textures/neon_cafe.png",
		Vector3(17.5, 4.4, -26.1), Vector2(1.25, 2.5), -90.0,
		Color(0.05, 0.85, 1.0), 3.0, 10.0, false, false)

	# Dead-end Quarantine Warning Banner ("封鎖疫區")
	_add_neon_sign("res://assets/textures/neon_danger.png",
		Vector3(26.7, 4.6, -24.1), Vector2(4.2, 1.5), -90.0,
		Color(1.0, 0.16, 0.14), 4.0, 13.5, false, true)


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

	for z_ac in [-4.0, -9.5, -16.0, -21.5]:
		_add_box(Vector3(0.65, 0.52, 0.85), Vector3(-2.98, 3.65, z_ac), ac_mat)
		_add_box(Vector3(0.65, 0.52, 0.85), Vector3(2.98, 4.05, z_ac + 1.4), ac_mat)
	for x_ac in [6.8, 13.5, 20.0]:
		_add_box(Vector3(0.85, 0.52, 0.65), Vector3(x_ac, 3.8, -27.05), ac_mat)
		_add_box(Vector3(0.85, 0.52, 0.65), Vector3(x_ac + 1.2, 3.6, -21.15), ac_mat)

	# Bamboo scaffolding at the corner building
	for i in range(5):
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.05
		cm.height = 8.8
		pole.mesh = cm
		pole.material_override = bamboo_mat
		pole.position = Vector3(-3.0, 4.4, -20.8 - i * 1.15)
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
		bar.position = Vector3(-2.92, y_bar, -23.1)
		add_child(bar)

	# Dumpsters & cover
	_add_box(Vector3(1.15, 1.15, 1.9), Vector3(2.45, 0.58, -14.8), dumpster_mat, 4.0)
	_add_box(Vector3(1.85, 1.15, 1.15), Vector3(6.8, 0.58, -26.4), dumpster_mat, -6.0)
	_add_box(Vector3(1.5, 1.05, 1.1), Vector3(18.5, 0.53, -21.7), dumpster_mat, 8.0)

	# Overhead cables & utility pipes
	for z_pipe in [-6.5, -13.5, -19.5]:
		_add_box(Vector3(6.8, 0.08, 0.08), Vector3(0.0, 6.2 + fmod(abs(z_pipe), 1.3), z_pipe), pipe_mat)
	for x_pipe in [8.0, 15.0, 21.5]:
		_add_box(Vector3(0.08, 0.08, 6.8), Vector3(x_pipe, 6.1, -24.1), pipe_mat)


func _spawn_hk_taxi() -> void:
	var taxi_path := "res://assets/models/hk_taxi.glb"
	var taxi_root := Node3D.new()
	taxi_root.position = Vector3(-1.75, 0.0, -8.8)
	taxi_root.rotation_degrees = Vector3(0.0, 18.0, 0.0)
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

	# Single subtle blinking amber hazard light (clean look, low GPU cost)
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

	# Glowing warning ring around LPG tank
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
	hostage_root.position = Vector3(13.2, 0.0, -25.8)
	hostage_root.visible = false
	add_child(hostage_root)

	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.18, 0.52, 0.85)
	coat_mat.roughness = 0.65

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.88, 0.72, 0.58)
	skin_mat.roughness = 0.55

	# Crouching HK citizen silhouette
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

	# Cyan SOS rescue beacon ring above citizen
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
