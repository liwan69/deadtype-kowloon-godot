extends Node3D
class_name RailCameraRig

## First-person House-of-the-Dead rail-shooter camera rig:
## - Smooth Curve3D path through the Mong Kok narrow alley + automatic 90° corner turn
## - Subtle walking head-bob & smooth target-tracking framing
## - Mounted tactical flashlight + 3D falling rain emitter
## - Detailed first-person 3D pistol with slide recoil, real OmniLight3D muzzle flash,
##   and glowing 3D bullet tracers!

var path: Path3D
var follow: PathFollow3D
var camera: Camera3D
var flashlight: SpotLight3D
var rain_particles: CPUParticles3D

var pistol_pivot: Node3D
var pistol_slide: MeshInstance3D
var muzzle_point: Node3D
var muzzle_flash_mesh: MeshInstance3D
var muzzle_light: OmniLight3D

var _total_length: float = 1.0
var _target_progress: float = 0.0
var _move_speed: float = 2.9
var _is_moving: bool = false
var _bob_time: float = 0.0

var _has_focus: bool = false
var _focus_world_pos: Vector3 = Vector3.ZERO
var _current_look_pos: Vector3 = Vector3(0.0, 1.45, -10.0)

const MAX_SHELL_CASINGS: int = 6
const SHELL_CASING_LIFETIME: float = 0.45

var _recoil_amount: float = 0.0
var _muzzle_timer: float = 0.0
var _muzzle_duration: float = 0.065
var _muzzle_base_energy: float = 7.8
var _muzzle_base_scale: float = 1.0
var _shake_amount: float = 0.0
var _tracers: Array[Dictionary] = []
var _shell_casings: Array[Dictionary] = []
var _pistol_casing_mesh: CylinderMesh
var _shotgun_hull_mesh: CylinderMesh


func _ready() -> void:
	_build_rail_path()
	_build_camera_and_lights()
	_build_rain_emitter()
	_build_first_person_pistol()
	reset_to_start()


func _build_rail_path() -> void:
	path = Path3D.new()
	var curve := Curve3D.new()
	curve.bake_interval = 0.25

	# Segment 1: Walking north down the narrow neon Mong Kok alley
	curve.add_point(Vector3(0.0, 1.62, 2.4), Vector3.ZERO, Vector3(0.0, 0.0, -2.5))
	curve.add_point(Vector3(0.25, 1.62, -6.5), Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, -3.0))
	# Passing the crashed HK Red Taxi & 金龍冰室 hero storefront
	curve.add_point(Vector3(0.50, 1.62, -15.0), Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -2.8))
	# Sweeping smoothly around the 90-degree RIGHT corner into Segment 2!
	curve.add_point(Vector3(0.10, 1.62, -21.8), Vector3(0.0, 0.0, 2.2), Vector3(0.0, 0.0, -1.9))
	curve.add_point(Vector3(3.5, 1.62, -24.1), Vector3(-2.0, 0.0, 0.0), Vector3(2.8, 0.0, 0.0))
	# Segment 2: Pushing east through the side alley toward 旺角大排檔
	curve.add_point(Vector3(12.5, 1.62, -24.1), Vector3(-3.0, 0.0, 0.0), Vector3(3.0, 0.0, 0.0))
	# Sweeping smoothly around the 90-degree LEFT corner into Segment 3 (九龍街市暴雨廣場)!
	curve.add_point(Vector3(22.6, 1.62, -24.1), Vector3(-2.6, 0.0, 0.0), Vector3(2.0, 0.0, 0.0))
	curve.add_point(Vector3(26.0, 1.62, -27.6), Vector3(0.0, 0.0, 2.0), Vector3(0.0, 0.0, -2.8))
	# Segment 3: Pushing north into the Kowloon Wet Market Quarantine Courtyard!
	curve.add_point(Vector3(26.0, 1.62, -37.2), Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -3.0))
	curve.add_point(Vector3(26.0, 1.62, -46.5), Vector3(0.0, 0.0, 2.5), Vector3.ZERO)

	path.curve = curve
	add_child(path)
	_total_length = curve.get_baked_length()

	follow = PathFollow3D.new()
	follow.loop = false
	follow.rotation_mode = PathFollow3D.ROTATION_NONE
	path.add_child(follow)


