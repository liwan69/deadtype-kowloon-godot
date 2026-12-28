extends Node3D
class_name Zombie3D

## v5.0 Hong Kong Archetype 3D Zombie (6 Archetypes + Dramatic Entrances):
## - "walker"  : Classic Mong Kok alley zombie
## - "butcher" : Blood-stained HK wet-market butcher + 3D Steel Cleaver (0.8s crimson windup throw!)
## - "triad"   : Tattooed Mong Kok triad sprinter (hunched aggressive sprint stride)
## - "riot"    : Armored HK tactical riot zombie (3D Riot Helmet + breakable Ballistic Shield!)
## - "crawler" : Toxic glowing green night-stalker (low hunched posture + fast sinusoidal zigzag!)
## - "alpha"   : Charred Red-Eyed Kowloon Alpha Boss (heartbeat crimson emission + giant cleaver + stomps!)
## - Dramatic entrances: configure_entrance("drop_roof") & configure_entrance("side_ambush", offset)
## - Zero floating (horizontal Mixamo root-motion locked) + real Skeleton3D bone recoil & grounded death collapse

signal reached_player(zombie: Zombie3D)
signal phase_broken(zombie: Zombie3D, remaining_phases: int)
signal cleaver_windup_started(zombie: Zombie3D)
signal threw_cleaver(zombie: Zombie3D, origin_pos: Vector3)
signal alpha_stomped(zombie: Zombie3D)
signal landed_heavy(zombie: Zombie3D)
signal died(zombie: Zombie3D)

@export var model_path: String = "res://assets/models/zombie.glb"
@export var model_facing_offset_deg: float = 0.0

var word_queue: Array[String] = []
var word_hints: Array[String] = []
var word: String = "DEAD"
var word_hint: String = ""
var typed_count: int = 0
var display_name: String = "旺角喪屍"
var variant: String = "walker"
var move_speed: float = 1.25
var speed_multiplier: float = 1.0
var target_height: float = 1.82
var is_alpha: bool = false
var is_dead: bool = false
var is_locked: bool = false
var can_throw_cleaver: bool = false

var _model_pivot: Node3D
var _anim_player: AnimationPlayer
var _skeleton: Skeleton3D
var _walk_anim: String = ""
var _hit_anim: String = ""
var _attack_anim: String = ""
var _death_anim: String = ""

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
var _b_rhand: int = -1
var _b_lupleg: int = -1
var _b_lleg: int = -1
var _b_rupleg: int = -1
var _b_rleg: int = -1
var _hips_rest_pos: Vector3 = Vector3.ZERO

const CLEAVER_WINDUP_DURATION: float = 0.80
const ALPHA_STOMP_INTERVAL: float = 1.45

var _meshes: Array[MeshInstance3D] = []
var _variant_mat: StandardMaterial3D = null
var _cleaver_blade_mat: StandardMaterial3D = null
var _riot_shield: Node3D = null
var _flash_mat: StandardMaterial3D
var _lock_ring: MeshInstance3D

var _player_target: Vector3 = Vector3.ZERO
var _recoil_energy: float = 0.0
var _recoil_side: float = 1.0
var _attack_lunge: float = 0.0
var _throw_windup: float = 0.0
var _is_winding_up_cleaver: bool = false
var _windup_timer: float = 0.0
var _throw_cooldown: float = 3.2
var _hitstop_timer: float = 0.0
var _flash_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _death_timer: float = 0.0
var _death_fall_side: float = 1.0
var _using_native_death: bool = false
var _twitch_phase: float = 0.0
var _stride_phase: float = 0.0
var _crawler_weave_phase: float = 0.0
var _crawler_weave_dir: float = 1.0
var _alpha_pulse_phase: float = 0.0
var _alpha_stomp_timer: float = ALPHA_STOMP_INTERVAL

var _entrance_style: String = ""
var _entrance_timer: float = 0.0
var _entrance_duration: float = 0.0
var _ambush_start_pos: Vector3 = Vector3.ZERO
var _ambush_target_pos: Vector3 = Vector3.ZERO
var _pending_ambush_offset: Vector3 = Vector3.ZERO


