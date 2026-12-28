extends Node3D
class_name Main

## Orchestrates the 30-Second Mong Kok Neon Rainy Alley 3D Vertical Slice:
## - Beat 1 (0-10s): Narrow alley advance past HK Red Taxi -> 2 Mong Kok Walkers
## - Beat 2 (10-20s): Automatic 90-degree corner sweep -> 2 Corner Ambushers (Sprinter + Walker)
## - Beat 3 (20-30s): Quarantine dead-end showdown -> 2 Walkers + 1 Crimson-Eyed Alpha Zombie

enum State { TITLE, ADVANCING, COMBAT, ENDED }

var alley: MongKokAlley
var rig: RailCameraRig
var hud: TypingHUD
var audio: AudioManager
var dynamic_root: Node3D

var _state: State = State.TITLE
var _beat_index: int = 0
var _active_zombies: Array[Zombie3D] = []
var _locked_zombie: Zombie3D = null

var _hp: int = 5
const MAX_HP := 5
var _score: int = 0
var _combo: int = 0
var _max_combo: int = 0
var _hits: int = 0
var _misses: int = 0
var _elapsed: float = 0.0
var _slowmo_timer: float = 0.0

# Curated 3-beat Mong Kok vertical slice choreography
const BEATS := [
	{
		"name": "BEAT 1/3 旺角霓虹巷口",
		"banner": "進入旺角後巷 — 警戒！",
		"rail_ratio": 0.20,
		"speed": 3.4,
		"spawns": [
			{"pos": Vector3(0.85, 0.0, -15.5), "word": "NEON", "name": "旺角喪屍", "speed": 1.15, "height": 1.82, "alpha": false},
			{"pos": Vector3(-0.75, 0.0, -18.8), "word": "TAXI", "name": "的士屍客", "speed": 1.05, "height": 1.84, "alpha": false},
		],
	},
	{
		"name": "BEAT 2/3 90° 窄巷轉角突襲",
		"banner": "前面右轉角 — 有喪屍衝出！",
		"rail_ratio": 0.72,
		"speed": 3.8,
		"spawns": [
			{"pos": Vector3(13.8, 0.0, -23.0), "word": "ALLEY", "name": "疾走喪屍", "speed": 1.55, "height": 1.78, "alpha": false},
			{"pos": Vector3(17.2, 0.0, -25.1), "word": "FLASH", "name": "夜巷遊魂", "speed": 1.25, "height": 1.85, "alpha": false},
		],
	},
	{
		"name": "BEAT 3/3 封鎖疫區死巷決戰",
		"banner": "⚠ 死巷警報：紅眼屍王現身！",
		"rail_ratio": 0.94,
		"speed": 3.6,
		"spawns": [
			{"pos": Vector3(23.8, 0.0, -22.7), "word": "BLOOD", "name": "疫區喪屍", "speed": 1.25, "height": 1.82, "alpha": false},
			{"pos": Vector3(24.5, 0.0, -25.4), "word": "RAIN", "name": "雨夜腐屍", "speed": 1.32, "height": 1.80, "alpha": false},
			{"pos": Vector3(25.8, 0.0, -24.1), "word": "KOWLOON", "name": "紅眼屍王", "speed": 1.08, "height": 2.12, "alpha": true},
		],
	},
]


func _ready() -> void:
	audio = AudioManager.new()
	add_child(audio)

	alley = MongKokAlley.new()
	add_child(alley)
	alley.lightning_struck.connect(_on_lightning)

	rig = RailCameraRig.new()
	add_child(rig)

	dynamic_root = Node3D.new()
	add_child(dynamic_root)

	hud = TypingHUD.new()
	add_child(hud)
	hud.start_requested.connect(_start_slice)
	hud.restart_requested.connect(_start_slice)
	hud.letter_pressed.connect(_on_letter_pressed)


func _on_lightning() -> void:
	audio.play_sfx("thunder", -6.0, 0.12)


func _clear_dynamic() -> void:
	for child in dynamic_root.get_children():
		child.queue_free()
	# Clean up any blood pools spawned in scene root during previous run
	for node in get_tree().get_nodes_in_group("slice_cleanup"):
		if is_instance_valid(node):
			node.queue_free()
	_active_zombies.clear()
	_locked_zombie = null


func _start_slice() -> void:
	Engine.time_scale = 1.0
	_slowmo_timer = 0.0
	_clear_dynamic()

	_hp = MAX_HP
	_score = 0
	_combo = 0
	_max_combo = 0
	_hits = 0
	_misses = 0
	_elapsed = 0.0
	_beat_index = 0

	hud.hide_overlays()
	rig.reset_to_start()
	_begin_beat(0)


func _begin_beat(idx: int) -> void:
	if idx >= BEATS.size():
		_finish_slice(true)
		return

	_beat_index = idx
	var beat: Dictionary = BEATS[idx]
	_state = State.ADVANCING
	rig.clear_focus_target()
	rig.advance_to_ratio(beat["rail_ratio"], beat["speed"])
	hud.show_banner(beat["banner"], 2.0, Color(0.25, 0.94, 1.0))


func _spawn_beat_zombies(idx: int) -> void:
	var beat: Dictionary = BEATS[idx]
	var spawns: Array = beat["spawns"]
	for spec in spawns:
		var z := Zombie3D.new()
		z.setup(spec["word"], spec["name"], spec["speed"], spec["height"], spec["alpha"])
		dynamic_root.add_child(z)
		z.global_position = spec["pos"]
		z.set_player_position(rig.get_player_world_position())
		z.reached_player.connect(_on_zombie_attack)
		z.died.connect(_on_zombie_died)
		_active_zombies.append(z)

	audio.play_sfx("groan", -3.0, 0.15)
	_select_nearest_zombie()
	_state = State.COMBAT