func _build_camera_and_lights() -> void:
	camera = Camera3D.new()
	camera.fov = 66.0
	camera.near = 0.05
	camera.far = 90.0
	camera.current = true
	follow.add_child(camera)

	# Player tactical flashlight piercing the rainy dark alley
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(0.95, 0.97, 1.0)
	flashlight.light_energy = 5.2
	flashlight.spot_range = 24.0
	flashlight.spot_angle = 38.0
	flashlight.spot_attenuation = 1.2
	flashlight.position = Vector3(-0.18, -0.12, -0.15)
	camera.add_child(flashlight)


func _build_rain_emitter() -> void:
	rain_particles = CPUParticles3D.new()
	rain_particles.amount = 110
	rain_particles.lifetime = 0.78
	rain_particles.preprocess = 0.5
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(5.5, 0.5, 7.5)
	rain_particles.direction = Vector3(-0.08, -1.0, 0.04)
	rain_particles.spread = 4.0
	rain_particles.gravity = Vector3(0.0, -14.0, 0.0)
	rain_particles.initial_velocity_min = 12.0
	rain_particles.initial_velocity_max = 16.0

	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.012, 0.42, 0.012)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.75, 0.88, 1.0, 0.36)
	drop_mesh.material = drop_mat
	rain_particles.mesh = drop_mesh

	rain_particles.position = Vector3(0.0, 4.6, -4.5)
	camera.add_child(rain_particles)


func _build_first_person_pistol() -> void:
	pistol_pivot = Node3D.new()
	pistol_pivot.position = Vector3(0.24, -0.22, -0.44)
	camera.add_child(pistol_pivot)

	var metal_dark := StandardMaterial3D.new()
	metal_dark.albedo_color = Color(0.11, 0.12, 0.15)
	metal_dark.metallic = 0.82
	metal_dark.roughness = 0.28

	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.06, 0.06, 0.07)
	grip_mat.roughness = 0.85

	var tritium_mat := StandardMaterial3D.new()
	tritium_mat.albedo_color = Color(0.2, 1.0, 0.5)
	tritium_mat.emission_enabled = true
	tritium_mat.emission = Color(0.2, 1.0, 0.55)
	tritium_mat.emission_energy_multiplier = 3.2

	# Lower frame
	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.042, 0.036, 0.23)
	frame.mesh = fm
	frame.material_override = metal_dark
	frame.position = Vector3(0.0, 0.0, -0.02)
	pistol_pivot.add_child(frame)

	# Blowback slide (animates backward on shot!)
	pistol_slide = MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.044, 0.042, 0.24)
	pistol_slide.mesh = sm
	pistol_slide.material_override = metal_dark
	pistol_slide.position = Vector3(0.0, 0.032, -0.025)
	pistol_pivot.add_child(pistol_slide)

	# Glowing tritium rear sights
	for sx in [-0.013, 0.013]:
		var dot := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.006, 0.006, 0.006)
		dot.mesh = dm
		dot.material_override = tritium_mat
		dot.position = Vector3(sx, 0.056, 0.088)
		pistol_slide.add_child(dot)

	# Barrel tip
	var barrel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.012
	bm.bottom_radius = 0.012
	bm.height = 0.08
	barrel.mesh = bm
	barrel.material_override = metal_dark
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	barrel.position = Vector3(0.0, 0.03, -0.15)
	pistol_pivot.add_child(barrel)

	# Angled grip
	var grip := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.038, 0.13, 0.056)
	grip.mesh = gm
	grip.material_override = grip_mat
	grip.position = Vector3(0.0, -0.068, 0.068)
	grip.rotation_degrees = Vector3(16.0, 0.0, 0.0)
	pistol_pivot.add_child(grip)

	# Muzzle anchor + starburst flash + real OmniLight3D illuminating wet alley!
	muzzle_point = Node3D.new()
	muzzle_point.position = Vector3(0.0, 0.032, -0.21)
	pistol_pivot.add_child(muzzle_point)

	muzzle_flash_mesh = MeshInstance3D.new()
	var flash_m := SphereMesh.new()
	flash_m.radius = 0.07
	flash_m.height = 0.22
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1.0, 0.85, 0.35)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.65, 0.18)
	flash_mat.emission_energy_multiplier = 6.0
	muzzle_flash_mesh.mesh = flash_m
	muzzle_flash_mesh.material_override = flash_mat
	muzzle_flash_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	muzzle_flash_mesh.visible = false
	muzzle_point.add_child(muzzle_flash_mesh)

	# Lightweight cross-starburst muzzle spark fins (zero extra lights/particles)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.94, 0.62)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.78, 0.28)
	spark_mat.emission_energy_multiplier = 7.5
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.24, 0.016, 0.022)
	for angle_y in [45.0, -45.0]:
		var fin := MeshInstance3D.new()
		fin.mesh = spark_mesh
		fin.material_override = spark_mat
		fin.rotation_degrees = Vector3(0.0, float(angle_y), 0.0)
		muzzle_flash_mesh.add_child(fin)

	# Pre-cache low-poly CylinderMeshes for fast mobile shell ejection
	_pistol_casing_mesh = CylinderMesh.new()
	_pistol_casing_mesh.top_radius = 0.0055
	_pistol_casing_mesh.bottom_radius = 0.0055
	_pistol_casing_mesh.height = 0.024
	_pistol_casing_mesh.radial_segments = 8
	_pistol_casing_mesh.rings = 1

	_shotgun_hull_mesh = CylinderMesh.new()
	_shotgun_hull_mesh.top_radius = 0.010
	_shotgun_hull_mesh.bottom_radius = 0.010
	_shotgun_hull_mesh.height = 0.052
	_shotgun_hull_mesh.radial_segments = 8
	_shotgun_hull_mesh.rings = 1

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.68, 0.24)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 13.0
	muzzle_light.omni_attenuation = 1.4
	muzzle_point.add_child(muzzle_light)


