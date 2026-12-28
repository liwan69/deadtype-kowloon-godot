extends Node3D
class_name Projectile3D

## Spinning 3D Butcher Cleaver thrown by Butcher & Alpha Boss zombies!
## Type its short word (e.g. CUT / CHOP / DUCK) mid-air to shoot it down in a shower of sparks!

signal intercepted(proj: Projectile3D)
signal hit_player(proj: Projectile3D)

var word: String = "CUT"
var word_hint: String = ""
var typed_count: int = 0
var is_done: bool = false
var is_locked: bool = false

var _start_pos: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _duration: float = 3.8
var _spin_node: Node3D
var _ring: MeshInstance3D


func setup(p_start: Vector3, p_target: Vector3, p_word: String, p_hint: String = "", p_duration: float = 3.8) -> void:
	_start_pos = p_start
	_target_pos = p_target
	word = p_word.to_upper()
	word_hint = p_hint
	typed_count = 0
	_duration = p_duration
	global_position = p_start


func _ready() -> void:
	add_to_group("slice_cleanup")
	_spin_node = Node3D.new()
	add_child(_spin_node)
	_build_cleaver_mesh()


func _build_cleaver_mesh() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.82, 0.86, 0.92)
	steel.metallic = 0.92
	steel.roughness = 0.18
	steel.emission_enabled = true
	steel.emission = Color(1.0, 0.35, 0.25)
	steel.emission_energy_multiplier = 0.45

	var edge := StandardMaterial3D.new()
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.albedo_color = Color(1.0, 0.92, 0.85)
	edge.emission_enabled = true
	edge.emission = Color(1.0, 0.25, 0.20)
	edge.emission_energy_multiplier = 2.4

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.16, 0.08)
	wood.roughness = 0.78

	# Wide Hong Kong butcher cleaver blade
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.018, 0.19, 0.34)
	blade.mesh = bm
	blade.material_override = steel
	blade.position = Vector3(0.0, 0.04, -0.06)
	_spin_node.add_child(blade)

	# Glowing sharp cutting edge
	var sharp := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.022, 0.02, 0.35)
	sharp.mesh = em
	sharp.material_override = edge
	sharp.position = Vector3(0.0, -0.055, -0.06)
	_spin_node.add_child(sharp)

	# Wooden handle
	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.024
	hm.bottom_radius = 0.028
	hm.height = 0.20
	handle.mesh = hm
	handle.material_override = wood
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.position = Vector3(0.0, 0.09, 0.19)
	_spin_node.add_child(handle)

	# Bright crimson-gold warning ring around incoming cleaver
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.28
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.22, 0.18)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.22, 0.12)
	rmat.emission_energy_multiplier = 2.8
	_ring.mesh = tm
	_ring.material_override = rmat
	_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(_ring)


func get_next_letter() -> String:
	if typed_count >= word.length():
		return ""
	return word.substr(typed_count, 1)


func get_distance_to_target() -> float:
	return global_position.distance_to(_target_pos)


func apply_letter_hit() -> bool:
	if is_done:
		return false
	typed_count += 1
	# Slight slow-down & sparks on each hit!
	_elapsed = maxf(0.0, _elapsed - 0.18)
	_spawn_sparks(12, 3.8)
	if typed_count >= word.length():
		is_done = true
		_spawn_sparks(34, 6.8)
		intercepted.emit(self)
		queue_free()
		return true
	return false


func force_destroy() -> void:
	if is_done:
		return
	is_done = true
	_spawn_sparks(32, 6.5)
	intercepted.emit(self)
	queue_free()


func _spawn_sparks(count: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = 0.42
	p.direction = Vector3(0.0, 0.4, 0.0)
	p.spread = 180.0
	p.gravity = Vector3(0.0, -11.0, 0.0)
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed

	var sm := BoxMesh.new()
	sm.size = Vector3(0.032, 0.032, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.18)
	mat.emission_energy_multiplier = 3.8
	sm.material = mat
	p.mesh = sm

	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(p)
	p.global_position = global_position
	p.emitting = true

	var cleanup := get_tree().create_timer(0.75)
	cleanup.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func _process(delta: float) -> void:
	if is_done:
		return
	_elapsed += delta
	var t := clampf(_elapsed / maxf(0.1, _duration), 0.0, 1.0)
	var pos := _start_pos.lerp(_target_pos, t)
	# Subtle parabolic toss arc
	pos.y += sin(t * PI) * 0.55
	global_position = pos

	# Spin rapidly end-over-end toward camera!
	if _spin_node:
		_spin_node.rotate_x(delta * 17.0)
	if _ring:
		_ring.rotate_z(delta * 6.0)

	if t >= 1.0:
		is_done = true
		hit_player.emit(self)
		queue_free()
