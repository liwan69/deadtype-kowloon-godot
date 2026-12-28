extends Node
class_name AudioManager

## Polyphonic arcade SFX + seamless rainy Hong Kong night ambience.

var _sfx_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _rain_player: AudioStreamPlayer

const POOL_SIZE := 10


func _ready() -> void:
	var files := {
		"gunshot": "res://assets/audio/gunshot.wav",
		"hit": "res://assets/audio/hit_flesh.wav",
		"kill": "res://assets/audio/headshot_kill.wav",
		"wrong": "res://assets/audio/wrong_key.wav",
		"groan": "res://assets/audio/zombie_groan.wav",
		"hurt": "res://assets/audio/player_hurt.wav",
		"thunder": "res://assets/audio/thunder.wav",
		"rain": "res://assets/audio/rain_loop.wav",
		"explosion": "res://assets/audio/explosion.wav",
		"rescue": "res://assets/audio/rescue_chime.wav",
		"shotgun": "res://assets/audio/shotgun.wav",
		"cleaver_throw": "res://assets/audio/cleaver_throw.wav",
		"cleaver_parry": "res://assets/audio/cleaver_parry.wav",
		"radio": "res://assets/audio/radio_beep.wav",
	}

	for key in files:
		var path: String = files[key]
		if ResourceLoader.exists(path):
			_sfx_streams[key] = load(path)

	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.volume_db = -11.0
	add_child(_rain_player)
	if _sfx_streams.has("rain"):
		var rain_stream: AudioStream = _sfx_streams["rain"]
		if rain_stream is AudioStreamWAV:
			rain_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			rain_stream.loop_begin = 0
			rain_stream.loop_end = int(rain_stream.get_length() * rain_stream.mix_rate)
		_rain_player.stream = rain_stream
		_rain_player.play()


func play_sfx(name: String, volume_db: float = -2.0, pitch_jitter: float = 0.06) -> void:
	if not _sfx_streams.has(name):
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % POOL_SIZE
	p.stream = _sfx_streams[name]
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
