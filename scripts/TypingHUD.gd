extends CanvasLayer
class_name TypingHUD

## Rock-solid FIXED Typing HUD (never jumps around screen!)
## + Zero-latency built-in Arcade QWERTY touch keyboard for iPhone Xogot / Android
## + Full physical keyboard support for PC/Mac/Bluetooth keyboards.

signal letter_pressed(ch: String)
signal start_requested
signal restart_requested

var _hp_label: Label
var _score_label: Label
var _phase_label: Label
var _timer_label: Label
var _banner_label: Label

var _typing_panel: PanelContainer
var _target_meta_label: Label
var _danger_bar: ProgressBar
var _word_rich: RichTextLabel
var _queue_label: Label

var _kbd_container: PanelContainer
var _kbd_toggle_btn: Button
var _hint_toggle_btn: Button
var _key_buttons: Dictionary = {}
var _key_normal_style: StyleBoxFlat
var _key_hint_style: StyleBoxFlat
var _key_pressed_style: StyleBoxFlat

var _hurt_overlay: ColorRect
var _start_overlay: Control
var _end_overlay: Control
var _end_title: Label
var _end_stats: Label

var _show_keyboard: bool = true
var _show_key_hint: bool = true
var _current_next_letter: String = ""
var _hurt_alpha: float = 0.0
var _banner_ttl: float = 0.0
var _wrong_flash_ttl: float = 0.0
var _typing_panel_normal_style: StyleBoxFlat
var _typing_panel_error_style: StyleBoxFlat


var _root_ui: Control


func _ready() -> void:
	layer = 10
	_show_keyboard = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")

	# Root UI container with native CJK SystemFont so Cantonese text renders crisply on iPhone Xogot, macOS, Windows, and Android!
	_root_ui = Control.new()
	_root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ui.mouse_filter = Control.MOUSE_FILTER_PASS
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray(["PingFang HK", "PingFang TC", "Heiti TC", "Noto Sans CJK HK", "Noto Sans CJK TC", "Microsoft JhengHei", "sans-serif"])
	var ui_theme := Theme.new()
	ui_theme.default_font = sys_font
	_root_ui.theme = ui_theme
	add_child(_root_ui)

	_build_hurt_overlay()
	_build_top_bar()
	_build_banner()
	_build_bottom_dock()
	_build_start_overlay()
	_build_end_overlay()
	_apply_keyboard_visibility()


