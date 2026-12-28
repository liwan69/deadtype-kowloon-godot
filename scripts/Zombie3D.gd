extends Node3D
class_name Zombie3D

## v3.0 Grounded Skeletal 3D Zombie (Zero Floating + Fluid Mixamo Bone Physics!):
## - Cancels horizontal Mixamo root-motion drift on Hips so zombies NEVER snap or float!
## - Real Skeleton3D bone layering:
##     * Organic per-zombie head twitch & stride phase offset (never synchronized clones!)
##     * Fluid upper-body Spine/Neck/Head/Shoulder gunshot recoil while feet stay planted at y=0
##     * Grounded knee-buckling + arm-drop + flat-on-pavement death collapse (ZERO mid-air floating!)
##     * Smooth corpse fade/sink cleanup after lying in the wet blood pool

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
var _skeleton: Skeleton3D
var _walk_anim: String = ""
var _hit_anim: String = ""
var _attack_anim: String = ""
var _death_anim: String = ""

# Mixamo Skeleton3D bone indices (auto-discovered for ANY Mixamo .glb!)
var _b_hips: int = -1
var _b_spine: int = -1
var _b_spine1: int = -1
var _b_spine2: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_larm: int = -1
var _b_lforearm: int = -1
var _b_rarm: int = -1
var _b_rforearm: int = -1
var _b_lupleg: int = -1
var _b_lleg: int = -1
var _b_rupleg: int = -1
var _b_rleg: int = -1
var _hips_rest_pos: Vector3 = Vector3.ZERO

var _meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D
var _lock_ring: MeshInstance3D

var _player_target: Vector3 = Vector3.ZERO
var _recoil_energy: float = 0.0
var _recoil_side: float = 1.0
var _attack_lunge: float = 0.0
var _hitstop_timer: float = 0.0
var _flash_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _death_timer: float = 0.0
var _death_fall_side: float = 1.0
var _using_native_death: bool = false
var _twitch_phase: float = 0.0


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
	# Run after child AnimationPlayer updates so procedural bone recoil & root-motion lock layer cleanly!
	process_priority = 50
	_twitch_phase = randf_range(0.0, TAU)
	_model_pivot = Node3D.new()
	add_child(_model_pivot)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_color = Color(1.0, 0.18, 0.16)
	_flash_mat.emission_enabled = true
	_flash_mat.emission = Color(1.0, 0.12, 0.1)
	_flash_mat.emission_energy_multiplier = 2.0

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
				# Ground soles strictly at y = 0.0 and center X/Z!
				inst.position = Vector3(
					-(bounds.position.x + bounds.size.x * 0.5) * scale_factor,
					-bounds.position.y * scale_factor,
					-(bounds.position.z + bounds.size.z * 0.5) * scale_factor
				)
			if absf(model_facing_offset_deg) > 0.01:
				inst.rotation_degrees.y += model_facing_offset_deg

			_skeleton = _find_skeleton(inst)
			if _skeleton:
				_map_skeleton_bones()

			_anim_player = _find_anim_player(inst)
			if _anim_player:
				_map_animations()
				_play_walk(true)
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
			combined = xf * mi.mesh.get_aabb()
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


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func _find_bone_by_keyword(keyword: String, exclude: String = "") -> int:
	if _skeleton == null:
		return -1
	var kw := keyword.to_lower()
	var ex := exclude.to_lower()
	for i in range(_skeleton.get_bone_count()):
		var bname := _skeleton.get_bone_name(i).to_lower()
		if kw in bname and (ex.is_empty() or not (ex in bname)):
			return i
	return -1


