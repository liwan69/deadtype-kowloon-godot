extends Node3D
class_name Main

## v5.0 Chapter 1 — Full 8-Beat Mong Kok & Kowloon Wet Market Arcade Stage (~2.5 min):
## - 6 distinct HK zombie archetypes (walker, bloody butcher, triad sprinter, riot armor, toxic crawler, red-eyed alpha boss)
## - 4 cinematic entrance styles (ground, drop_roof, side_ambush, delayed mid-wave reinforcement)
## - 2 relocatable interactive red LPG tanks (Beat 2 & Beat 7) + Hostage rescue (Beat 5)
## - Spinning 3D Butcher Cleaver mid-air interception ("CUT"/"CHOP"/"DUCK")
## - HK-870 1-Tap Shotgun Blast (3 shells + 1 refill per beat) + Combo x15 Bullet-Time!
## - Dual Word Dictionary Mode (English Arcade vs Hong Kong Cantonese Jyutping with meanings!)

enum State { TITLE, ADVANCING, COMBAT, ENDED }

var alley: MongKokAlley
var rig: RailCameraRig
var hud: TypingHUD
var audio: AudioManager
var dynamic_root: Node3D

var _state: State = State.TITLE
var _beat_index: int = 0
var _active_zombies: Array[Zombie3D] = []
var _active_projectiles: Array[Projectile3D] = []
var _pending_spawns: Array[Dictionary] = []
var _locked_zombie: Zombie3D = null
var _locked_proj: Projectile3D = null

var _use_cantonese_dict: bool = false
var _shotgun_shells: int = 3
const MAX_SHELLS := 5
var _bullet_time_ttl: float = 0.0

var _lpg_available: bool = false
var _lpg_locked: bool = false
var _lpg_word: String = "BOOM"
var _lpg_typed: int = 0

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
var _parries: int = 0
var _elapsed: float = 0.0
var _slowmo_timer: float = 0.0

const CLEAVER_WORDS_EN := [
	{"w": "CUT", "h": "截擊"},
	{"w": "DUCK", "h": "閃避"},
	{"w": "CHOP", "h": "斬飛"},
	{"w": "STOP", "h": "攔截"},
]

const CLEAVER_WORDS_HK := [
	{"w": "DOU", "h": "刀"},
	{"w": "ZAM", "h": "斬"},
	{"w": "DING", "h": "頂住"},
	{"w": "SHIM", "h": "閃"},
]