func setup(p_words: Array, p_name: String, p_speed: float, p_height: float = 1.82, p_variant: String = "walker", p_hints: Array = []) -> void:
	word_queue.clear()
	word_hints.clear()
	for i in range(p_words.size()):
		word_queue.append(String(p_words[i]).to_upper())
		word_hints.append(String(p_hints[i]) if i < p_hints.size() else "")
	if word_queue.is_empty():
		word_queue.append("DEAD")
		word_hints.append("")
	word = word_queue[0]
	word_hint = word_hints[0]
	typed_count = 0
	display_name = p_name
	move_speed = p_speed
	target_height = p_height
	variant = p_variant
	is_alpha = (p_variant == "alpha")
	can_throw_cleaver = (p_variant == "butcher" or p_variant == "alpha")
	_throw_cooldown = 2.8 if p_variant == "butcher" else 4.2
	_is_winding_up_cleaver = false
	_windup_timer = 0.0
	_throw_windup = 0.0
	_alpha_stomp_timer = ALPHA_STOMP_INTERVAL


func get_remaining_phases() -> int:
	return word_queue.size()


func configure_entrance(style: String, side_offset: Vector3 = Vector3.ZERO) -> void:
	_entrance_style = style
	if style == "drop_roof":
		_entrance_duration = 0.44
		_entrance_timer = 0.44
		if _model_pivot != null:
			_model_pivot.position = Vector3(0.0, 5.2, 0.0)
	elif style == "side_ambush":
		_entrance_duration = 0.55
		_entrance_timer = 0.55
		var flat_offset := Vector3(side_offset.x, 0.0, side_offset.z)
		if is_inside_tree():
			_ambush_target_pos = Vector3(global_position.x, 0.0, global_position.z)
			_ambush_start_pos = _ambush_target_pos + flat_offset
			global_position = _ambush_start_pos
			_pending_ambush_offset = Vector3.ZERO
		else:
			_pending_ambush_offset = flat_offset
	else:
		_entrance_duration = 0.0
		_entrance_timer = 0.0


func _ready() -> void:
	process_priority = 50
	_twitch_phase = randf_range(0.0, TAU)
	_crawler_weave_phase = randf_range(0.0, TAU)
	_crawler_weave_dir = -1.0 if randf() < 0.5 else 1.0
	_model_pivot = Node3D.new()
	add_child(_model_pivot)

	if _entrance_style == "drop_roof" and _entrance_timer > 0.0:
		_model_pivot.position = Vector3(0.0, 5.2, 0.0)
	elif _entrance_style == "side_ambush" and _entrance_timer > 0.0 and _pending_ambush_offset != Vector3.ZERO:
		_ambush_target_pos = Vector3(global_position.x, 0.0, global_position.z)
		_ambush_start_pos = _ambush_target_pos + _pending_ambush_offset
		global_position = _ambush_start_pos
		_pending_ambush_offset = Vector3.ZERO

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_color = Color(1.0, 0.18, 0.16)
	_flash_mat.emission_enabled = true
	_flash_mat.emission = Color(1.0, 0.12, 0.1)
	_flash_mat.emission_energy_multiplier = 2.0

	_build_variant_material()
	_load_glb_model()
	_build_subtle_lock_reticle()
	if is_alpha:
		_add_alpha_crimson_aura()