func reset_to_start() -> void:
	follow.progress = 0.0
	_target_progress = 0.0
	_is_moving = false
	_has_focus = false
	_recoil_amount = 0.0
	_shake_amount = 0.0
	_muzzle_timer = 0.0
	muzzle_light.light_energy = 0.0
	muzzle_flash_mesh.visible = false
	for c in _shell_casings:
		var node: Node = c.get("node", null) as Node
		if is_instance_valid(node):
			node.queue_free()
	_shell_casings.clear()
	_current_look_pos = path.curve.sample_baked(minf(4.0, _total_length))
	_update_camera_look(1.0)


func advance_to_ratio(ratio: float, speed: float = 2.9) -> void:
	_target_progress = clampf(ratio, 0.0, 1.0) * _total_length
	_move_speed = speed
	_is_moving = true


func is_moving() -> bool:
	return _is_moving


func get_progress_ratio() -> float:
	return follow.progress / maxf(0.01, _total_length)


func get_player_world_position() -> Vector3:
	return follow.global_position


func set_focus_target(world_pos: Vector3) -> void:
	_has_focus = true
	_focus_world_pos = world_pos


func clear_focus_target() -> void:
	_has_focus = false


func add_shake(strength: float) -> void:
	_shake_amount = minf(1.0, _shake_amount + strength)


func fire_at(target_world_pos: Vector3) -> void:
	_recoil_amount = 1.0
	_muzzle_duration = 0.065
	_muzzle_timer = _muzzle_duration
	_muzzle_base_energy = 7.8
	muzzle_flash_mesh.visible = true
	muzzle_flash_mesh.rotation_degrees.z = randf_range(0.0, 360.0)
	var s := randf_range(0.85, 1.3)
	_muzzle_base_scale = s
	muzzle_flash_mesh.scale = Vector3(s, s, s)
	muzzle_light.light_energy = _muzzle_base_energy
	add_shake(0.16)
	_spawn_tracer(muzzle_point.global_position, target_world_pos)
	_spawn_shell_casing(false)


func fire_shotgun_blast(center_target: Vector3) -> void:
	_recoil_amount = 1.85
	_muzzle_duration = 0.12
	_muzzle_timer = _muzzle_duration
	_muzzle_base_energy = 14.0
	_muzzle_base_scale = 2.4
	muzzle_flash_mesh.visible = true
	muzzle_flash_mesh.rotation_degrees.z = randf_range(0.0, 360.0)
	muzzle_flash_mesh.scale = Vector3(_muzzle_base_scale, _muzzle_base_scale, _muzzle_base_scale)
	muzzle_light.light_energy = _muzzle_base_energy
	add_shake(0.75)
	for i in range(6):
		var spread := Vector3(randf_range(-0.65, 0.65), randf_range(-0.42, 0.42), randf_range(-0.35, 0.35))
		_spawn_tracer(muzzle_point.global_position, center_target + spread)
	_spawn_shell_casing(true)