func _make_box_style(bg: Color, border: Color, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_hurt_overlay() -> void:
	_hurt_overlay = ColorRect.new()
	_hurt_overlay.color = Color(0.85, 0.03, 0.06, 0.0)
	_hurt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_hurt_overlay)


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = 8
	bar.offset_bottom = 58
	bar.add_theme_stylebox_override("panel", _make_box_style(Color(0.04, 0.05, 0.09, 0.80), Color(0.15, 0.78, 0.95, 0.55), 12, 2))
	_root_ui.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	bar.add_child(hbox)

	_hp_label = Label.new()
	_hp_label.text = "HP ♥♥♥♥♥"
	_hp_label.add_theme_font_size_override("font_size", 18)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 0.30, 0.42))
	hbox.add_child(_hp_label)

	_score_label = Label.new()
	_score_label.text = "SCORE 0 | x0"
	_score_label.add_theme_font_size_override("font_size", 16)
	_score_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	hbox.add_child(_score_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_phase_label = Label.new()
	_phase_label.text = "BEAT 1/3 旺角霓虹巷口"
	_phase_label.add_theme_font_size_override("font_size", 16)
	_phase_label.add_theme_color_override("font_color", Color(0.25, 0.92, 1.0))
	hbox.add_child(_phase_label)

	_timer_label = Label.new()
	_timer_label.text = "00.0s"
	_timer_label.add_theme_font_size_override("font_size", 16)
	_timer_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
	hbox.add_child(_timer_label)

	_hint_toggle_btn = Button.new()
	_hint_toggle_btn.text = "提示:開"
	_hint_toggle_btn.focus_mode = Control.FOCUS_NONE
	_hint_toggle_btn.pressed.connect(_on_toggle_hint)
	hbox.add_child(_hint_toggle_btn)

	_kbd_toggle_btn = Button.new()
	_kbd_toggle_btn.text = "鍵盤"
	_kbd_toggle_btn.focus_mode = Control.FOCUS_NONE
	_kbd_toggle_btn.pressed.connect(_on_toggle_keyboard)
	hbox.add_child(_kbd_toggle_btn)

	var retry_btn := Button.new()
	retry_btn.text = "重玩"
	retry_btn.focus_mode = Control.FOCUS_NONE
	retry_btn.pressed.connect(func(): restart_requested.emit())
	hbox.add_child(retry_btn)


func _build_banner() -> void:
	_banner_label = Label.new()
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -280
	_banner_label.offset_right = 280
	_banner_label.offset_top = 68
	_banner_label.offset_bottom = 108
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_label.text = ""
	_root_ui.add_child(_banner_label)


func _build_bottom_dock() -> void:
	# Fixed bottom container: holds Queue pill + Fixed Typing Box + Optional Touch Keyboard
	var dock := VBoxContainer.new()
	dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 10
	dock.offset_right = -10
	dock.offset_bottom = -8
	dock.offset_top = -325
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.add_theme_constant_override("separation", 6)
	dock.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_ui.add_child(dock)

	# Secondary queue display (fixed above typing box)
	_queue_label = Label.new()
	_queue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_queue_label.add_theme_font_size_override("font_size", 14)
	_queue_label.add_theme_color_override("font_color", Color(0.75, 0.86, 0.98, 0.92))
	_queue_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_queue_label.add_theme_constant_override("outline_size", 4)
	_queue_label.text = ""
	dock.add_child(_queue_label)

	# Center wrapper for FIXED Typing Box
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	dock.add_child(center)

	_typing_panel_normal_style = _make_box_style(Color(0.04, 0.05, 0.10, 0.88), Color(1.0, 0.22, 0.56, 0.92), 14, 3)
	_typing_panel_error_style = _make_box_style(Color(0.28, 0.04, 0.06, 0.94), Color(1.0, 0.16, 0.16, 1.0), 14, 3)

	_typing_panel = PanelContainer.new()
	_typing_panel.custom_minimum_size = Vector2(360, 88)
	_typing_panel.add_theme_stylebox_override("panel", _typing_panel_normal_style)
	center.add_child(_typing_panel)

	var tvbox := VBoxContainer.new()
	tvbox.add_theme_constant_override("separation", 4)
	_typing_panel.add_child(tvbox)

	var meta_row := HBoxContainer.new()
	tvbox.add_child(meta_row)

	_target_meta_label = Label.new()
	_target_meta_label.text = "推進中 — 準備射擊"
	_target_meta_label.add_theme_font_size_override("font_size", 14)
	_target_meta_label.add_theme_color_override("font_color", Color(0.35, 0.92, 1.0))
	meta_row.add_child(_target_meta_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(sp)

	_danger_bar = ProgressBar.new()
	_danger_bar.custom_minimum_size = Vector2(120, 14)
	_danger_bar.min_value = 0.0
	_danger_bar.max_value = 100.0
	_danger_bar.value = 0.0
	_danger_bar.show_percentage = false
	meta_row.add_child(_danger_bar)

	_word_rich = RichTextLabel.new()
	_word_rich.bbcode_enabled = true
	_word_rich.fit_content = true
	_word_rich.scroll_active = false
	_word_rich.autowrap_mode = TextServer.AUTOWRAP_OFF
	_word_rich.add_theme_font_size_override("normal_font_size", 36)
	_word_rich.add_theme_font_size_override("bold_font_size", 36)
	_word_rich.text = "[center][color=#7f9bb8]ADVANCING...[/color][/center]"
	tvbox.add_child(_word_rich)

	# Built-in Zero-Latency Arcade QWERTY Keyboard (for iPhone Xogot / Android)
	_kbd_container = PanelContainer.new()
	_kbd_container.add_theme_stylebox_override("panel", _make_box_style(Color(0.03, 0.04, 0.08, 0.86), Color(0.22, 0.28, 0.42, 0.8), 14, 2))
	dock.add_child(_kbd_container)

	_key_normal_style = _make_box_style(Color(0.11, 0.13, 0.20, 0.96), Color(0.32, 0.38, 0.54, 0.9), 8, 2)
	_key_hint_style = _make_box_style(Color(0.38, 0.28, 0.04, 0.98), Color(1.0, 0.85, 0.18, 1.0), 8, 3)
	_key_pressed_style = _make_box_style(Color(0.95, 0.18, 0.48, 1.0), Color(1.0, 0.88, 0.4, 1.0), 8, 2)

	var kvbox := VBoxContainer.new()
	kvbox.add_theme_constant_override("separation", 5)
	_kbd_container.add_child(kvbox)

	var rows := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
	for r_idx in range(rows.size()):
		var row_str: String = rows[r_idx]
		var rhbox := HBoxContainer.new()
		rhbox.alignment = BoxContainer.ALIGNMENT_CENTER
		rhbox.add_theme_constant_override("separation", 4)
		kvbox.add_child(rhbox)

		for c_idx in range(row_str.length()):
			var ch := row_str.substr(c_idx, 1)
			var btn := Button.new()
			btn.text = ch
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(28, 48)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", 21)
			btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
			btn.add_theme_stylebox_override("normal", _key_normal_style)
			btn.add_theme_stylebox_override("hover", _key_normal_style)
			btn.add_theme_stylebox_override("pressed", _key_pressed_style)
			# Zero-latency firing on press down!
			btn.button_down.connect(_on_virtual_key_down.bind(ch))
			rhbox.add_child(btn)
			_key_buttons[ch] = btn


func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.color = Color(0.02, 0.025, 0.05, 0.72)
	_start_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ui.add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 280)
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.06, 0.12, 0.95), Color(1.0, 0.2, 0.55, 0.95), 18, 3))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "DEADTYPE: KOWLOON REBORN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.25, 0.58))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "30 秒旺角霓虹雨夜窄巷 3D 試玩切片\n第一身軌道運鏡 × 90° 轉角突襲 × 固定打字射擊\n\n電腦直接打 A-Z  |  iPhone/Xogot 用底部內建鍵盤"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	vbox.add_child(sub)

	var btn := Button.new()
	btn.text = "▶  開始 30 秒旺角窄巷行動"
	btn.custom_minimum_size = Vector2(300, 56)
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.92, 0.14, 0.45, 1.0), Color(1.0, 0.85, 0.35, 1.0), 12, 2))
	btn.add_theme_stylebox_override("hover", _make_box_style(Color(1.0, 0.24, 0.55, 1.0), Color(1.0, 0.92, 0.5, 1.0), 12, 2))
	btn.pressed.connect(func():
		_start_overlay.visible = false
		start_requested.emit()
	)
	var bcenter := CenterContainer.new()
	bcenter.add_child(btn)
	vbox.add_child(bcenter)