func _build_variant_material() -> void:
	var skin_map := {
		"butcher": "res://assets/textures/zombie_skin_butcher.png",
		"triad": "res://assets/textures/zombie_skin_triad.png",
		"riot": "res://assets/textures/zombie_skin_riot.png",
		"crawler": "res://assets/textures/zombie_skin_crawler.png",
		"alpha": "res://assets/textures/zombie_skin_alpha.png",
	}
	if not skin_map.has(variant):
		return
	var tex_path: String = skin_map[variant]
	if not ResourceLoader.exists(tex_path):
		return

	_variant_mat = StandardMaterial3D.new()
	_variant_mat.albedo_texture = load(tex_path) as Texture2D
	_variant_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_variant_mat.roughness = 0.78 if variant == "riot" else 0.68
	_variant_mat.metallic = 0.35 if variant == "riot" else 0.08
	if ResourceLoader.exists("res://assets/textures/zombie_normal.png"):
		_variant_mat.normal_enabled = true
		_variant_mat.normal_texture = load("res://assets/textures/zombie_normal.png") as Texture2D

	if variant == "alpha" and ResourceLoader.exists("res://assets/textures/zombie_alpha_emission.png"):
		_variant_mat.emission_enabled = true
		_variant_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_variant_mat.emission_texture = load("res://assets/textures/zombie_alpha_emission.png") as Texture2D
		_variant_mat.emission = Color(1.0, 0.25, 0.15)
		_variant_mat.emission_energy_multiplier = 2.6
	elif variant == "crawler" and ResourceLoader.exists("res://assets/textures/zombie_crawler_emission.png"):
		_variant_mat.emission_enabled = true
		_variant_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_variant_mat.emission_texture = load("res://assets/textures/zombie_crawler_emission.png") as Texture2D
		_variant_mat.emission = Color(0.28, 1.0, 0.32)
		_variant_mat.emission_energy_multiplier = 2.0


func _load_glb_model() -> void:
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			_model_pivot.add_child(inst)

			_collect_meshes(inst)
			_apply_base_materials()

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

			_skeleton = _find_skeleton(inst)
			if _skeleton:
				_map_skeleton_bones()
				if variant == "butcher" or variant == "alpha":
					_attach_hand_cleaver()
				elif variant == "riot":
					_attach_riot_gear()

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


func _apply_base_materials() -> void:
	for m in _meshes:
		if is_instance_valid(m):
			m.material_override = _variant_mat


func _attach_hand_cleaver() -> void:
	if _skeleton == null or _b_rhand < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = _skeleton.get_bone_name(_b_rhand)
	_skeleton.add_child(attach)

	var weapon := Node3D.new()
	# Scale cleaver in cm-space matching Mixamo skeleton coordinates!
	var s := 145.0 if is_alpha else 108.0
	weapon.scale = Vector3.ONE * s
	weapon.position = Vector3(0.0, 8.0, 4.0)
	weapon.rotation_degrees = Vector3(15.0, 0.0, -75.0)
	attach.add_child(weapon)

	var steel := StandardMaterial3D.new()
	_cleaver_blade_mat = steel
	_reset_cleaver_blade_material()

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.28, 0.14, 0.07)
	wood.roughness = 0.8

	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.16, 0.32)
	blade.mesh = bm
	blade.material_override = steel
	blade.position = Vector3(0.0, 0.04, 0.22)
	weapon.add_child(blade)

	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.022
	hm.bottom_radius = 0.025
	hm.height = 0.18
	handle.mesh = hm
	handle.material_override = wood
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.position = Vector3(0.0, 0.0, 0.02)
	weapon.add_child(handle)


func _reset_cleaver_blade_material() -> void:
	if _cleaver_blade_mat == null:
		return
	_cleaver_blade_mat.albedo_color = Color(0.75, 0.78, 0.84)
	_cleaver_blade_mat.metallic = 0.90
	_cleaver_blade_mat.roughness = 0.22
	if is_alpha:
		_cleaver_blade_mat.emission_enabled = true
		_cleaver_blade_mat.emission = Color(1.0, 0.16, 0.10)
		_cleaver_blade_mat.emission_energy_multiplier = 0.9
	else:
		_cleaver_blade_mat.emission_enabled = false
		_cleaver_blade_mat.emission = Color(0.0, 0.0, 0.0)
		_cleaver_blade_mat.emission_energy_multiplier = 0.0


