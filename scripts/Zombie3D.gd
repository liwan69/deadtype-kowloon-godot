extends Node3D
class_name Zombie3D

## Animated 3D Zombie powered by res://assets/models/zombie.glb
## - Automatically normalizes height & floor alignment for ANY Mixamo / Sketchfab .glb
## - Supports multi-phase Boss word chains (e.g. ["KOWLOON", "DEADTYPE", "NIGHTMARE"])
## - Visceral hit-stagger recoil, red damage flash, hitstop, 3D blood splatter bursts,
##   explosive knockback death, and 3D collapse + wet blood pool!

signal reached_player(zombie: Zombie3D)
signal phase_broken(zombie: Zombie3D, remaining_phases: int)
signal died(zombie: Zombie3D)

@export var model_path: String = "res://assets/models/zombie.glb"
@export var model_facing_offset_deg: float = 0.0

var word_queue: Array[String] = []
var word: String = "DEAD"
var typed_count: int = 0
var display_name: String = "旺角喪屍"
var move_speed: float = 1.25
var target_height: float = 1.82
var is_alpha: bool = false
var is_dead: bool = false
var is_locked: bool = false

var _model_pivot: Node3D
var _anim_player: AnimationPlayer
var _walk_anim: String = ""
var _hit_anim: String = ""
var _attack_anim: String = ""
var _death_anim: String = ""

var _meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D
var _lock_ring: MeshInstance3D

var _player_target: Vector3 = Vector3.ZERO
var _stagger_timer: float = 0.0
var _stagger_dir: float = 1.0
var _hitstop_timer: float = 0.0
var _flash_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _death_timer: float = 0.0
var _death_fall_dir: float = 1.0
var _using_native_death: bool = false
var _walk_sway_t: float = 0.0


func setup(p_words: Array, p_name: String, p_speed: float, p_height: float = 1.82, p_alpha: bool = false) -> void:
	word_queue.clear()
	for w in p_words:
		word_queue.append(String(w).to_upper())
	if word_queue.is_empty():
		word_queue.append("DEAD")
	word = word_queue[0]
	typed_count = 0
	display_name = p_name
	move_speed = p_speed
	target_height = p_height
	is_alpha = p_alpha


func get_remaining_phases() -> int:
	return word_queue.size()


func _ready() -> void:
	_model_pivot = Node3D.new()
	add_child(_model_pivot)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_color = Color(1.0, 0.18, 0.16)
	_flash_mat.emission_enabled = true
	_flash_mat.emission = Color(1.0, 0.12, 0.1)
	_flash_mat.emission_energy_multiplier = 2.2

	_load_glb_model()
	_build_subtle_lock_reticle()
	if is_alpha:
		_add_alpha_crimson_aura()


func _load_glb_model() -> void:
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			_model_pivot.add_child(inst)

			_collect_meshes(inst)
			var bounds := _compute_recursive_aabb(inst, Transform3D.IDENTITY)
			if bounds.size.y > 0.01:
				var scale_factor := target_height / bounds.size.y
				inst.scale = Vector3.ONE * scale_factor
				inst.position = Vector3(
					-(bounds.position.x + bounds.size.x * 0.5) * scale_factor,
					-bounds.position.y * scale_factor,
					-(bounds.position.z + bounds.size.z * 0.5) * scale_factor
				)
			if absf(model_facing_offset_deg) > 0.01:
				inst.rotation_degrees.y += model_facing_offset_deg

			_anim_player = _find_anim_player(inst)
			if _anim_player:
				_map_animations()
				_play_walk()
			return

	var cap := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.28
	cm.height = target_height
	cap.mesh = cm
	cap.position = Vector3(0.0, target_height * 0.5, 0.0)
	_model_pivot.add_child(cap)
	_meshes.append(cap)


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node)
	for child in node.get_children():
		_collect_meshes(child)


func _compute_recursive_aabb(node: Node, parent_xf: Transform3D) -> AABB:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform

	var combined := AABB()
	var has_any := false

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var aabb := xf * mi.mesh.get_aabb()
			combined = aabb
			has_any = true

	for child in node.get_children():
		var sub := _compute_recursive_aabb(child, xf)
		if sub.size != Vector3.ZERO:
			if not has_any:
				combined = sub
				has_any = true
			else:
				combined = combined.merge(sub)

	return combined


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found:
			return found
	return null