func _build_end_overlay() -> void:
	_end_overlay = ColorRect.new()
	_end_overlay.color = Color(0.02, 0.025, 0.05, 0.78)
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	_root_ui.add_child(_end_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 270)
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.13, 0.96), Color(0.15, 0.92, 1.0, 0.95), 18, 3))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	_end_title = Label.new()
	_end_title.text = "旺角窄巷肅清完成！"
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	_end_title.add_theme_color_override("font_color", Color(0.25, 1.0, 0.65))
	vbox.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 19)
	_end_stats.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	vbox.add_child(_end_stats)

	var btn := Button.new()
	btn.text = "↻  再玩一次 30 秒試玩切片"
	btn.custom_minimum_size = Vector2(300, 56)
	btn.add_theme_font_size_override("font_size", 21)
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.08, 0.62, 0.85, 1.0), Color(0.75, 0.98, 1.0, 1.0), 12, 2))
	btn.pressed.connect(func():
		_end_overlay.visible = false
		restart_requested.emit()
	)
	var bcenter := CenterContainer.new()
	bcenter.add_child(btn)
	vbox.add_child(bcenter)


func _unhandled_key_input(event: InputEvent) -> void:
	if _start_overlay.visible or _end_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var ke := event as InputEventKey
			if ke.keycode == KEY_ENTER or ke.keycode == KEY_SPACE:
				if _start_overlay.visible:
					_start_overlay.visible = false
					start_requested.emit()
				elif _end_overlay.visible:
					_end_overlay.visible = false
					restart_requested.emit()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode >= KEY_A and ke.keycode <= KEY_Z:
			var ch := char(ke.keycode)
			letter_pressed.emit(ch)
			get_viewport().set_input_as_handled()


func _on_virtual_key_down(ch: String) -> void:
	if _start_overlay.visible or _end_overlay.visible:
		return
	letter_pressed.emit(ch)


func _on_toggle_keyboard() -> void:
	_show_keyboard = not _show_keyboard
	_apply_keyboard_visibility()


func _on_toggle_hint() -> void:
	_show_key_hint = not _show_key_hint
	_hint_toggle_btn.text = "提示:開" if _show_key_hint else "提示:關"
	_highlight_next_key(_current_next_letter)


func _apply_keyboard_visibility() -> void:
	_kbd_container.visible = _show_keyboard
	_kbd_toggle_btn.text = "鍵盤:開" if _show_keyboard else "鍵盤:關"