func _attach_riot_gear() -> void:
	if _skeleton == null:
		return
	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.07, 0.10, 0.16)
	helmet_mat.metallic = 0.48
	helmet_mat.roughness = 0.34

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.58, 0.84, 1.0)
	visor_mat.metallic = 0.72
	visor_mat.roughness = 0.16
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.45, 0.80, 1.0)
	visor_mat.emission_energy_multiplier = 2.1

	# 1. Tactical dark HK Riot Helmet on Head bone (Mixamo cm-space!)
	if _b_head >= 0:
		var head_attach := BoneAttachment3D.new()
		head_attach.bone_name = _skeleton.get_bone_name(_b_head)
		_skeleton.add_child(head_attach)

		var helmet_root := Node3D.new()
		helmet_root.scale = Vector3.ONE * 100.0
		helmet_root.position = Vector3(0.0, 10.5, 1.0)
		head_attach.add_child(helmet_root)

		var dome := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.145
		dm.height = 0.23
		dm.radial_segments = 12
		dm.rings = 6
		dome.mesh = dm
		dome.material_override = helmet_mat
		helmet_root.add_child(dome)

		var face_visor := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.22, 0.075, 0.06)
		face_visor.mesh = vm
		face_visor.material_override = visor_mat
		face_visor.position = Vector3(0.0, -0.02, 0.125)
		helmet_root.add_child(face_visor)

	# 2. Heavy Ballistic Riot Shield with glowing silver/blue visor strip on LeftForeArm
	if _b_lforearm >= 0:
		var shield_attach := BoneAttachment3D.new()
		shield_attach.bone_name = _skeleton.get_bone_name(_b_lforearm)
		_skeleton.add_child(shield_attach)

		var shield_root := Node3D.new()
		shield_root.scale = Vector3.ONE * 100.0
		shield_root.position = Vector3(0.0, 14.0, 11.0)
		shield_root.rotation_degrees = Vector3(0.0, 14.0, -10.0)
		shield_attach.add_child(shield_root)
		_riot_shield = shield_root

		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.50, 0.90, 0.055)
		body.mesh = bm
		body.material_override = helmet_mat
		shield_root.add_child(body)

		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.36, 0.10, 0.068)
		strip.mesh = sm
		strip.material_override = visor_mat
		strip.position = Vector3(0.0, 0.22, 0.008)
		shield_root.add_child(strip)

		for trim_y in [-0.42, 0.42]:
			var trim := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.52, 0.055, 0.07)
			trim.mesh = tm
			trim.material_override = visor_mat
			trim.position = Vector3(0.0, float(trim_y), 0.0)
			shield_root.add_child(trim)


func _break_riot_shield() -> void:
	if _riot_shield != null and is_instance_valid(_riot_shield) and _riot_shield.visible:
		var burst_pos: Vector3 = _riot_shield.global_position
		_riot_shield.visible = false
		_spawn_shield_break_sparks(burst_pos)


func _spawn_shield_break_sparks(world_pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 22
	p.lifetime = 0.42
	p.direction = Vector3(0.0, 0.55, 0.6)
	p.spread = 85.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.initial_velocity_min = 2.8
	p.initial_velocity_max = 6.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.04, 0.04, 0.10)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.82, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.88, 1.0)
	mat.emission_energy_multiplier = 4.2
	spark_mesh.material = mat
	p.mesh = spark_mesh

	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(p)
	p.global_position = world_pos
	p.emitting = true

	var cleanup := get_tree().create_timer(0.75)
	cleanup.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func _spawn_landing_impact_ring() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.28
	tm.outer_radius = 0.44
	tm.rings = 12
	tm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.86, 0.88, 0.92, 0.82)
	mat.emission_enabled = true
	mat.emission = Color(0.70, 0.78, 0.90)
	mat.emission_energy_multiplier = 1.8
	ring.mesh = tm
	ring.material_override = mat
	ring.add_to_group("slice_cleanup")

	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(ring)
	ring.global_position = Vector3(global_position.x, 0.04, global_position.z)
	ring.scale = Vector3(0.35, 1.0, 0.35)

	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(2.4, 1.0, 2.4), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36)
	tw.chain().tween_callback(ring.queue_free)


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
	_b_rhand = _find_bone_by_keyword("righthand", "thumb")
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
				anim.track_set_key_value(t_idx, k, Vector3(first_pos.x, v.y, first_pos.z))