const BEATS := [
	{
		"name": "BEAT 1/8 砵蘭街紅的士巷口",
		"radio_speaker": "陳Sir • HK-AMS 總部",
		"radio_line": "阿傑，砵蘭街已經封鎖！前面紅的士仲閃緊死火燈，小心車後面有古惑仔狂屍衝出嚟！",
		"rail_ratio": 0.06,
		"speed": 3.6,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(0.85, 0.0, -11.8), "en": ["NEON"], "hk": ["MONGKOK"], "hk_h": ["旺角"], "name": "旺角喪屍", "speed": 1.08, "height": 1.82, "variant": "walker", "entrance": "ground"},
			{"pos": Vector3(-0.65, 0.0, -14.2), "en": ["TAXI"], "hk": ["DIKSI"], "hk_h": ["的士"], "name": "古惑仔狂屍", "speed": 1.16, "height": 1.84, "variant": "triad", "entrance": "side_ambush", "side_offset": Vector3(-2.3, 0.0, 0.0)},
		],
	},
	{
		"name": "BEAT 2/8 燒味檔口石油氣伏擊",
		"radio_speaker": "阿玲 • 情報支援",
		"radio_line": "燒味檔有血染豬肉佬同天台獵手伏擊！旁邊紅石油氣罐打 BOOM 可以一嘢炸晒佢哋！",
		"rail_ratio": 0.16,
		"speed": 3.7,
		"lpg": true,
		"lpg_pos": Vector3(1.55, 0.0, -14.2),
		"hostage": false,
		"spawns": [
			{"pos": Vector3(-0.55, 0.0, -18.8), "en": ["CLEAVE"], "hk": ["SIUYUK"], "hk_h": ["燒肉佬"], "name": "血染豬肉佬", "speed": 1.12, "height": 1.92, "variant": "butcher", "entrance": "ground"},
			{"pos": Vector3(0.95, 0.0, -20.6), "en": ["GRIP"], "hk": ["DIMSUM"], "hk_h": ["點心"], "name": "冷巷喪屍", "speed": 1.22, "height": 1.80, "variant": "walker", "entrance": "side_ambush", "side_offset": Vector3(2.2, 0.0, 0.0)},
			{"pos": Vector3(0.10, 0.0, -17.4), "en": ["LEAP"], "hk": ["TIU"], "hk_h": ["飛撲"], "name": "天台獵手", "speed": 1.55, "height": 1.52, "variant": "crawler", "entrance": "drop_roof", "delay": 2.0},
		],
	},
	{
		"name": "BEAT 3/8 金龍冰室爆門突襲",
		"radio_speaker": "陳Sir • HK-AMS 總部",
		"radio_line": "左邊金龍冰室鐵閘被撞爆！有高速爬行屍同天台空降喪屍，唔好俾佢哋埋身！",
		"rail_ratio": 0.24,
		"speed": 3.8,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(-0.75, 0.0, -22.2), "en": ["FANG"], "hk": ["BINGSAT"], "hk_h": ["冰室"], "name": "冰室爬行屍", "speed": 1.52, "height": 1.52, "variant": "crawler", "entrance": "side_ambush", "side_offset": Vector3(-2.4, 0.0, 0.0)},
			{"pos": Vector3(0.95, 0.0, -23.8), "en": ["CAFE"], "hk": ["NAICHA"], "hk_h": ["奶茶"], "name": "旺角古惑仔", "speed": 1.32, "height": 1.84, "variant": "triad", "entrance": "ground"},
			{"pos": Vector3(0.0, 0.0, -24.6), "en": ["ROOF"], "hk": ["TINTOI"], "hk_h": ["天台"], "name": "空降喪屍", "speed": 1.18, "height": 1.82, "variant": "walker", "entrance": "drop_roof", "delay": 1.8},
		],
	},
	{
		"name": "BEAT 4/8 90° 桑拿夜市飛刀伏擊",
		"radio_speaker": "陳Sir • HK-AMS 總部",
		"radio_line": "轉右入桑拿夜市暗巷！棚架上面有爬行屍跳落嚟，豬肉佬仲會掟菜刀，隨時準備格擋！",
		"rail_ratio": 0.43,
		"speed": 4.1,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(15.6, 0.0, -25.2), "en": ["CHOPPER"], "hk": ["CHA"], "hk_h": ["茶記"], "name": "夜巷豬肉佬", "speed": 1.12, "height": 1.92, "variant": "butcher", "entrance": "ground"},
			{"pos": Vector3(13.0, 0.0, -23.0), "en": ["TOXIC"], "hk": ["PANG"], "hk_h": ["棚架"], "name": "棚架毒獵手", "speed": 1.54, "height": 1.52, "variant": "crawler", "entrance": "drop_roof"},
			{"pos": Vector3(17.5, 0.0, -23.4), "en": ["ALLEY"], "hk": ["YUMCHA"], "hk_h": ["飲茶"], "name": "夜市古惑仔", "speed": 1.40, "height": 1.84, "variant": "triad", "entrance": "side_ambush", "side_offset": Vector3(0.0, 0.0, 2.5), "delay": 1.9},
		],
	},
	{
		"name": "BEAT 5/8 垃圾房人質生死 10 秒",
		"radio_speaker": "阿玲 • 情報支援",
		"radio_line": "聽到市民叫救命！佢匿咗喺垃圾房後面，得返 10 秒，快啲清晒三隻喪屍救人回血！",
		"rail_ratio": 0.51,
		"speed": 3.9,
		"lpg": false,
		"hostage": true,
		"spawns": [
			{"pos": Vector3(19.2, 0.0, -25.0), "en": ["RESCUE"], "hk": ["GAUMENG"], "hk_h": ["救命"], "name": "追擊古惑仔", "speed": 1.28, "height": 1.84, "variant": "triad", "entrance": "ground"},
			{"pos": Vector3(20.8, 0.0, -23.1), "en": ["STALK"], "hk": ["JAU"], "hk_h": ["快走"], "name": "暗巷爬行屍", "speed": 1.48, "height": 1.52, "variant": "crawler", "entrance": "side_ambush", "side_offset": Vector3(0.0, 0.0, 2.3)},
			{"pos": Vector3(22.0, 0.0, -24.2), "en": ["HERO"], "hk": ["HOUYAU"], "hk_h": ["好有型"], "name": "垃圾房腐屍", "speed": 1.18, "height": 1.82, "variant": "walker", "entrance": "ground", "delay": 1.6},
		],
	},
	{
		"name": "BEAT 6/8 大排檔防暴裝甲突破",
		"radio_speaker": "陳Sir • HK-AMS 總部",
		"radio_line": "轉入大排檔街口！前面係著住防暴甲嘅重裝屍，要連打兩段字先破到甲，小心側巷偷襲！",
		"rail_ratio": 0.74,
		"speed": 4.0,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(26.0, 0.0, -36.5), "en": ["SHIELD", "BREACH"], "hk": ["TEUN", "POFONG"], "hk_h": ["盾牌", "破防"], "name": "防暴重裝屍", "speed": 0.92, "height": 1.96, "variant": "riot", "entrance": "ground"},
			{"pos": Vector3(24.4, 0.0, -38.8), "en": ["HACK"], "hk": ["DAAP"], "hk_h": ["大押"], "name": "大排檔豬肉佬", "speed": 1.14, "height": 1.92, "variant": "butcher", "entrance": "side_ambush", "side_offset": Vector3(-2.3, 0.0, 0.0)},
			{"pos": Vector3(27.5, 0.0, -35.0), "en": ["DROP"], "hk": ["LOK"], "hk_h": ["急降"], "name": "天台獵手", "speed": 1.56, "height": 1.52, "variant": "crawler", "entrance": "drop_roof", "delay": 2.2},
		],
	},
	{
		"name": "BEAT 7/8 九龍街市暴雨四面夾擊",
		"radio_speaker": "阿玲 • 情報支援",
		"radio_line": "九龍街市暴雨四面夾擊！重裝屍同豬肉佬一齊湧出，快啲打 BOOM 引爆左邊紅石油氣罐！",
		"rail_ratio": 0.85,
		"speed": 3.9,
		"lpg": true,
		"lpg_pos": Vector3(24.3, 0.0, -40.5),
		"hostage": false,
		"spawns": [
			{"pos": Vector3(27.2, 0.0, -44.8), "en": ["ARMOR", "CRUSH"], "hk": ["GAJAP", "BING"], "hk_h": ["鐵甲", "爆破"], "name": "防暴重裝屍", "speed": 0.92, "height": 1.96, "variant": "riot", "entrance": "ground"},
			{"pos": Vector3(24.8, 0.0, -43.0), "en": ["VENOM"], "hk": ["DUK"], "hk_h": ["毒爪"], "name": "街市爬行屍", "speed": 1.55, "height": 1.52, "variant": "crawler", "entrance": "drop_roof"},
			{"pos": Vector3(26.2, 0.0, -47.2), "en": ["KNIFE"], "hk": ["YUK"], "hk_h": ["斬肉"], "name": "街市豬肉佬", "speed": 1.14, "height": 1.92, "variant": "butcher", "entrance": "side_ambush", "side_offset": Vector3(2.4, 0.0, 0.0)},
			{"pos": Vector3(25.2, 0.0, -44.2), "en": ["STORM"], "hk": ["FUNG"], "hk_h": ["狂風"], "name": "暴雨古惑仔", "speed": 1.38, "height": 1.84, "variant": "triad", "entrance": "drop_roof", "delay": 2.0},
		],
	},
	{
		"name": "BEAT 8/8 疫區終極決戰・紅眼九龍屍王",
		"radio_speaker": "陳Sir • HK-AMS 總部",
		"radio_line": "封鎖線盡頭！係『紅眼九龍屍王』帶住重裝護衛！3 層弱點兼會掟大斬刀，危機即撳散彈！",
		"rail_ratio": 0.96,
		"speed": 3.7,
		"lpg": false,
		"hostage": false,
		"spawns": [
			{"pos": Vector3(24.3, 0.0, -51.8), "en": ["GUARD", "FALL"], "hk": ["SAU", "DOU"], "hk_h": ["守衛", "倒地"], "name": "屍王防暴衛", "speed": 0.94, "height": 1.96, "variant": "riot", "entrance": "side_ambush", "side_offset": Vector3(-2.2, 0.0, 0.0)},
			{"pos": Vector3(27.6, 0.0, -51.2), "en": ["HUNTER"], "hk": ["CHINGZAI"], "hk_h": ["城寨"], "name": "疫區獵手", "speed": 1.55, "height": 1.52, "variant": "crawler", "entrance": "drop_roof", "delay": 2.6},
			{"pos": Vector3(26.0, 0.0, -54.0), "en": ["KOWLOON", "DEADTYPE", "NIGHTMARE"], "hk": ["GAULUNG", "SIWONG", "HONGKONG"], "hk_h": ["九龍", "屍王", "香港"], "name": "紅眼九龍屍王", "speed": 0.88, "height": 2.20, "variant": "alpha", "entrance": "ground"},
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
	hud.shotgun_pressed.connect(_on_shotgun_pressed)
	hud.dict_mode_toggled.connect(_on_dict_mode_toggled)


func _on_dict_mode_toggled(use_hk: bool) -> void:
	_use_cantonese_dict = use_hk
	if _state == State.ADVANCING or _state == State.COMBAT:
		if use_hk:
			hud.show_banner("已切換：港式粵拼詞庫（下波生效）", 1.5, Color(1.0, 0.86, 0.24))
		else:
			hud.show_banner("已切換：英文街機詞庫（下波生效）", 1.5, Color(0.30, 0.96, 1.0))


func _on_lightning() -> void:
	audio.play_sfx("thunder", -6.0, 0.12)


func _clear_dynamic() -> void:
	for child in dynamic_root.get_children():
		child.queue_free()
	for node in get_tree().get_nodes_in_group("slice_cleanup"):
		if is_instance_valid(node):
			node.queue_free()
	_active_zombies.clear()
	_active_projectiles.clear()
	_pending_spawns.clear()
	_locked_zombie = null
	_locked_proj = null
	_lpg_available = false
	_lpg_locked = false
	_lpg_typed = 0
	_hostage_active = false
	_hostage_timer = 0.0
	_bullet_time_ttl = 0.0
	hud.set_bullet_time_visual(false)
	hud.set_event_hint("")


func _start_slice() -> void:
	Engine.time_scale = 1.0
	_slowmo_timer = 0.0
	_clear_dynamic()
	alley.reset_interactive_props()

	_hp = MAX_HP
	_shotgun_shells = 3
	_score = 0
	_combo = 0
	_max_combo = 0
	_hits = 0
	_misses = 0
	_parries = 0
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
	if idx > 0:
		_shotgun_shells = mini(MAX_SHELLS, _shotgun_shells + 1)

	var beat: Dictionary = BEATS[idx]
	_state = State.ADVANCING
	_pending_spawns.clear()
	_lpg_available = false
	_lpg_locked = false
	_lpg_typed = 0
	_hostage_active = false
	if bool(beat["lpg"]) and beat.has("lpg_pos"):
		var lpg_pos: Vector3 = beat["lpg_pos"]
		if alley.has_method("relocate_lpg"):
			alley.relocate_lpg(lpg_pos)
	alley.show_hostage(beat["hostage"])
	hud.set_event_hint("")
	rig.clear_focus_target()
	rig.advance_to_ratio(beat["rail_ratio"], beat["speed"])

	audio.play_sfx("radio", -3.5, 0.02)
	hud.show_radio(beat["radio_speaker"], beat["radio_line"], 4.6)


func _spawn_single_zombie(spec: Dictionary) -> Zombie3D:
	var z := Zombie3D.new()
	var w_list: Array = spec["hk"] if _use_cantonese_dict else spec["en"]
	var h_list: Array = spec["hk_h"] if _use_cantonese_dict else []
	var z_name: String = spec["name"]
	var z_speed: float = float(spec["speed"])
	var z_height: float = float(spec["height"])
	var z_variant: String = spec["variant"]
	z.setup(w_list, z_name, z_speed, z_height, z_variant, h_list)
	dynamic_root.add_child(z)
	var z_pos: Vector3 = spec["pos"]
	z.global_position = z_pos
	var entrance: String = String(spec.get("entrance", "ground"))
	var side_offset: Vector3 = spec.get("side_offset", Vector3.ZERO)
	if z.has_method("configure_entrance"):
		z.configure_entrance(entrance, side_offset)
	z.set_player_position(rig.get_player_world_position())
	z.reached_player.connect(_on_zombie_attack)
	z.phase_broken.connect(_on_boss_phase_broken)
	z.threw_cleaver.connect(_on_zombie_threw_cleaver)
	if z.has_signal("cleaver_windup_started"):
		z.connect("cleaver_windup_started", _on_zombie_cleaver_windup)
	if z.has_signal("alpha_stomped"):
		z.connect("alpha_stomped", _on_alpha_stomped)
	if z.has_signal("landed_heavy"):
		z.connect("landed_heavy", _on_zombie_landed_heavy)
	z.died.connect(_on_zombie_died)
	_active_zombies.append(z)
	return z


func _spawn_beat_zombies(idx: int) -> void:
	var beat: Dictionary = BEATS[idx]
	_lpg_available = bool(beat["lpg"]) and not alley.lpg_exploded
	_lpg_locked = false
	_lpg_typed = 0
	_pending_spawns.clear()

	if beat["hostage"]:
		_hostage_active = true
		_hostage_timer = 10.5
		alley.show_hostage(true)

	var spawns: Array = beat["spawns"]
	for item in spawns:
		var spec: Dictionary = item
		var delay: float = float(spec.get("delay", 0.0))
		if delay > 0.0:
			_pending_spawns.append({"timer": delay, "spec": spec})
		else:
			_spawn_single_zombie(spec)

	audio.play_sfx("groan", -3.0, 0.15)
	_select_priority_target()
	_state = State.COMBAT


func _on_zombie_landed_heavy(_z: Zombie3D) -> void:
	if _state != State.COMBAT:
		return
	rig.add_shake(0.22)
	audio.play_sfx("hit", -1.5, 0.06)
	hud.show_banner("⚠ 喪屍從天台空降！", 1.1, Color(1.0, 0.56, 0.18))


func _on_zombie_cleaver_windup(z: Zombie3D) -> void:
	if _state != State.COMBAT or not is_instance_valid(z) or z.is_dead:
		return
	hud.show_banner("⚠ 豬肉佬舉刀蓄力！準備格擋！", 1.1, Color(1.0, 0.42, 0.16))
	audio.play_sfx("radio", -2.0, 0.05)


func _on_alpha_stomped(_z: Zombie3D) -> void:
	if _state != State.COMBAT:
		return
	rig.add_shake(0.11)


func _on_zombie_threw_cleaver(_z: Zombie3D, origin_pos: Vector3) -> void:
	if _state != State.COMBAT or _active_projectiles.size() >= 1:
		return
	var pool: Array = CLEAVER_WORDS_HK if _use_cantonese_dict else CLEAVER_WORDS_EN
	var pick: Dictionary = pool[randi() % pool.size()]
	var p := Projectile3D.new()
	var target_cam := rig.get_player_world_position() + Vector3(0.0, -0.08, 0.0)
	var flight_time := 4.4 if _bullet_time_ttl > 0.0 else 3.7
	dynamic_root.add_child(p)
	p.setup(origin_pos, target_cam, pick["w"], pick["h"], flight_time)
	p.intercepted.connect(_on_cleaver_intercepted)
	p.hit_player.connect(_on_cleaver_hit_player)
	_active_projectiles.append(p)
	audio.play_sfx("cleaver_throw", -1.0, 0.06)
	hud.show_banner("⚠ 豬肉佬掟菜刀！快打 %s 格擋！" % pick["w"], 1.7, Color(1.0, 0.32, 0.22))

	# Auto-lock incoming cleaver if player isn't mid-word on a zombie!
	if not _lpg_locked and (_locked_zombie == null or not is_instance_valid(_locked_zombie) or _locked_zombie.typed_count == 0):
		if _locked_zombie and is_instance_valid(_locked_zombie):
			_locked_zombie.set_locked(false)
		_locked_proj = p


func _on_cleaver_intercepted(p: Projectile3D) -> void:
	_active_projectiles.erase(p)
	if _locked_proj == p:
		_locked_proj = null
	_parries += 1
	_score += 200
	audio.play_sfx("cleaver_parry", 0.5, 0.05)
	rig.add_shake(0.28)
	hud.show_banner("★ 空中截擊飛刀成功！+200", 1.2, Color(1.0, 0.88, 0.22))
	_select_priority_target()


func _on_cleaver_hit_player(p: Projectile3D) -> void:
	_active_projectiles.erase(p)
	if _locked_proj == p:
		_locked_proj = null
	if _state != State.COMBAT:
		return
	_hp = maxi(0, _hp - 1)
	_combo = 0
	audio.play_sfx("hurt", 0.5, 0.06)
	hud.flash_hurt()
	rig.add_shake(0.70)
	hud.show_banner("中刀受傷！-1 ♥", 1.1, Color(1.0, 0.22, 0.25))
	if _hp <= 0:
		_finish_slice(false)
	else:
		_select_priority_target()


func _select_priority_target() -> void:
	if _lpg_locked and _lpg_available:
		return
	if _locked_proj and is_instance_valid(_locked_proj) and not _locked_proj.is_done:
		return
	_locked_proj = null

	if _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
		_locked_zombie.set_locked(true)
		return

	# Prefer active incoming cleaver if no zombie is mid-typed
	for p in _active_projectiles:
		if is_instance_valid(p) and not p.is_done:
			_locked_proj = p
			for z in _active_zombies:
				if is_instance_valid(z):
					z.set_locked(false)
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


func _check_bullet_time_trigger() -> void:
	if _combo > 0 and _combo % 15 == 0:
		_bullet_time_ttl = 4.5
		hud.set_bullet_time_visual(true)
		hud.show_banner("★ 15 連擊子彈時間！喪屍減速！", 1.8, Color(0.22, 0.94, 1.0))


func _on_shotgun_pressed() -> void:
	if _state != State.COMBAT or _shotgun_shells <= 0:
		audio.play_sfx("wrong", -2.0, 0.04)
		return

	_shotgun_shells -= 1
	audio.play_sfx("shotgun", 1.0, 0.04)

	# 1. Destroy ALL incoming spinning cleavers in mid-air!
	var projs: Array = _active_projectiles.duplicate()
	for item in projs:
		var p: Projectile3D = item
		if is_instance_valid(p) and not p.is_done:
			p.force_destroy()

	# 2. Blast primary locked zombie (instantly completes its full word/phase!) & knock back all others!
	_select_priority_target()
	var aim_pos := rig.get_player_world_position() + Vector3(0.0, 0.0, -6.0)
	if _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
		aim_pos = _locked_zombie.get_hit_world_position()
	rig.fire_shotgun_blast(aim_pos)

	var primary := _locked_zombie
	var targets: Array = _active_zombies.duplicate()
	for item in targets:
		var z: Zombie3D = item
		if is_instance_valid(z) and not z.is_dead:
			var was_alpha: bool = z.is_alpha
			var killed: bool = z.apply_shotgun_blast(z == primary)
			if killed:
				_score += 350 if was_alpha else 180
	hud.show_banner("HK-870 散彈轟擊！全場震退！", 1.2, Color(1.0, 0.65, 0.16))


func _on_letter_pressed(ch: String) -> void:
	if _state != State.COMBAT:
		return

	var key := ch.to_upper()

	# 1. Locked onto LPG Gas Tank
	if _lpg_locked and _lpg_available:
		if _lpg_word.substr(_lpg_typed, 1) == key:
			_handle_lpg_hit()
			return
		else:
			_register_miss()
			return

	# 2. Locked onto incoming Spinning Cleaver
	if _locked_proj and is_instance_valid(_locked_proj) and not _locked_proj.is_done:
		if _locked_proj.get_next_letter() == key:
			var proj: Projectile3D = _locked_proj
			_hits += 1
			_combo += 1
			_max_combo = maxi(_max_combo, _combo)
			_score += 70 + _combo * 10
			_check_bullet_time_trigger()
			rig.fire_at(proj.global_position)
			audio.play_sfx("gunshot", -1.5, 0.07)
			proj.apply_letter_hit()
			return
		elif _locked_proj.typed_count > 0:
			_register_miss()
			return

	_select_priority_target()

	# 3. Allow lock switch when at 0 typed letters (Priority: Cleaver -> LPG -> Other Zombie)
	var current_typed := 0
	if _locked_proj and is_instance_valid(_locked_proj):
		current_typed = _locked_proj.typed_count
	elif _locked_zombie and is_instance_valid(_locked_zombie):
		current_typed = _locked_zombie.typed_count

	if _locked_zombie == null or _locked_zombie.get_next_letter() != key:
		# Always allow emergency parry of an incoming flying cleaver even mid-word!
		for p in _active_projectiles:
			if is_instance_valid(p) and not p.is_done and p.get_next_letter() == key:
				if _locked_zombie and is_instance_valid(_locked_zombie):
					_locked_zombie.set_locked(false)
				_locked_proj = p
				_hits += 1
				_combo += 1
				_max_combo = maxi(_max_combo, _combo)
				_score += 70 + _combo * 10
				_check_bullet_time_trigger()
				rig.fire_at(p.global_position)
				audio.play_sfx("gunshot", -1.5, 0.07)
				p.apply_letter_hit()
				return

		if current_typed == 0:
			# Check LPG tank ("BOOM")
			if _lpg_available and _lpg_word.substr(0, 1) == key:
				_lpg_locked = true
				_lpg_typed = 0
				_locked_proj = null
				if _locked_zombie and is_instance_valid(_locked_zombie):
					_locked_zombie.set_locked(false)
				_handle_lpg_hit()
				return

			# Check other zombies
			for z in _active_zombies:
				if is_instance_valid(z) and not z.is_dead and z.get_next_letter() == key:
					if _locked_zombie and is_instance_valid(_locked_zombie):
						_locked_zombie.set_locked(false)
					_locked_proj = null
					_locked_zombie = z
					_locked_zombie.set_locked(true)
					break

	if _locked_zombie == null or not is_instance_valid(_locked_zombie) or _locked_zombie.is_dead or _locked_zombie.get_next_letter() != key:
		_register_miss()
		return

	# 4. Valid pistol shot on locked Zombie!
	# Cache target & is_alpha BEFORE apply_letter_hit(), because a kill synchronously
	# emits `died` -> `_on_zombie_died()` which clears `_locked_zombie = null`!
	var target: Zombie3D = _locked_zombie
	var was_alpha: bool = target.is_alpha
	_hits += 1
	_combo += 1
	_max_combo = maxi(_max_combo, _combo)
	_score += 50 + _combo * 10
	_check_bullet_time_trigger()

	var is_final_letter := (target.typed_count + 1) >= target.word.length()
	var aim_pos := target.get_head_world_position() if is_final_letter else target.get_hit_world_position()
	rig.fire_at(aim_pos)
	audio.play_sfx("gunshot", -1.5, 0.07)

	var killed := target.apply_letter_hit()
	if killed:
		_score += 400 if was_alpha else 150
		audio.play_sfx("kill", 0.0, 0.05)
		rig.add_shake(0.45 if was_alpha else 0.24)
		hud.show_banner("爆頭擊殺！+%d" % (400 if was_alpha else 150), 0.9, Color(1.0, 0.85, 0.22))
		if was_alpha:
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
		var victims: Array = _active_zombies.duplicate()
		for item in victims:
			var z: Zombie3D = item
			if is_instance_valid(z) and not z.is_dead:
				z.force_explode_kill(lpg_pos)


func _register_miss() -> void:
	_misses += 1
	_combo = 0
	audio.play_sfx("wrong", -2.0, 0.04)
	hud.flash_wrong_key()


func _on_boss_phase_broken(z: Zombie3D, remaining: int) -> void:
	_score += 250
	audio.play_sfx("kill", -1.0, 0.08)
	rig.add_shake(0.40)
	Engine.time_scale = 0.45
	_slowmo_timer = 0.32
	if is_instance_valid(z) and z.variant == "riot":
		hud.show_banner("防暴裝甲擊破！再打爆頭 +250", 1.3, Color(0.32, 0.90, 1.0))
	else:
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
	_select_priority_target()

	var any_alive := false
	for item in _active_zombies:
		if is_instance_valid(item) and not item.is_dead:
			any_alive = true
			break

	if not any_alive and _state == State.COMBAT:
		if not _pending_spawns.is_empty():
			var earliest_idx: int = 0
			var earliest_time: float = float(_pending_spawns[0]["timer"])
			for i in range(1, _pending_spawns.size()):
				var t_val: float = float(_pending_spawns[i]["timer"])
				if t_val < earliest_time:
					earliest_time = t_val
					earliest_idx = i
			if earliest_time > 0.15:
				_pending_spawns[earliest_idx]["timer"] = 0.15
			return

		_active_zombies.clear()
		# Clear any lingering projectiles safely on beat clear
		for p in _active_projectiles:
			if is_instance_valid(p):
				p.queue_free()
		_active_projectiles.clear()
		_locked_proj = null
		_lpg_available = false
		_lpg_locked = false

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
	hud.set_bullet_time_visual(false)
	rig.clear_focus_target()
	var total_keys := _hits + _misses
	var acc := (float(_hits) / float(total_keys) * 100.0) if total_keys > 0 else 100.0
	var minutes := maxf(0.05, _elapsed / 60.0)
	var wpm := (float(_hits) / 5.0) / minutes
	hud.show_end_screen(victory, _score, acc, wpm, _max_combo, _elapsed, _hostage_saved, _parries)


func _process(delta: float) -> void:
	if _slowmo_timer > 0.0:
		var real_dt := delta / maxf(0.05, Engine.time_scale)
		_slowmo_timer -= real_dt
		if _slowmo_timer <= 0.0:
			Engine.time_scale = 1.0

	if _state == State.TITLE or _state == State.ENDED:
		return

	_elapsed += delta

	# Bullet-Time slow-mo countdown (slows zombies cleanly while keeping typing instant!)
	var z_speed_mul := 1.0
	if _bullet_time_ttl > 0.0:
		_bullet_time_ttl -= delta
		z_speed_mul = 0.42
		if _bullet_time_ttl <= 0.0:
			hud.set_bullet_time_visual(false)

	# Delayed mid-wave ambush spawn queue
	if _state == State.COMBAT and not _pending_spawns.is_empty():
		var spawned_any: bool = false
		var remaining_pending: Array[Dictionary] = []
		for entry in _pending_spawns:
			var t_left: float = float(entry["timer"]) - delta
			if t_left <= 0.0:
				var spec: Dictionary = entry["spec"]
				_spawn_single_zombie(spec)
				spawned_any = true
			else:
				entry["timer"] = t_left
				remaining_pending.append(entry)
		_pending_spawns = remaining_pending
		if spawned_any:
			audio.play_sfx("groan", -2.5, 0.12)
			hud.show_banner("⚠ 增援伏兵殺到！", 1.2, Color(1.0, 0.45, 0.22))
			_select_priority_target()

	var player_pos := rig.get_player_world_position()
	for z in _active_zombies:
		if is_instance_valid(z) and not z.is_dead:
			z.set_player_position(player_pos)
			z.speed_multiplier = z_speed_mul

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
		_select_priority_target()
		if _lpg_locked and _lpg_available:
			rig.set_focus_target(alley.get_lpg_world_position())
		elif _locked_proj and is_instance_valid(_locked_proj) and not _locked_proj.is_done:
			rig.set_focus_target(_locked_proj.global_position)
		elif _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
			rig.set_focus_target(_locked_zombie.get_hit_world_position())
		else:
			rig.clear_focus_target()

	# Special event hint bar
	if _state == State.COMBAT and not _active_projectiles.is_empty():
		hud.set_event_hint("⚠ 飛刀逼近！快打格擋字或撳「散彈」斬飛！")
	elif _state == State.COMBAT and _lpg_available:
		hud.set_event_hint("⚠ 隨時打 BOOM 引爆紅石油氣罐秒殺全場！")
	elif _state == State.COMBAT and _hostage_active:
		hud.set_event_hint("⚠ 救人倒數 %.1f 秒 — 清場回 +1 ♥！" % _hostage_timer)
	elif _bullet_time_ttl > 0.0:
		hud.set_event_hint("★ 連擊子彈時間啟動中 (%.1fs)！" % _bullet_time_ttl)
	else:
		hud.set_event_hint("")

	# Secondary target queue
	var other_words: Array[String] = []
	for p in _active_projectiles:
		if is_instance_valid(p) and not p.is_done and p != _locked_proj:
			other_words.append("飛刀:" + p.word)
	if _lpg_available and not _lpg_locked:
		other_words.append("BOOM(引爆)")
	for z in _active_zombies:
		if is_instance_valid(z) and not z.is_dead and (z != _locked_zombie or _lpg_locked or _locked_proj != null):
			other_words.append(z.word)

	var phase_title: String = BEATS[mini(_beat_index, BEATS.size() - 1)]["name"]
	hud.update_stats(_hp, MAX_HP, _score, _combo, phase_title, _elapsed, _shotgun_shells, maxf(0.0, _bullet_time_ttl))

	if _state == State.COMBAT and _lpg_locked and _lpg_available:
		hud.update_target_display("紅石油氣罐", _lpg_word, "引爆", _lpg_typed, 0.0, "lpg", 1, other_words)
	elif _state == State.COMBAT and _locked_proj and is_instance_valid(_locked_proj) and not _locked_proj.is_done:
		hud.update_target_display("飛刀", _locked_proj.word, _locked_proj.word_hint, _locked_proj.typed_count, _locked_proj.get_distance_to_target(), "cleaver", 1, other_words)
	elif _state == State.COMBAT and _locked_zombie and is_instance_valid(_locked_zombie) and not _locked_zombie.is_dead:
		hud.update_target_display(
			_locked_zombie.display_name,
			_locked_zombie.word,
			_locked_zombie.word_hint,
			_locked_zombie.typed_count,
			_locked_zombie.get_distance_to_player(),
			"normal",
			_locked_zombie.get_remaining_phases(),
			other_words
		)
	else:
		hud.update_target_display("", "", "", 0, 0.0, "normal", 1, [])
