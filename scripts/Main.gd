extends Node3D
class_name Main

## Expanded 5-Beat Mong Kok Neon Rainy Alley 3D Arcade Stage:
## - Beat 1: Alley Entrance past HK Red Taxi (warm-up 2 walkers)
## - Beat 2: Mid-Alley Ambush + Interactive Explosive LPG Gas Tank ("BOOM" clears all!)
## - Beat 3: Automatic 90-degree corner sweep under flickering pink "桑拿夜市" neon
## - Beat 4: Hostage Rescue Crisis (save crouching HK citizen within 10s -> +1 HP & +500!)
## - Beat 5: Quarantine Dead-End Showdown -> 2 Guards + 3-Phase Red-Eyed Alpha Boss!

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

# Interactive LPG Gas Tank ("BOOM") state in Beat 2
var _lpg_available: bool = false
var _lpg_locked: bool = false
var _lpg_word: String = "BOOM"
var _lpg_typed: int = 0

# Hostage Rescue Event state in Beat 4
var _hostage_active: bool = false
var _hostage_timer: float = 0.0
var _hostage_saved: bool = false

var _hp: int = 5
const MAX_HP := 5
var _score: int = 0
var _combo: int = 0
var _max_combo: int = 0
var _hits: int = 0
var _misses: int = 0
var _elapsed: float = 0.0
var _slowmo_timer: float = 0.0

const BEATS := [
	{
		"name": "BEAT 1/5 旺角霓虹巷口",
		"banner": "進入旺角後巷 — 警戒！",
		"rail_ratio": 0.16,
		"speed": 3.5,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(0.85, 0.0, -14.2), "words": ["NEON"], "name": "旺角喪屍", "speed": 1.10, "height": 1.82, "alpha": false},
			{"pos": Vector3(-0.75, 0.0, -17.4), "words": ["TAXI"], "name": "的士屍客", "speed": 1.02, "height": 1.84, "alpha": false},
		],
	},
	{
		"name": "BEAT 2/5 冷巷垃圾房伏擊",
		"banner": "發現紅石油氣罐 — 打 BOOM 可引爆秒殺！",
		"rail_ratio": 0.36,
		"speed": 3.6,
		"lpg": true,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(-0.6, 0.0, -21.2), "words": ["SHADOW"], "name": "冷巷狂屍", "speed": 1.25, "height": 1.84, "alpha": false},
			{"pos": Vector3(0.95, 0.0, -23.0), "words": ["CLAW"], "name": "垃圾房喪屍", "speed": 1.32, "height": 1.80, "alpha": false},
		],
	},
	{
		"name": "BEAT 3/5 90° 桑拿夜市轉角",
		"banner": "90° 右轉角 — 喪屍撲出！",
		"rail_ratio": 0.68,
		"speed": 4.0,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(12.2, 0.0, -23.0), "words": ["ALLEY"], "name": "疾走喪屍", "speed": 1.48, "height": 1.78, "alpha": false},
			{"pos": Vector3(15.6, 0.0, -25.1), "words": ["FLASH"], "name": "夜巷遊魂", "speed": 1.22, "height": 1.85, "alpha": false},
		],
	},
	{
		"name": "BEAT 4/5 人質危機事件",
		"banner": "⚠ 人質危機：10 秒內清場救出市民！",
		"rail_ratio": 0.80,
		"speed": 3.8,
		"lpg": false,
		"hostage": true,
		"spawns": [
			{"pos": Vector3(16.8, 0.0, -24.8), "words": ["RESCUE"], "name": "追擊狂屍", "speed": 1.30, "height": 1.84, "alpha": false},
			{"pos": Vector3(19.2, 0.0, -23.2), "words": ["SAVIOR"], "name": "暗巷腐屍", "speed": 1.20, "height": 1.82, "alpha": false},
		],
	},
	{
		"name": "BEAT 5/5 封鎖疫區屍王決戰",
		"banner": "⚠ 紅眼屍王現身 — 連破 3 階段弱點！",
		"rail_ratio": 0.96,
		"speed": 3.6,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(23.5, 0.0, -22.7), "words": ["BLOOD"], "name": "疫區喪屍", "speed": 1.22, "height": 1.82, "alpha": false},
			{"pos": Vector3(24.3, 0.0, -25.4), "words": ["RAIN"], "name": "雨夜腐屍", "speed": 1.26, "height": 1.80, "alpha": false},
			{"pos": Vector3(25.6, 0.0, -24.1), "words": ["KOWLOON", "DEADTYPE", "NIGHTMARE"], "name": "紅眼屍王", "speed": 0.92, "height": 2.15, "alpha": true},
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
	for node in get_tree().get_nodes_in_group("slice_cleanup"):
		if is_instance_valid(node):
			node.queue_free()
	_active_zombies.clear()
	_locked_zombie = null
	_lpg_available = false
	_lpg_locked = false
	_lpg_typed = 0
	_hostage_active = false
	_hostage_timer = 0.0
	hud.set_event_hint("")