func _map_animations() -> void:
	var list := _anim_player.get_animation_list()
	if list.is_empty():
		return
	for raw_name in list:
		var lower := String(raw_name).to_lower()
		if _walk_anim.is_empty() and ("walk" in lower or "run" in lower or "shamble" in lower or "zombie" in lower or "idle" in lower):
			_walk_anim = String(raw_name)
		elif _hit_anim.is_empty() and ("hit" in lower or "react" in lower or "flinch" in lower or "damage" in lower):
			_hit_anim = String(raw_name)
		elif _attack_anim.is_empty() and ("attack" in lower or "bite" in lower or "swipe" in lower or "claw" in lower):
			_attack_anim = String(raw_name)
		elif _death_anim.is_empty() and ("death" in lower or "die" in lower or "fall" in lower):
			_death_anim = String(raw_name)

	if _walk_anim.is_empty():
		_walk_anim = String(list[0])

	var walk_res := _anim_player.get_animation(_walk_anim)
	if walk_res:
		walk_res.loop_mode = Animation.LOOP_LINEAR


func _play_walk() -> void:
	if _anim_player and not _walk_anim.is_empty():
		_anim_player.speed_scale = clampf(move_speed / 1.15, 0.85, 1.85)
		if _anim_player.current_animation != _walk_anim:
			_anim_player.play(_walk_anim, 0.12)


func _build_subtle_lock_reticle() -> void:
	_lock_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.20
	tm.outer_radius = 0.24
	tm.rings = 14
	tm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.1)
	mat.emission_energy_multiplier = 2.4
	_lock_ring.mesh = tm
	_lock_ring.material_override = mat
	_lock_ring.position = Vector3(0.0, target_height * 0.66, 0.34)
	_lock_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_lock_ring.visible = false
	add_child(_lock_ring)


func _add_alpha_crimson_aura() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(1.0, 0.12, 0.15)
	aura.light_energy = 2.4
	aura.omni_range = 4.2
	aura.position = Vector3(0.0, target_height * 0.75, 0.25)
	add_child(aura)


func set_locked(locked: bool) -> void:
	is_locked = locked
	if _lock_ring:
		_lock_ring.visible = locked and not is_dead


func set_player_position(pos: Vector3) -> void:
	_player_target = pos


func get_hit_world_position() -> Vector3:
	return global_position + Vector3(0.0, target_height * 0.72, 0.0)


func get_head_world_position() -> Vector3:
	return global_position + Vector3(0.0, target_height * 0.88, 0.0)


func get_next_letter() -> String:
	if typed_count >= word.length():
		return ""
	return word.substr(typed_count, 1)


func get_distance_to_player() -> float:
	var flat_self := Vector2(global_position.x, global_position.z)
	var flat_player := Vector2(_player_target.x, _player_target.z)
	return flat_self.distance_to(flat_player)


func apply_letter_hit() -> bool:
	if is_dead:
		return false
	typed_count += 1

	var word_finished := typed_count >= word.length()
	var impact_pos := get_head_world_position() if word_finished else get_hit_world_position()

	# Knockback push away from player
	var away := (global_position - _player_target)
	away.y = 0.0
	if away.length() > 0.01:
		global_position += away.normalized() * (0.55 if word_finished else 0.20)

	_stagger_timer = 0.30 if word_finished else 0.22
	_stagger_dir = -1.0 if randf() < 0.5 else 1.0
	_hitstop_timer = 0.055 if word_finished else 0.04
	_flash_timer = 0.11 if word_finished else 0.085
	_set_damage_flash(true)

	if word_finished:
		word_queue.remove_at(0)
		if word_queue.is_empty():
			_spawn_blood_burst(impact_pos, 38, 4.6)
			_trigger_death()
			return true
		else:
			# Multi-phase Boss weakpoint broken -> heavy blood burst & advance to next word!
			word = word_queue[0]
			typed_count = 0
			_spawn_blood_burst(impact_pos, 32, 4.2)
			phase_broken.emit(self, word_queue.size())
			return false
	else:
		_spawn_blood_burst(impact_pos, 16, 3.0)
		if _anim_player and not _hit_anim.is_empty():
			_anim_player.play(_hit_anim, 0.05)
		return false


func force_explode_kill(blast_origin: Vector3) -> void:
	if is_dead:
		return
	var away := (global_position - blast_origin)
	away.y = 0.0
	if away.length() > 0.01:
		global_position += away.normalized() * 1.15
	_flash_timer = 0.18
	_set_damage_flash(true)
	_spawn_blood_burst(get_hit_world_position(), 32, 5.2)
	_trigger_death()