func _highlight_next_key(next_ch: String) -> void:
	_current_next_letter = next_ch
	for k in _key_buttons:
		var btn: Button = _key_buttons[k]
		if _show_key_hint and k == next_ch:
			btn.add_theme_stylebox_override("normal", _key_hint_style)
			btn.add_theme_stylebox_override("hover", _key_hint_style)
		else:
			btn.add_theme_stylebox_override("normal", _key_normal_style)
			btn.add_theme_stylebox_override("hover", _key_normal_style)


func update_stats(hp: int, max_hp: int, score: int, combo: int, phase_text: String, elapsed: float) -> void:
	var hearts := ""
	for i in range(max_hp):
		hearts += "♥" if i < hp else "♡"
	_hp_label.text = "HP " + hearts
	_score_label.text = "SCORE %d  |  COMBO x%d" % [score, combo]
	_phase_label.text = phase_text
	_timer_label.text = "%.1fs" % elapsed


func update_target_display(locked_zombie: Zombie3D, other_words: Array[String]) -> void:
	if locked_zombie == null or locked_zombie.is_dead:
		_target_meta_label.text = "第一身推進中 — 留意前方轉角"
		_danger_bar.value = 0.0
		_word_rich.text = "[center][color=#6ea6cc]MOVING THROUGH ALLEY...[/color][/center]"
		_queue_label.text = ""
		_highlight_next_key("")
		return

	var dist := locked_zombie.get_distance_to_player()
	var danger := clampf((12.0 - dist) / 10.2 * 100.0, 0.0, 100.0)
	_danger_bar.value = danger
	_target_meta_label.text = "🎯 鎖定：%s  •  距離 %.1fm" % [locked_zombie.display_name, dist]

	var w := locked_zombie.word
	var idx := locked_zombie.typed_count
	var done_part := w.substr(0, idx)
	var next_part := w.substr(idx, 1) if idx < w.length() else ""
	var rest_part := w.substr(idx + 1) if idx + 1 < w.length() else ""

	_word_rich.text = "[center][b][color=#36ff9a]%s[/color][color=#ffd93b][u]%s[/u][/color][color=#f5f8ff]%s[/color][/b][/center]" % [
		done_part, next_part, rest_part
	]
	_highlight_next_key(next_part)

	if other_words.is_empty():
		_queue_label.text = ""
	else:
		_queue_label.text = "其他目標（可直接打首字母切換鎖定）： " + "  •  ".join(other_words)


func flash_wrong_key() -> void:
	_wrong_flash_ttl = 0.16
	_typing_panel.add_theme_stylebox_override("panel", _typing_panel_error_style)


func flash_hurt() -> void:
	_hurt_alpha = 0.65


func show_banner(msg: String, duration: float = 1.6, col: Color = Color(1.0, 0.88, 0.22)) -> void:
	_banner_label.text = msg
	_banner_label.add_theme_color_override("font_color", col)
	_banner_ttl = duration


func show_end_screen(victory: bool, score: int, accuracy: float, wpm: float, max_combo: int, elapsed: float) -> void:
	_end_overlay.visible = true
	if victory:
		_end_title.text = "旺角窄巷 30 秒切片完成！"
		_end_title.add_theme_color_override("font_color", Color(0.25, 1.0, 0.65))
	else:
		_end_title.text = "行動失敗 — 遭到喪屍撲倒"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.24, 0.30))

	_end_stats.text = "分數：%d   |   準確率：%.1f%%\n打字速度：%.0f WPM   |   最高連擊：x%d\n通關時間：%.1f 秒" % [
		score, accuracy, wpm, max_combo, elapsed
	]


func hide_overlays() -> void:
	_start_overlay.visible = false
	_end_overlay.visible = false


func _process(delta: float) -> void:
	if _hurt_alpha > 0.005:
		_hurt_alpha = lerpf(_hurt_alpha, 0.0, minf(1.0, delta * 4.5))
		_hurt_overlay.color.a = _hurt_alpha
	else:
		_hurt_overlay.color.a = 0.0

	if _banner_ttl > 0.0:
		_banner_ttl -= delta
		if _banner_ttl <= 0.0:
			_banner_label.text = ""

	if _wrong_flash_ttl > 0.0:
		_wrong_flash_ttl -= delta
		if _wrong_flash_ttl <= 0.0:
			_typing_panel.add_theme_stylebox_override("panel", _typing_panel_normal_style)