func _spawn_shell_casing(is_shotgun: bool) -> void:
	while _shell_casings.size() >= MAX_SHELL_CASINGS:
		var oldest: Dictionary = _shell_casings.pop_front()
		var old_node: Node = oldest.get("node", null) as Node
		if is_instance_valid(old_node):
			old_node.queue_free()

	var casing := MeshInstance3D.new()
	casing.mesh = _shotgun_hull_mesh if is_shotgun else _pistol_casing_mesh

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if is_shotgun:
		mat.albedo_color = Color(0.88, 0.12, 0.10, 1.0)
		mat.metallic = 0.30
		mat.roughness = 0.30
		mat.emission_enabled = true
		mat.emission = Color(0.82, 0.10, 0.08)
		mat.emission_energy_multiplier = 0.55
	else:
		mat.albedo_color = Color(0.94, 0.74, 0.28, 1.0)
		mat.metallic = 0.88
		mat.roughness = 0.22
		mat.emission_enabled = true
		mat.emission = Color(0.88, 0.62, 0.18)
		mat.emission_energy_multiplier = 0.45
	casing.material_override = mat

	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(casing)

	casing.global_position = pistol_pivot.to_global(Vector3(0.032, 0.048, -0.01))
	casing.global_basis = camera.global_basis

	var cam_basis: Basis = camera.global_basis
	var right_dir: Vector3 = cam_basis.x
	var up_dir: Vector3 = cam_basis.y
	var forward_dir: Vector3 = -cam_basis.z
	var vel: Vector3
	if is_shotgun:
		vel = right_dir * randf_range(1.25, 1.75) + up_dir * randf_range(1.15, 1.65) - forward_dir * randf_range(0.18, 0.48)
	else:
		vel = right_dir * randf_range(1.05, 1.55) + up_dir * randf_range(0.95, 1.45) - forward_dir * randf_range(0.12, 0.38)

	var spin := Vector3(
		randf_range(14.0, 24.0),
		randf_range(10.0, 20.0),
		randf_range(-24.0, -14.0)
	)
	_shell_casings.append({
		"node": casing,
		"mat": mat,
		"vel": vel,
		"spin": spin,
		"ttl": SHELL_CASING_LIFETIME,
	})


func _spawn_tracer(start_pos: Vector3, end_pos: Vector3) -> void:
	var diff := end_pos - start_pos
	var dist := diff.length()
	if dist < 0.2:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.011
	cm.bottom_radius = 0.011
	cm.height = dist
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.88, 0.45, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.25)
	mat.emission_energy_multiplier = 4.5
	mi.mesh = cm
	mi.material_override = mat
	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(mi)

	var mid := (start_pos + end_pos) * 0.5
	mi.global_position = mid
	var dir := diff.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.look_at(end_pos, up)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	_tracers.append({"node": mi, "mat": mat, "ttl": 0.075})