func _map_skeleton_bones() -> void:
	_b_hips = _find_bone_by_keyword("hips")
	_b_spine = _find_bone_by_keyword("spine_", "spine1")
	if _b_spine < 0:
		_b_spine = _find_bone_by_keyword("spine", "spine1")
	_b_spine1 = _find_bone_by_keyword("spine1")
	_b_spine2 = _find_bone_by_keyword("spine2")
	_b_neck = _find_bone_by_keyword("neck")
	_b_head = _find_bone_by_keyword("head", "headtop")
	_b_larm = _find_bone_by_keyword("leftarm")
	_b_lforearm = _find_bone_by_keyword("leftforearm")
	_b_rarm = _find_bone_by_keyword("rightarm")
	_b_rforearm = _find_bone_by_keyword("rightforearm")
	_b_lupleg = _find_bone_by_keyword("leftupleg")
	_b_lleg = _find_bone_by_keyword("leftleg")
	_b_rupleg = _find_bone_by_keyword("rightupleg")
	_b_rleg = _find_bone_by_keyword("rightleg")
	if _b_hips >= 0:
		_hips_rest_pos = _skeleton.get_bone_rest(_b_hips).origin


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
		# CRITICAL FIX: Strip horizontal X/Z root-motion drift from Hips track!
		# Keeps natural vertical walking bounce while preventing zombie from drifting
		# 1.3m off its pivot or catapulting into mid-air on death!
		_strip_horizontal_root_motion(walk_res)


func _strip_horizontal_root_motion(anim: Animation) -> void:
	for t_idx in range(anim.get_track_count()):
		if anim.track_get_type(t_idx) != Animation.TYPE_POSITION_3D:
			continue
		var path_str := String(anim.track_get_path(t_idx)).to_lower()
		if "hips" in path_str:
			var kcount := anim.track_get_key_count(t_idx)
			if kcount <= 0:
				continue
			var first_pos: Vector3 = anim.track_get_key_value(t_idx, 0)
			for k in range(kcount):
				var v: Vector3 = anim.track_get_key_value(t_idx, k)
				# Lock X and Z to initial centered hip position; keep natural vertical Y stride!
				anim.track_set_key_value(t_idx, k, Vector3(first_pos.x, v.y, first_pos.z))


func _play_walk(random_offset: bool = false) -> void:
	if _anim_player and not _walk_anim.is_empty():
		_anim_player.speed_scale = clampf(move_speed / 1.12, 0.85, 1.80)
		if _anim_player.current_animation != _walk_anim:
			_anim_player.play(_walk_anim, 0.14)
		if random_offset:
			var res := _anim_player.get_animation(_walk_anim)
			if res and res.length > 0.2:
				_anim_player.seek(randf_range(0.0, res.length), true)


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

	# Crisp grounded knockback step (stays on y = 0!)
	var away := (global_position - _player_target)
	away.y = 0.0
	if away.length() > 0.01:
		global_position += away.normalized() * (0.45 if word_finished else 0.16)
	global_position.y = 0.0

	_recoil_energy = 1.0
	_recoil_side = -1.0 if randf() < 0.5 else 1.0
	_hitstop_timer = 0.045 if word_finished else 0.032
	_flash_timer = 0.10 if word_finished else 0.08
	_set_damage_flash(true)

	if word_finished:
		word_queue.remove_at(0)
		if word_queue.is_empty():
			_spawn_blood_burst(impact_pos, 36, 4.4)
			_trigger_death()
			return true
		else:
			word = word_queue[0]
			typed_count = 0
			_spawn_blood_burst(impact_pos, 30, 4.0)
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
		global_position += away.normalized() * 0.95
	global_position.y = 0.0
	_flash_timer = 0.16
	_set_damage_flash(true)
	_spawn_blood_burst(get_hit_world_position(), 30, 4.8)
	_trigger_death()