func _trigger_death() -> void:
	is_dead = true
	set_locked(false)
	_death_timer = 0.0
	_death_fall_dir = -1.0 if randf() < 0.5 else 1.0
	_spawn_blood_pool()

	if _anim_player and not _death_anim.is_empty():
		_using_native_death = true
		var res := _anim_player.get_animation(_death_anim)
		if res:
			res.loop_mode = Animation.LOOP_NONE
		_anim_player.speed_scale = 1.0
		_anim_player.play(_death_anim, 0.06)
	else:
		_using_native_death = false
		if _anim_player:
			_anim_player.pause()

	died.emit(self)


func _set_damage_flash(on: bool) -> void:
	for m in _meshes:
		if is_instance_valid(m):
			m.material_override = _flash_mat if on else null


func _spawn_blood_burst(world_pos: Vector3, count: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = 0.48
	p.direction = Vector3(0.0, 0.55, -0.8)
	p.spread = 68.0
	p.gravity = Vector3(0.0, -13.5, 0.0)
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.65

	var drop := SphereMesh.new()
	drop.radius = 0.036
	drop.height = 0.072
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.02, 0.03)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.02, 0.02)
	mat.emission_energy_multiplier = 1.2
	mat.roughness = 0.18
	drop.material = mat
	p.mesh = drop

	get_tree().current_scene.add_child(p)
	p.global_position = world_pos
	p.emitting = true

	var cleanup := get_tree().create_timer(0.8)
	cleanup.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func _spawn_blood_pool() -> void:
	var pool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.72
	cm.bottom_radius = 0.72
	cm.height = 0.015
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.01, 0.02)
	mat.roughness = 0.08
	mat.metallic = 0.25
	pool.mesh = cm
	pool.material_override = mat
	pool.add_to_group("slice_cleanup")
	get_tree().current_scene.add_child(pool)
	pool.global_position = Vector3(global_position.x, 0.012, global_position.z)
	pool.scale = Vector3(0.15, 1.0, 0.15)

	var tw := get_tree().create_tween()
	tw.tween_property(pool, "scale", Vector3(1.15, 1.0, 1.15), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_damage_flash(false)

	if _lock_ring and _lock_ring.visible:
		_lock_ring.rotate_y(delta * 3.5)

	if is_dead:
		_death_timer += delta
		if not _using_native_death:
			var t := clampf(_death_timer / 0.46, 0.0, 1.0)
			var ease_t := t * t
			_model_pivot.rotation_degrees = Vector3(
				lerpf(-20.0, -88.0, ease_t),
				_death_fall_dir * 26.0 * ease_t,
				_death_fall_dir * 14.0 * ease_t
			)
			_model_pivot.position.y = lerpf(0.0, 0.16, ease_t)
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		if _anim_player:
			_anim_player.speed_scale = 0.05
		return

	if _stagger_timer > 0.0:
		_stagger_timer -= delta
		var k := clampf(_stagger_timer / 0.24, 0.0, 1.0)
		_model_pivot.rotation_degrees = Vector3(-24.0 * k, _stagger_dir * 16.0 * k, _stagger_dir * 9.0 * k)
		if _stagger_timer <= 0.0:
			_model_pivot.rotation_degrees = Vector3.ZERO
			_play_walk()
		return

	var flat_target := Vector3(_player_target.x, global_position.y, _player_target.z)
	var to_player := flat_target - global_position
	var dist := to_player.length()
	if dist > 0.05:
		look_at(flat_target, Vector3.UP, true)

	_walk_sway_t += delta * (4.2 + move_speed)
	_model_pivot.rotation_degrees = Vector3(sin(_walk_sway_t) * 2.5, 0.0, cos(_walk_sway_t * 0.5) * 3.2)

	if dist > 1.75:
		global_position += to_player.normalized() * move_speed * delta
	else:
		_attack_cooldown -= delta
		if _attack_cooldown <= 0.0:
			_attack_cooldown = 1.65
			if _anim_player and not _attack_anim.is_empty():
				_anim_player.play(_attack_anim, 0.08)
			_stagger_timer = 0.22
			_model_pivot.rotation_degrees = Vector3(18.0, 0.0, 0.0)
			reached_player.emit(self)