func _select_nearest_zombie() -> void:
	if _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
		_locked_zombie.set_locked(true)
		return

	var best: Zombie3D = null
	var best_dist := 9999.0
	for z in _active_zombies:
		if not is_instance_valid(z) or z.is_dead:
			continue
		var d := z.get_distance_to_player()
		if d < best_dist:
			best_dist = d
			best = z

	for z in _active_zombies:
		if is_instance_valid(z):
			z.set_locked(z == best)
	_locked_zombie = best


func _on_letter_pressed(ch: String) -> void:
	if _state != State.COMBAT:
		return

	var key := ch.to_upper()
	_select_nearest_zombie()
	if _locked_zombie == null:
		return

	# Check locked zombie first; if not matching & no letters typed yet, allow switching lock by starting letter!
	var target := _locked_zombie
	if target.get_next_letter() != key:
		var switched: Zombie3D = null
		if target.typed_count == 0:
			for z in _active_zombies:
				if is_instance_valid(z) and not z.is_dead and z.get_next_letter() == key:
					switched = z
					break
		if switched != null:
			_locked_zombie.set_locked(false)
			_locked_zombie = switched
			_locked_zombie.set_locked(true)
			target = switched
		else:
			# Wrong key pressed
			_misses += 1
			_combo = 0
			audio.play_sfx("wrong", -2.0, 0.04)
			hud.flash_wrong_key()
			return

	# Correct letter -> fire 3D pistol + muzzle light + bullet tracer + zombie hit stagger & blood FX!
	_hits += 1
	_combo += 1
	_max_combo = maxi(_max_combo, _combo)
	_score += 50 + _combo * 10

	var is_final_letter := (target.typed_count + 1) >= target.word.length()
	var aim_pos := target.get_head_world_position() if is_final_letter else target.get_hit_world_position()
	rig.fire_at(aim_pos)
	audio.play_sfx("gunshot", -1.5, 0.07)

	var killed := target.apply_letter_hit()
	if killed:
		_score += 300 if target.is_alpha else 150
		audio.play_sfx("kill", 0.0, 0.05)
		rig.add_shake(0.38 if target.is_alpha else 0.24)
		hud.show_banner("HEADSHOT! +%d" % (300 if target.is_alpha else 150), 0.9, Color(1.0, 0.85, 0.22))
		# Cinematic slow-motion punch on final Alpha kill!
		if target.is_alpha:
			Engine.time_scale = 0.35
			_slowmo_timer = 0.55
	else:
		audio.play_sfx("hit", -3.0, 0.08)


func _on_zombie_attack(z: Zombie3D) -> void:
	if _state != State.COMBAT or not is_instance_valid(z) or z.is_dead:
		return
	_hp = maxi(0, _hp - 1)
	_combo = 0
	audio.play_sfx("hurt", 0.0, 0.08)
	hud.flash_hurt()
	rig.add_shake(0.65)
	if _hp <= 0:
		_finish_slice(false)


func _on_zombie_died(z: Zombie3D) -> void:
	if _locked_zombie == z:
		_locked_zombie = null
	_select_nearest_zombie()

	var any_alive := false
	for item in _active_zombies:
		if is_instance_valid(item) and not item.is_dead:
			any_alive = true
			break

	if not any_alive and _state == State.COMBAT:
		_active_zombies.clear()
		var next_beat := _beat_index + 1
		if next_beat >= BEATS.size():
			# Short dramatic pause after final kill before Mission Clear overlay
			var t := get_tree().create_timer(1.15, true, false, true)
			t.timeout.connect(func():
				if _state != State.ENDED:
					_finish_slice(true)
			)
		else:
			var t := get_tree().create_timer(0.65)
			t.timeout.connect(func():
				if _state == State.COMBAT:
					_begin_beat(next_beat)
			)


func _finish_slice(victory: bool) -> void:
	Engine.time_scale = 1.0
	_state = State.ENDED
	rig.clear_focus_target()
	var total_keys := _hits + _misses
	var acc := (float(_hits) / float(total_keys) * 100.0) if total_keys > 0 else 100.0
	var minutes := maxf(0.05, _elapsed / 60.0)
	var wpm := (float(_hits) / 5.0) / minutes
	hud.show_end_screen(victory, _score, acc, wpm, _max_combo, _elapsed)


func _process(delta: float) -> void:
	# Recover from cinematic kill slow-mo using unscaled real delta
	if _slowmo_timer > 0.0:
		var real_dt := delta / maxf(0.05, Engine.time_scale)
		_slowmo_timer -= real_dt
		if _slowmo_timer <= 0.0:
			Engine.time_scale = 1.0

	if _state == State.TITLE or _state == State.ENDED:
		return

	_elapsed += delta

	# Keep zombies updated with live player position
	var player_pos := rig.get_player_world_position()
	for z in _active_zombies:
		if is_instance_valid(z) and not z.is_dead:
			z.set_player_position(player_pos)

	if _state == State.ADVANCING:
		if not rig.is_moving():
			_spawn_beat_zombies(_beat_index)
	elif _state == State.COMBAT:
		_select_nearest_zombie()
		if _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
			rig.set_focus_target(_locked_zombie.get_hit_world_position())
		else:
			rig.clear_focus_target()

	var other_words: Array[String] = []
	for z in _active_zombies:
		if is_instance_valid(z) and not z.is_dead and z != _locked_zombie:
			other_words.append(z.word)

	var phase_title: String = BEATS[mini(_beat_index, BEATS.size() - 1)]["name"]
	hud.update_stats(_hp, MAX_HP, _score, _combo, phase_title, _elapsed)
	hud.update_target_display(_locked_zombie, other_words)