func _play_walk(random_offset: bool = false) -> void:
	if _anim_player and not _walk_anim.is_empty():
		_anim_player.speed_scale = clampf((move_speed * speed_multiplier) / 1.12, 0.35, 1.85)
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
	aura.light_energy = 2.6
	aura.omni_range = 4.6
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
		if not word_hints.is_empty():
			word_hints.remove_at(0)
		if word_queue.is_empty():
			_spawn_blood_burst(impact_pos, 36, 4.4)
			_trigger_death()
			return true
		else:
			word = word_queue[0]
			word_hint = word_hints[0] if not word_hints.is_empty() else ""
			typed_count = 0
			_spawn_blood_burst(impact_pos, 30, 4.0)
			_break_riot_shield()
			phase_broken.emit(self, word_queue.size())
			return false
	else:
		_spawn_blood_burst(impact_pos, 16, 3.0)
		if _anim_player and not _hit_anim.is_empty():
			_anim_player.play(_hit_anim, 0.05)
		return false


func apply_shotgun_blast(is_primary_target: bool) -> bool:
	if is_dead:
		return false
	var away := (global_position - _player_target)
	away.y = 0.0
	if away.length() > 0.01:
		global_position += away.normalized() * (1.15 if is_primary_target else 0.75)
	global_position.y = 0.0

	_recoil_energy = 1.25
	_recoil_side = -1.0 if randf() < 0.5 else 1.0
	_flash_timer = 0.14
	_set_damage_flash(true)
	_spawn_blood_burst(get_hit_world_position(), 28 if is_primary_target else 14, 4.8)

	if is_primary_target:
		# Instantly break current full word / Boss phase!
		word_queue.remove_at(0)
		if not word_hints.is_empty():
			word_hints.remove_at(0)
		if word_queue.is_empty():
			_trigger_death()
			return true
		else:
			word = word_queue[0]
			word_hint = word_hints[0] if not word_hints.is_empty() else ""
			typed_count = 0
			_break_riot_shield()
			phase_broken.emit(self, word_queue.size())
			return false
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
	_is_winding_up_cleaver = false
	_windup_timer = 0.0
	_throw_windup = 0.0
	_entrance_style = ""
	_entrance_timer = 0.0
	_reset_cleaver_blade_material()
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
			m.material_override = _flash_mat if on else _variant_mat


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

	var host_burst: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host_burst.add_child(p)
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
	var host_pool: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host_pool.add_child(pool)
	pool.global_position = Vector3(global_position.x, 0.010, global_position.z)
	pool.scale = Vector3(0.15, 1.0, 0.15)

	var tw := pool.create_tween()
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