func _start_slice() -> void:
	Engine.time_scale = 1.0
	_slowmo_timer = 0.0
	_clear_dynamic()
	alley.reset_interactive_props()

	_hp = MAX_HP
	_score = 0
	_combo = 0
	_max_combo = 0
	_hits = 0
	_misses = 0
	_elapsed = 0.0
	_beat_index = 0
	_hostage_saved = false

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
	_lpg_available = false
	_lpg_locked = false
	_lpg_typed = 0
	_hostage_active = false
	alley.show_hostage(beat["hostage"])
	hud.set_event_hint("")
	rig.clear_focus_target()
	rig.advance_to_ratio(beat["rail_ratio"], beat["speed"])
	hud.show_banner(beat["banner"], 2.2, Color(0.25, 0.94, 1.0))


func _spawn_beat_zombies(idx: int) -> void:
	var beat: Dictionary = BEATS[idx]
	_lpg_available = beat["lpg"] and not alley.lpg_exploded
	_lpg_locked = false
	_lpg_typed = 0

	if beat["hostage"]:
		_hostage_active = true
		_hostage_timer = 10.5
		alley.show_hostage(true)

	var spawns: Array = beat["spawns"]
	for spec in spawns:
		var z := Zombie3D.new()
		z.setup(spec["words"], spec["name"], spec["speed"], spec["height"], spec["alpha"])
		dynamic_root.add_child(z)
		z.global_position = spec["pos"]
		z.set_player_position(rig.get_player_world_position())
		z.reached_player.connect(_on_zombie_attack)
		z.phase_broken.connect(_on_boss_phase_broken)
		z.died.connect(_on_zombie_died)
		_active_zombies.append(z)

	audio.play_sfx("groan", -3.0, 0.15)
	_select_nearest_zombie()
	_state = State.COMBAT


func _select_nearest_zombie() -> void:
	if _lpg_locked:
		for z in _active_zombies:
			if is_instance_valid(z):
				z.set_locked(false)
		return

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

	# 1. If currently locked onto LPG Gas Tank ("BOOM")
	if _lpg_locked and _lpg_available:
		if _lpg_word.substr(_lpg_typed, 1) == key:
			_handle_lpg_hit()
			return
		else:
			_register_miss()
			return

	_select_nearest_zombie()
	if _locked_zombie == null:
		return

	# 2. Check locked zombie first; if 0 letters typed, allow instant lock switch to LPG ("B") or another zombie!
	var target := _locked_zombie
	if target.get_next_letter() != key:
		if target.typed_count == 0:
			# Priority check: switch to Explosive LPG Gas Tank ("BOOM")!
			if _lpg_available and _lpg_word.substr(0, 1) == key:
				_lpg_locked = true
				_lpg_typed = 0
				_locked_zombie.set_locked(false)
				_handle_lpg_hit()
				return

			var switched: Zombie3D = null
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
				_register_miss()
				return
		else:
			_register_miss()
			return

	# 3. Valid shot on Zombie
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
		_score += 400 if target.is_alpha else 150
		audio.play_sfx("kill", 0.0, 0.05)
		rig.add_shake(0.45 if target.is_alpha else 0.24)
		hud.show_banner("爆頭擊殺！+%d" % (400 if target.is_alpha else 150), 0.9, Color(1.0, 0.85, 0.22))
		if target.is_alpha:
			Engine.time_scale = 0.32
			_slowmo_timer = 0.65
	else:
		audio.play_sfx("hit", -3.0, 0.08)


func _handle_lpg_hit() -> void:
	_hits += 1
	_combo += 1
	_max_combo = maxi(_max_combo, _combo)
	_score += 60 + _combo * 10
	_lpg_typed += 1

	var lpg_pos := alley.get_lpg_world_position()
	rig.fire_at(lpg_pos)
	audio.play_sfx("gunshot", -1.5, 0.07)

	if _lpg_typed >= _lpg_word.length():
		_lpg_available = false
		_lpg_locked = false
		_score += 500
		alley.trigger_lpg_explosion()
		audio.play_sfx("explosion", 1.0, 0.05)
		rig.add_shake(0.85)
		Engine.time_scale = 0.42
		_slowmo_timer = 0.42
		hud.show_banner("石油氣罐引爆！全場秒殺 +500", 1.8, Color(1.0, 0.62, 0.14))
		# Blast every active zombie in Beat 2!
		var victims := _active_zombies.duplicate()
		for z in victims:
			if is_instance_valid(z) and not z.is_dead:
				z.force_explode_kill(lpg_pos)