func _trigger_death() -> void:
	is_dead = true
	set_locked(false)
	_death_timer = 0.0
	_death_fall_side = -1.0 if randf() < 0.5 else 1.0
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
			_anim_player.stop(false)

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
	p.lifetime = 0.46
	p.direction = Vector3(0.0, 0.45, -0.8)
	p.spread = 65.0
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.55

	var drop := SphereMesh.new()
	drop.radius = 0.034
	drop.height = 0.068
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
	cm.height = 0.014
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.01, 0.02)
	mat.roughness = 0.06
	mat.metallic = 0.28
	pool.mesh = cm
	pool.material_override = mat
	pool.add_to_group("slice_cleanup")
	get_tree().current_scene.add_child(pool)
	pool.global_position = Vector3(global_position.x, 0.010, global_position.z)
	pool.scale = Vector3(0.15, 1.0, 0.15)

	var tw := get_tree().create_tween()
	tw.tween_property(pool, "scale", Vector3(1.2, 1.0, 1.2), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _add_bone_rot(bone_idx: int, euler_deg: Vector3) -> void:
	if _skeleton == null or bone_idx < 0:
		return
	var cur := _skeleton.get_bone_pose_rotation(bone_idx)
	var offset := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	_skeleton.set_bone_pose_rotation(bone_idx, cur * offset)


func _set_bone_rest_plus(bone_idx: int, euler_deg: Vector3, blend: float) -> void:
	if _skeleton == null or bone_idx < 0:
		return
	var rest_q := _skeleton.get_bone_rest(bone_idx).basis.get_rotation_quaternion()
	var target_q := rest_q * Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	var cur_q := _skeleton.get_bone_pose_rotation(bone_idx)
	_skeleton.set_bone_pose_rotation(bone_idx, cur_q.slerp(target_q, clampf(blend, 0.0, 1.0)))


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_damage_flash(false)

	if _lock_ring and _lock_ring.visible:
		_lock_ring.rotate_y(delta * 3.5)

	# --- DEATH COLLAPSE (100% GROUNDED ON WET ASPHALT, ZERO FLOATING!) ---
	if is_dead:
		_death_timer += delta
		if not _using_native_death:
			# Phase 1 (0 -> 0.25s): Knees buckle & head snaps back, arms drop limp
			# Phase 2 (0.20 -> 0.58s): Crumple flat forward/backward onto wet road at y = 0.08
			var p1 := clampf(_death_timer / 0.26, 0.0, 1.0)
			var p2 := clampf((_death_timer - 0.14) / 0.44, 0.0, 1.0)
			var ease_fall := p2 * p2 * (3.0 - 2.0 * p2)

			# Relax skeleton limbs out of the stiff walking pose into a slumped limp corpse!
			if _skeleton:
				if _b_hips >= 0:
					var hpos := _hips_rest_pos
					# Keep Hips strictly centered over (0, 0) & drop downward as knees fold
					_skeleton.set_bone_pose_position(_b_hips, Vector3(hpos.x, lerpf(hpos.y, hpos.y * 0.58, p1), hpos.z))
				_set_bone_rest_plus(_b_spine, Vector3(-18.0 * p1, _death_fall_side * 10.0, 0.0), delta * 12.0)
				_set_bone_rest_plus(_b_spine1, Vector3(-14.0 * p1, 0.0, _death_fall_side * 8.0), delta * 12.0)
				_set_bone_rest_plus(_b_head, Vector3(-32.0 * p1, _death_fall_side * 22.0, 12.0), delta * 14.0)
				# Drop both arms down by the body instead of frozen pointing at the sky!
				_set_bone_rest_plus(_b_larm, Vector3(25.0, 10.0, 62.0), delta * 10.0)
				_set_bone_rest_plus(_b_lforearm, Vector3(15.0, 0.0, 15.0), delta * 10.0)
				_set_bone_rest_plus(_b_rarm, Vector3(25.0, -10.0, -62.0), delta * 10.0)
				_set_bone_rest_plus(_b_rforearm, Vector3(15.0, 0.0, -15.0), delta * 10.0)
				# Straighten/relax legs onto ground
				_set_bone_rest_plus(_b_lupleg, Vector3(-12.0 * p1, 0.0, 6.0), delta * 10.0)
				_set_bone_rest_plus(_b_lleg, Vector3(28.0 * p1, 0.0, 0.0), delta * 10.0)
				_set_bone_rest_plus(_b_rupleg, Vector3(8.0 * p1, 0.0, -8.0), delta * 10.0)
				_set_bone_rest_plus(_b_rleg, Vector3(16.0 * p1, 0.0, 0.0), delta * 10.0)

			# Now pivot cleanly flat onto the wet road (with Hips centered at (0,0), feet stay ON the floor!)
			_model_pivot.rotation_degrees = Vector3(
				lerpf(0.0, -86.0, ease_fall),
				_death_fall_side * 16.0 * ease_fall,
				_death_fall_side * 8.0 * ease_fall
			)
			# Settle smoothly onto y = 0.09 (never floating!), then sink cleanly away after 2.2s
			var sink := clampf((_death_timer - 2.2) / 1.2, 0.0, 1.0)
			_model_pivot.position.y = lerpf(0.0, 0.09, ease_fall) - sink * 0.45
			if sink >= 1.0:
				visible = false
		return

	# Brief visceral hitstop freeze on bullet impact
	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		if _anim_player:
			_anim_player.speed_scale = 0.05
		return
	elif _anim_player and not _walk_anim.is_empty():
		_anim_player.speed_scale = clampf(move_speed / 1.12, 0.85, 1.80)

	# Face player (+Z front) & advance smoothly on y = 0.0
	var flat_target := Vector3(_player_target.x, 0.0, _player_target.z)
	var to_player := flat_target - Vector3(global_position.x, 0.0, global_position.z)
	var dist := to_player.length()
	if dist > 0.05:
		look_at(flat_target, Vector3.UP, true)

	# Decay upper-body gunshot recoil & attack lunge smoothly
	if _recoil_energy > 0.001:
		_recoil_energy = lerpf(_recoil_energy, 0.0, minf(1.0, delta * 11.5))
	if _attack_lunge > 0.001:
		_attack_lunge = lerpf(_attack_lunge, 0.0, minf(1.0, delta * 9.0))

	# Keep feet anchored squarely at y = 0.0 (zero floating, zero stiff whole-body tilting!)
	global_position.y = 0.0
	_model_pivot.position = Vector3.ZERO
	_model_pivot.rotation_degrees = Vector3.ZERO

	# Layer fluid real-bone offsets on top of the Mixamo walk animation!
	_twitch_phase += delta * 3.8
	if _skeleton:
		# Double-guard: keep Hips horizontally centered over (0, 0) so zombie NEVER floats or drifts off pivot
		if _b_hips >= 0:
			var hp := _skeleton.get_bone_pose_position(_b_hips)
			_skeleton.set_bone_pose_position(_b_hips, Vector3(_hips_rest_pos.x, hp.y, _hips_rest_pos.z))
		# Subtle eerie horror head-twitch so zombies feel alive and creepy
		var twitch := sin(_twitch_phase) * 6.0 + sin(_twitch_phase * 2.7) * 3.5
		_add_bone_rot(_b_head, Vector3(-22.0 * _recoil_energy, _recoil_side * 16.0 * _recoil_energy, twitch))
		_add_bone_rot(_b_neck, Vector3(-14.0 * _recoil_energy, _recoil_side * 8.0 * _recoil_energy, 0.0))
		# Upper spine snaps backward on gunshot impact, lunges forward on claw attack!
		var spine_pitch := -24.0 * _recoil_energy + 22.0 * _attack_lunge
		_add_bone_rot(_b_spine, Vector3(spine_pitch * 0.45, _recoil_side * 12.0 * _recoil_energy, 0.0))
		_add_bone_rot(_b_spine1, Vector3(spine_pitch * 0.55, _recoil_side * 10.0 * _recoil_energy, 0.0))
		# Hit shoulder jerks back realistically on shot
		if _recoil_energy > 0.02:
			if _recoil_side > 0.0:
				_add_bone_rot(_b_rarm, Vector3(-28.0 * _recoil_energy, 0.0, -18.0 * _recoil_energy))
			else:
				_add_bone_rot(_b_larm, Vector3(-28.0 * _recoil_energy, 0.0, 18.0 * _recoil_energy))

	# Move forward smoothly (paused briefly while recoiling from bullets!)
	var recoil_slow := 1.0 - clampf(_recoil_energy * 0.85, 0.0, 0.85)
	if dist > 1.75:
		global_position += to_player.normalized() * (move_speed * recoil_slow) * delta
	else:
		_attack_cooldown -= delta
		if _attack_cooldown <= 0.0:
			_attack_cooldown = 1.65
			_attack_lunge = 1.0
			if _anim_player and not _attack_anim.is_empty():
				_anim_player.play(_attack_anim, 0.08)
			reached_player.emit(self)