func _lock_hips_xz() -> void:
	if _skeleton != null and _b_hips >= 0:
		var hp: Vector3 = _skeleton.get_bone_pose_position(_b_hips)
		_skeleton.set_bone_pose_position(_b_hips, Vector3(_hips_rest_pos.x, hp.y, _hips_rest_pos.z))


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
			var p1 := clampf(_death_timer / 0.26, 0.0, 1.0)
			var p2 := clampf((_death_timer - 0.14) / 0.44, 0.0, 1.0)
			var ease_fall := p2 * p2 * (3.0 - 2.0 * p2)

			if _skeleton:
				if _b_hips >= 0:
					var hpos := _hips_rest_pos
					_skeleton.set_bone_pose_position(_b_hips, Vector3(hpos.x, lerpf(hpos.y, hpos.y * 0.58, p1), hpos.z))
				_set_bone_rest_plus(_b_spine, Vector3(-18.0 * p1, _death_fall_side * 10.0, 0.0), delta * 12.0)
				_set_bone_rest_plus(_b_spine1, Vector3(-14.0 * p1, 0.0, _death_fall_side * 8.0), delta * 12.0)
				_set_bone_rest_plus(_b_head, Vector3(-32.0 * p1, _death_fall_side * 22.0, 12.0), delta * 14.0)
				_set_bone_rest_plus(_b_larm, Vector3(25.0, 10.0, 62.0), delta * 10.0)
				_set_bone_rest_plus(_b_lforearm, Vector3(15.0, 0.0, 15.0), delta * 10.0)
				_set_bone_rest_plus(_b_rarm, Vector3(25.0, -10.0, -62.0), delta * 10.0)
				_set_bone_rest_plus(_b_rforearm, Vector3(15.0, 0.0, -15.0), delta * 10.0)
				_set_bone_rest_plus(_b_lupleg, Vector3(-12.0 * p1, 0.0, 6.0), delta * 10.0)
				_set_bone_rest_plus(_b_lleg, Vector3(28.0 * p1, 0.0, 0.0), delta * 10.0)
				_set_bone_rest_plus(_b_rupleg, Vector3(8.0 * p1, 0.0, -8.0), delta * 10.0)
				_set_bone_rest_plus(_b_rleg, Vector3(16.0 * p1, 0.0, 0.0), delta * 10.0)

			_model_pivot.rotation_degrees = Vector3(
				lerpf(0.0, -86.0, ease_fall),
				_death_fall_side * 16.0 * ease_fall,
				_death_fall_side * 8.0 * ease_fall
			)
			var sink := clampf((_death_timer - 2.2) / 1.2, 0.0, 1.0)
			_model_pivot.position.y = lerpf(0.0, 0.09, ease_fall) - sink * 0.45
			if sink >= 1.0:
				visible = false
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		if _anim_player:
			_anim_player.speed_scale = 0.05
		_lock_hips_xz()
		return
	elif _anim_player and not _walk_anim.is_empty():
		var max_anim_speed: float = 2.25 if variant == "triad" else 1.85
		_anim_player.speed_scale = clampf((move_speed * speed_multiplier) / 1.12, 0.35, max_anim_speed)

	# Red-Eyed Alpha Boss crimson chest/vein heartbeat pulse while alive
	if is_alpha:
		_alpha_pulse_phase += delta * 4.2
		if _variant_mat != null and _variant_mat.emission_enabled:
			var pulse: float = 0.5 + 0.5 * sin(_alpha_pulse_phase)
			_variant_mat.emission_energy_multiplier = lerpf(1.8, 3.6, pulse)

	var flat_target := Vector3(_player_target.x, 0.0, _player_target.z)
	var to_player := flat_target - Vector3(global_position.x, 0.0, global_position.z)
	var dist := to_player.length()
	if dist > 0.05:
		look_at(flat_target, Vector3.UP, true)

	if _recoil_energy > 0.001:
		_recoil_energy = lerpf(_recoil_energy, 0.0, minf(1.0, delta * 11.5))
	if _attack_lunge > 0.001:
		_attack_lunge = lerpf(_attack_lunge, 0.0, minf(1.0, delta * 9.0))

	# Butcher & Alpha Boss 0.80s crimson cleaver windup telegraph -> throw!
	if _is_winding_up_cleaver:
		_windup_timer += delta * speed_multiplier
		var windup_t: float = clampf(_windup_timer / CLEAVER_WINDUP_DURATION, 0.0, 1.0)
		_throw_windup = sin(windup_t * PI * 0.5)
		if _cleaver_blade_mat != null:
			_cleaver_blade_mat.emission_enabled = true
			_cleaver_blade_mat.emission = Color(1.0, 0.12, 0.08)
			_cleaver_blade_mat.emission_energy_multiplier = 3.5 + sin(_windup_timer * 22.0) * 0.7
		if _windup_timer >= CLEAVER_WINDUP_DURATION:
			_is_winding_up_cleaver = false
			_windup_timer = 0.0
			_throw_cooldown = randf_range(5.2, 7.0)
			_reset_cleaver_blade_material()
			var origin := global_position + Vector3(0.0, target_height * 0.78, 0.0)
			threw_cleaver.emit(self, origin)
	else:
		if _throw_windup > 0.001:
			_throw_windup = lerpf(_throw_windup, 0.0, minf(1.0, delta * 9.5))
		if can_throw_cleaver and dist > 4.2 and dist < 13.5:
			_throw_cooldown -= delta * speed_multiplier
			if _throw_cooldown <= 0.0:
				_is_winding_up_cleaver = true
				_windup_timer = 0.0
				_throw_windup = 0.05
				if _cleaver_blade_mat != null:
					_cleaver_blade_mat.emission_enabled = true
					_cleaver_blade_mat.emission = Color(1.0, 0.12, 0.08)
					_cleaver_blade_mat.emission_energy_multiplier = 3.5
				cleaver_windup_started.emit(self)

	# Dramatic Entrance Handling ("drop_roof" / "side_ambush")
	var in_entrance: bool = (_entrance_timer > 0.0)
	var pivot_y: float = 0.0
	if in_entrance:
		_entrance_timer = maxf(0.0, _entrance_timer - delta)
		var ent_t: float = 1.0 - (_entrance_timer / maxf(0.01, _entrance_duration))
		if _entrance_style == "drop_roof":
			pivot_y = lerpf(5.2, 0.0, ent_t * ent_t)
			if _entrance_timer <= 0.0:
				_entrance_style = ""
				pivot_y = 0.0
				_spawn_landing_impact_ring()
				landed_heavy.emit(self)
		elif _entrance_style == "side_ambush":
			var ease_out: float = 1.0 - (1.0 - ent_t) * (1.0 - ent_t)
			global_position = _ambush_start_pos.lerp(_ambush_target_pos, ease_out)
			if _entrance_timer <= 0.0:
				_entrance_style = ""
				global_position = _ambush_target_pos

	global_position.y = 0.0
	_model_pivot.position = Vector3(0.0, pivot_y, 0.0)
	_model_pivot.rotation_degrees = Vector3.ZERO

	_twitch_phase += delta * (5.2 if (variant == "triad" or variant == "crawler") else 3.8) * speed_multiplier
	_stride_phase += delta * (11.5 if variant == "triad" else (9.2 if variant == "crawler" else 5.0)) * speed_multiplier
	if _skeleton:
		_lock_hips_xz()
		var twitch := sin(_twitch_phase) * 6.5 + sin(_twitch_phase * 2.7) * 3.8
		var is_triad: bool = (variant == "triad")
		var is_crawler: bool = (variant == "crawler")
		var archetype_hunch: float = 42.0 if is_crawler else (28.0 if is_triad else 0.0)
		var archetype_sway: float = sin(_stride_phase) * (9.0 if is_crawler else 7.5) if (is_triad or is_crawler) else 0.0
		var archetype_head_lift: float = -28.0 if is_crawler else (-14.0 if is_triad else 0.0)

		_add_bone_rot(_b_head, Vector3(archetype_head_lift - 22.0 * _recoil_energy, _recoil_side * 16.0 * _recoil_energy, twitch))
		_add_bone_rot(_b_neck, Vector3((archetype_head_lift * 0.45) - 14.0 * _recoil_energy, _recoil_side * 8.0 * _recoil_energy, 0.0))

		var spine_pitch := archetype_hunch - 24.0 * _recoil_energy + 22.0 * _attack_lunge - 18.0 * _throw_windup
		var spine_yaw := _recoil_side * 12.0 * _recoil_energy - 14.0 * _throw_windup + archetype_sway
		_add_bone_rot(_b_spine, Vector3(spine_pitch * 0.45, spine_yaw * 0.55, archetype_sway * 0.35))
		_add_bone_rot(_b_spine1, Vector3(spine_pitch * 0.55, spine_yaw * 0.45, -archetype_sway * 0.25))

		if _throw_windup > 0.02:
			_add_bone_rot(_b_rarm, Vector3(-84.0 * _throw_windup, -14.0 * _throw_windup, -28.0 * _throw_windup))
			_add_bone_rot(_b_rforearm, Vector3(-30.0 * _throw_windup, 0.0, -14.0 * _throw_windup))
		elif is_triad:
			var sprint_blend: float = 1.0 - clampf(_recoil_energy * 0.65, 0.0, 0.65)
			var pump: float = sin(_stride_phase) * sprint_blend
			_add_bone_rot(_b_larm, Vector3((18.0 + pump * 36.0) * sprint_blend, 14.0 * sprint_blend, 22.0 * sprint_blend))
			_add_bone_rot(_b_lforearm, Vector3((-46.0 - maxf(0.0, pump) * 20.0) * sprint_blend, 0.0, 16.0 * sprint_blend))
			_add_bone_rot(_b_rarm, Vector3((18.0 - pump * 36.0) * sprint_blend, -14.0 * sprint_blend, -22.0 * sprint_blend))
			_add_bone_rot(_b_rforearm, Vector3((-46.0 - maxf(0.0, -pump) * 20.0) * sprint_blend, 0.0, -16.0 * sprint_blend))
		elif is_crawler:
			var stalk_blend: float = 1.0 - clampf(_recoil_energy * 0.65, 0.0, 0.65)
			var claw: float = sin(_stride_phase) * stalk_blend
			_add_bone_rot(_b_larm, Vector3((-34.0 + claw * 28.0) * stalk_blend, 12.0 * stalk_blend, 18.0 * stalk_blend))
			_add_bone_rot(_b_lforearm, Vector3((-28.0 - claw * 16.0) * stalk_blend, 0.0, 12.0 * stalk_blend))
			_add_bone_rot(_b_rarm, Vector3((-34.0 - claw * 28.0) * stalk_blend, -12.0 * stalk_blend, -18.0 * stalk_blend))
			_add_bone_rot(_b_rforearm, Vector3((-28.0 + claw * 16.0) * stalk_blend, 0.0, -12.0 * stalk_blend))
		elif _recoil_energy > 0.02:
			if _recoil_side > 0.0:
				_add_bone_rot(_b_rarm, Vector3(-28.0 * _recoil_energy, 0.0, -18.0 * _recoil_energy))
			else:
				_add_bone_rot(_b_larm, Vector3(-28.0 * _recoil_energy, 0.0, 18.0 * _recoil_energy))

	if in_entrance:
		return

	var recoil_slow := 1.0 - clampf(_recoil_energy * 0.85, 0.0, 0.85)
	var windup_slow := 0.35 if _is_winding_up_cleaver else 1.0
	if dist > 1.75:
		var fwd_dir: Vector3 = to_player.normalized()
		var step_vec: Vector3 = fwd_dir * (move_speed * speed_multiplier * recoil_slow * windup_slow)
		if variant == "crawler":
			_crawler_weave_phase += delta * 5.2 * speed_multiplier
			var right_dir := Vector3(-fwd_dir.z, 0.0, fwd_dir.x)
			var weave_amp: float = clampf((dist - 1.9) / 2.2, 0.0, 1.0)
			step_vec += right_dir * (cos(_crawler_weave_phase) * 2.15 * _crawler_weave_dir * weave_amp * speed_multiplier * recoil_slow)
		global_position += step_vec * delta
		global_position.y = 0.0
		if is_alpha:
			_alpha_stomp_timer -= delta * speed_multiplier
			if _alpha_stomp_timer <= 0.0:
				_alpha_stomp_timer = ALPHA_STOMP_INTERVAL
				alpha_stomped.emit(self)
	else:
		_attack_cooldown -= delta * speed_multiplier
		if _attack_cooldown <= 0.0:
			_attack_cooldown = 1.65
			_attack_lunge = 1.0
			if _anim_player and not _attack_anim.is_empty():
				_anim_player.play(_attack_anim, 0.08)
			reached_player.emit(self)