func _register_miss() -> void:
	_misses += 1
	_combo = 0
	audio.play_sfx("wrong", -2.0, 0.04)
	hud.flash_wrong_key()


func _on_boss_phase_broken(_z: Zombie3D, remaining: int) -> void:
	_score += 250
	audio.play_sfx("kill", -1.0, 0.08)
	rig.add_shake(0.40)
	Engine.time_scale = 0.45
	_slowmo_timer = 0.32
	hud.show_banner("屍王弱點破防！仲剩 %d 階段 +250" % remaining, 1.3, Color(1.0, 0.42, 0.25))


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
		_lpg_available = false
		_lpg_locked = false

		# Hostage rescue bonus!
		if _hostage_active and _hostage_timer > 0.0:
			_hostage_active = false
			_hostage_saved = true
			_hp = mini(MAX_HP, _hp + 1)
			_score += 500
			audio.play_sfx("rescue", 0.0, 0.02)
			hud.show_banner("市民成功獲救！回血 +1 ♥  +500 分", 1.8, Color(0.22, 1.0, 0.72))

		var next_beat := _beat_index + 1
		if next_beat >= BEATS.size():
			var t := get_tree().create_timer(1.2, true, false, true)
			t.timeout.connect(func():
				if _state != State.ENDED:
					_finish_slice(true)
			)
		else:
			var t := get_tree().create_timer(0.75)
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
	hud.show_end_screen(victory, _score, acc, wpm, _max_combo, _elapsed, _hostage_saved)


func _process(delta: float) -> void:
	if _slowmo_timer > 0.0:
		var real_dt := delta / maxf(0.05, Engine.time_scale)
		_slowmo_timer -= real_dt
		if _slowmo_timer <= 0.0:
			Engine.time_scale = 1.0

	if _state == State.TITLE or _state == State.ENDED:
		return

	_elapsed += delta

	var player_pos := rig.get_player_world_position()
	for z in _active_zombies:
		if is_instance_valid(z) and not z.is_dead:
			z.set_player_position(player_pos)

	if _hostage_active:
		_hostage_timer = maxf(0.0, _hostage_timer - delta)
		if _hostage_timer <= 0.0:
			_hostage_active = false
			alley.show_hostage(false)
			hud.show_banner("人質未能獲救！繼續前進！", 1.5, Color(1.0, 0.35, 0.35))

	if _state == State.ADVANCING:
		if not rig.is_moving():
			_spawn_beat_zombies(_beat_index)
	elif _state == State.COMBAT:
		_select_nearest_zombie()
		if _lpg_locked and _lpg_available:
			rig.set_focus_target(alley.get_lpg_world_position())
		elif _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
			rig.set_focus_target(_locked_zombie.get_hit_world_position())
		else:
			rig.clear_focus_target()

	# Special event hint bar
	if _state == State.COMBAT and _lpg_available:
		hud.set_event_hint("⚠ 隨時打 BOOM 引爆紅石油氣罐秒殺全場！")
	elif _state == State.COMBAT and _hostage_active:
		hud.set_event_hint("⚠ 救人倒數 %.1f 秒 — 清場回 +1 ♥！" % _hostage_timer)
	else:
		hud.set_event_hint("")

	# Build target & secondary queue display
	var other_words: Array[String] = []
	if _lpg_available and not _lpg_locked:
		other_words.append("BOOM(引爆)")
	for z in _active_zombies:
		if is_instance_valid(z) and not z.is_dead and (z != _locked_zombie or _lpg_locked):
			other_words.append(z.word)

	var phase_title: String = BEATS[mini(_beat_index, BEATS.size() - 1)]["name"]
	hud.update_stats(_hp, MAX_HP, _score, _combo, phase_title, _elapsed)

	if _state == State.COMBAT and _lpg_locked and _lpg_available:
		hud.update_target_display("紅石油氣罐", _lpg_word, _lpg_typed, 0.0, true, 1, other_words)
	elif _state == State.COMBAT and _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
		hud.update_target_display(
			_locked_zombie.display_name,
			_locked_zombie.word,
			_locked_zombie.typed_count,
			_locked_zombie.get_distance_to_player(),
			false,
			_locked_zombie.get_remaining_phases(),
			other_words
		)
	else:
		hud.update_target_display("", "", 0, 0.0, false, 1, [])