func _process(delta: float) -> void:
	# 1. Advance rail along Curve3D with smooth deceleration
	if _is_moving:
		var remain := _target_progress - follow.progress
		if absf(remain) <= 0.04:
			follow.progress = _target_progress
			_is_moving = false
		else:
			var step := minf(absf(remain), _move_speed * delta)
			follow.progress += signf(remain) * step
			_bob_time += delta * 7.8

	# 2. Organic walking head-bob + camera shake
	var bob_y := sin(_bob_time) * (0.045 if _is_moving else 0.01)
	var bob_x := cos(_bob_time * 0.5) * (0.025 if _is_moving else 0.005)
	if not _is_moving:
		_bob_time += delta * 1.8

	var shake_offset := Vector3.ZERO
	if _shake_amount > 0.001:
		shake_offset = Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			0.0
		) * _shake_amount * 0.09
		_shake_amount = lerpf(_shake_amount, 0.0, minf(1.0, delta * 14.0))

	camera.position = Vector3(bob_x, bob_y, 0.0) + shake_offset
	_update_camera_look(delta)

	# 3. Portrait-aware FOV + Pistol recoil & blowback slide recovery
	var vp := get_viewport().get_visible_rect().size
	var is_portrait := vp.y > vp.x
	camera.fov = 74.0 if is_portrait else 65.0
	var gun_base_x := 0.13 if is_portrait else 0.24
	var gun_base_y := -0.14 if is_portrait else -0.22

	if _recoil_amount > 0.001:
		_recoil_amount = lerpf(_recoil_amount, 0.0, minf(1.0, delta * 18.0))
	pistol_pivot.position = Vector3(
		gun_base_x + bob_x * 0.35,
		gun_base_y + bob_y * 0.35 + _recoil_amount * 0.032,
		-0.42 + _recoil_amount * 0.065
	)
	pistol_pivot.rotation_degrees = Vector3(_recoil_amount * 15.0, -3.5, _recoil_amount * -4.0)
	pistol_slide.position.z = -0.025 + _recoil_amount * 0.055

	# 4. Muzzle flash & starburst decay
	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		var muzzle_ratio: float = clampf(_muzzle_timer / maxf(0.01, _muzzle_duration), 0.0, 1.0)
		muzzle_light.light_energy = muzzle_ratio * _muzzle_base_energy
		var flash_s: float = _muzzle_base_scale * lerpf(0.45, 1.0, muzzle_ratio)
		muzzle_flash_mesh.scale = Vector3(flash_s, flash_s, flash_s)
		if _muzzle_timer <= 0.0:
			muzzle_flash_mesh.visible = false
			muzzle_light.light_energy = 0.0

	# 5. Bullet tracers decay
	var i := _tracers.size() - 1
	while i >= 0:
		var t := _tracers[i]
		t["ttl"] -= delta
		if t["ttl"] <= 0.0:
			if is_instance_valid(t["node"]):
				t["node"].queue_free()
			_tracers.remove_at(i)
		else:
			var a := clampf(t["ttl"] / 0.075, 0.0, 1.0)
			(t["mat"] as StandardMaterial3D).albedo_color.a = a
		i -= 1

	# 6. Spinning ejected shell casings decay (capped at MAX_SHELL_CASINGS = 6)
	var c_idx: int = _shell_casings.size() - 1
	while c_idx >= 0:
		var c: Dictionary = _shell_casings[c_idx]
		var ttl: float = float(c["ttl"]) - delta
		c["ttl"] = ttl
		var node: MeshInstance3D = c["node"] as MeshInstance3D
		if ttl <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_shell_casings.remove_at(c_idx)
		else:
			var vel: Vector3 = c["vel"] as Vector3
			vel.y -= 9.8 * delta
			c["vel"] = vel
			node.global_position += vel * delta
			var spin: Vector3 = c["spin"] as Vector3
			node.rotate_x(spin.x * delta)
			node.rotate_y(spin.y * delta)
			node.rotate_z(spin.z * delta)
			var fade_t: float = clampf(ttl / 0.16, 0.0, 1.0)
			(c["mat"] as StandardMaterial3D).albedo_color.a = fade_t
		c_idx -= 1


func _update_camera_look(delta: float) -> void:
	# Look ahead along the spline so approaching the 90° corner smoothly turns camera!
	var look_ahead_dist := minf(_total_length, follow.progress + 4.2)
	var rail_look := path.curve.sample_baked(look_ahead_dist)
	rail_look.y = 1.48
	# At the final Segment 3 dead-end beat, look north down the Wet Market Courtyard toward Z = -56.0
	if follow.progress > _total_length - 2.0:
		rail_look = Vector3(26.0, 1.45, -56.0)

	var desired_look := rail_look
	if _has_focus:
		# Blend smoothly toward the locked zombie while preserving corner sense
		desired_look = rail_look.lerp(_focus_world_pos, 0.72)

	var lerp_speed := 5.2 if _has_focus else 3.6
	_current_look_pos = _current_look_pos.lerp(desired_look, minf(1.0, delta * lerp_speed))

	if camera.global_position.distance_to(_current_look_pos) > 0.1:
		camera.look_at(_current_look_pos, Vector3.UP)
