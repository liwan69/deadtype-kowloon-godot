extends CanvasLayer
class_name TypingHUD

## v4.0 Sprint A Fixed Typing HUD:
## - Bundled hk_arcade_bold.otf (0 missing glyphs on iPhone Xogot!)
## - Zero per-frame layout stutter (dirty-checked labels & 2-key highlight diffs)
## - HK-AMS Cantonese Tactical Radio briefing panel
## - 1-Tap HK-870 Shotgun Blast button (or SPACE / 1 on PC)
## - Dual Word Dictionary Toggle (英文街機 ↔ 港式粵拼 with Cantonese meaning hints!)
## - Urgent Cleaver Intercept lock state + Bullet-Time cyan glow overlay

signal letter_pressed(ch: String)
signal shotgun_pressed
signal dict_mode_toggled(use_cantonese: bool)
signal start_requested
signal restart_requested

var _root_ui: Control
var _top_bar: PanelContainer
var _hp_label: Label
var _score_label: Label
var _phase_label: Label
var _timer_label: Label
var _bt_label: Label
var _bt_bar: ProgressBar
var _banner_label: Label

var _radio_panel: PanelContainer
var _radio_speaker: Label
var _radio_text: Label

var _event_label: Label
var _queue_label: Label
var _typing_panel: PanelContainer
var _target_meta_label: Label
var _danger_bar: ProgressBar
var _word_rich: RichTextLabel
var _shotgun_btn: Button

var _kbd_container: PanelContainer
var _kbd_toggle_btn: Button
var _hint_toggle_btn: Button
var _dict_top_btn: Button
var _dict_start_btn: Button
var _key_buttons: Dictionary = {}
var _key_normal_style: StyleBoxFlat
var _key_hint_style: StyleBoxFlat
var _key_pressed_style: StyleBoxFlat

var _hurt_overlay: ColorRect
var _bullet_time_overlay: ColorRect
var _start_overlay: Control
var _end_overlay: Control
var _end_title: Label
var _end_stats: Label

var _show_keyboard: bool = true
var _show_key_hint: bool = true
var _use_cantonese_dict: bool = false
var _current_next_letter: String = ""
var _hurt_alpha: float = 0.0
var _banner_ttl: float = 0.0
var _radio_ttl: float = 0.0
var _wrong_flash_ttl: float = 0.0

var _typing_panel_normal_style: StyleBoxFlat
var _typing_panel_error_style: StyleBoxFlat
var _typing_panel_lpg_style: StyleBoxFlat
var _typing_panel_cleaver_style: StyleBoxFlat
var _shotgun_ready_style: StyleBoxFlat
var _shotgun_empty_style: StyleBoxFlat
var _bt_bar_bg_style: StyleBoxFlat
var _bt_bar_charge_style: StyleBoxFlat
var _bt_bar_active_style: StyleBoxFlat

var _safe_top_inset: float = 12.0
const TOP_BAR_HEIGHT := 102.0
const RADIO_PANEL_HEIGHT := 76.0
const BANNER_HEIGHT := 40.0

# Dirty-check caches (zero per-frame UI rebuilds!)
var _last_hp: int = -1
var _last_score: int = -1
var _last_combo: int = -1
var _last_phase: String = ""
var _last_timer_tenths: int = -1
var _last_shells: int = -1
var _last_bt_active: bool = false
var _last_bt_charge: int = -1
var _last_bt_tenths: int = -1
var _last_word_bbcode: String = ""
var _last_meta_text: String = ""
var _last_queue_text: String = ""
var _last_event_text: String = ""
var _last_lock_mode: String = "normal"


func _ready() -> void:
	layer = 10
	_show_keyboard = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")

	_root_ui = Control.new()
	_root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ui.mouse_filter = Control.MOUSE_FILTER_PASS

	var font_path := "res://assets/fonts/hk_arcade_bold.otf"
	if ResourceLoader.exists(font_path):
		var f := load(font_path) as Font
		if f != null:
			var ui_theme := Theme.new()
			ui_theme.default_font = f
			_root_ui.theme = ui_theme
	add_child(_root_ui)

	_build_overlays()
	_build_top_bar()
	_build_radio_panel()
	_build_banner()
	_build_bottom_dock()
	_build_start_overlay()
	_build_end_overlay()
	_apply_top_safe_layout()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_apply_top_safe_layout)
	_sync_dict_buttons()
	_apply_keyboard_visibility()


func _make_box_style(bg: Color, border: Color, radius: int = 10, border_w: int = 2, pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_overlays() -> void:
	_hurt_overlay = ColorRect.new()
	_hurt_overlay.color = Color(0.85, 0.03, 0.06, 0.0)
	_hurt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_hurt_overlay)

	_bullet_time_overlay = ColorRect.new()
	_bullet_time_overlay.color = Color(0.05, 0.72, 1.0, 0.0)
	_bullet_time_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bullet_time_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_bullet_time_overlay)


func _compute_safe_top_inset() -> float:
	var is_mobile: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")
	var min_inset: float = 20.0 if is_mobile else 12.0
	var max_inset: float = 110.0 if is_mobile else 48.0
	var safe_inset: float = min_inset
	var safe_area: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2.ZERO
	if safe_area.position.y > 0 and win_size.y > 0 and vp_size.y > 0.0:
		var scale_y: float = vp_size.y / float(win_size.y)
		if is_mobile:
			safe_inset = float(safe_area.position.y) * scale_y + 8.0
		else:
			var win_pos: Vector2i = DisplayServer.window_get_position()
			if win_pos.y < safe_area.position.y:
				safe_inset = float(safe_area.position.y - win_pos.y) * scale_y + 8.0
	return clampf(safe_inset, min_inset, max_inset)


func _apply_top_safe_layout() -> void:
	_safe_top_inset = _compute_safe_top_inset()
	if _top_bar != null:
		_top_bar.offset_top = _safe_top_inset
		_top_bar.offset_bottom = _safe_top_inset + TOP_BAR_HEIGHT
	var radio_top: float = _safe_top_inset + TOP_BAR_HEIGHT + 6.0
	if _radio_panel != null:
		_radio_panel.offset_top = radio_top
		_radio_panel.offset_bottom = radio_top + RADIO_PANEL_HEIGHT
	var banner_top: float = radio_top + RADIO_PANEL_HEIGHT + 6.0
	if _banner_label != null:
		_banner_label.offset_top = banner_top
		_banner_label.offset_bottom = banner_top + BANNER_HEIGHT


func _build_top_bar() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 8
	_top_bar.offset_right = -8
	_top_bar.offset_top = _safe_top_inset
	_top_bar.offset_bottom = _safe_top_inset + TOP_BAR_HEIGHT
	_top_bar.add_theme_stylebox_override("panel", _make_box_style(Color(0.03, 0.04, 0.08, 0.85), Color(0.15, 0.78, 0.95, 0.65), 12, 2, 10, 6))
	_root_ui.add_child(_top_bar)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_top_bar.add_child(vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 5)
	vbox.add_child(row1)

	_hp_label = Label.new()
	_hp_label.text = "♥♥♥♥♥"
	_hp_label.add_theme_font_size_override("font_size", 18)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.42))
	row1.add_child(_hp_label)

	_score_label = Label.new()
	_score_label.text = "0 | x0"
	_score_label.add_theme_font_size_override("font_size", 16)
	_score_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	row1.add_child(_score_label)

	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(sp1)

	var btn_style := _make_box_style(Color(0.12, 0.16, 0.25, 0.92), Color(0.35, 0.50, 0.72, 0.85), 6, 1, 6, 3)

	_dict_top_btn = Button.new()
	_dict_top_btn.text = "詞:英"
	_dict_top_btn.focus_mode = Control.FOCUS_NONE
	_dict_top_btn.add_theme_font_size_override("font_size", 13)
	_dict_top_btn.add_theme_color_override("font_color", Color(0.30, 0.96, 1.0))
	_dict_top_btn.add_theme_stylebox_override("normal", btn_style)
	_dict_top_btn.pressed.connect(_on_toggle_dict_mode)
	row1.add_child(_dict_top_btn)

	_hint_toggle_btn = Button.new()
	_hint_toggle_btn.text = "提示:開"
	_hint_toggle_btn.focus_mode = Control.FOCUS_NONE
	_hint_toggle_btn.add_theme_font_size_override("font_size", 13)
	_hint_toggle_btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_hint_toggle_btn.add_theme_stylebox_override("normal", btn_style)
	_hint_toggle_btn.pressed.connect(_on_toggle_hint)
	row1.add_child(_hint_toggle_btn)

	_kbd_toggle_btn = Button.new()
	_kbd_toggle_btn.text = "鍵盤:開"
	_kbd_toggle_btn.focus_mode = Control.FOCUS_NONE
	_kbd_toggle_btn.add_theme_font_size_override("font_size", 13)
	_kbd_toggle_btn.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_kbd_toggle_btn.add_theme_stylebox_override("normal", btn_style)
	_kbd_toggle_btn.pressed.connect(_on_toggle_keyboard)
	row1.add_child(_kbd_toggle_btn)

	var retry_btn := Button.new()
	retry_btn.text = "重玩"
	retry_btn.focus_mode = Control.FOCUS_NONE
	retry_btn.add_theme_font_size_override("font_size", 13)
	retry_btn.add_theme_color_override("font_color", Color(1.0, 0.75, 0.80))
	retry_btn.add_theme_stylebox_override("normal", btn_style)
	retry_btn.pressed.connect(func(): restart_requested.emit())
	row1.add_child(retry_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	vbox.add_child(row2)

	_phase_label = Label.new()
	_phase_label.text = "BEAT 1/5 旺角霓虹巷口"
	_phase_label.add_theme_font_size_override("font_size", 15)
	_phase_label.add_theme_color_override("font_color", Color(0.25, 0.92, 1.0))
	row2.add_child(_phase_label)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(sp2)

	_timer_label = Label.new()
	_timer_label.text = "00.0s"
	_timer_label.add_theme_font_size_override("font_size", 15)
	_timer_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	row2.add_child(_timer_label)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 8)
	vbox.add_child(row3)

	_bt_label = Label.new()
	_bt_label.text = "連擊充能 0/15"
	_bt_label.add_theme_font_size_override("font_size", 12)
	_bt_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	row3.add_child(_bt_label)

	_bt_bar_bg_style = _make_box_style(Color(0.08, 0.11, 0.18, 0.92), Color(0.22, 0.36, 0.54, 0.75), 5, 1, 0, 0)
	_bt_bar_charge_style = _make_box_style(Color(0.96, 0.66, 0.18, 0.96), Color(1.0, 0.88, 0.45, 0.95), 5, 1, 0, 0)
	_bt_bar_active_style = _make_box_style(Color(0.18, 0.94, 1.0, 1.0), Color(0.76, 1.0, 1.0, 1.0), 5, 1, 0, 0)

	_bt_bar = ProgressBar.new()
	_bt_bar.min_value = 0.0
	_bt_bar.max_value = 15.0
	_bt_bar.value = 0.0
	_bt_bar.show_percentage = false
	_bt_bar.custom_minimum_size = Vector2(100, 10)
	_bt_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bt_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bt_bar.add_theme_stylebox_override("background", _bt_bar_bg_style)
	_bt_bar.add_theme_stylebox_override("fill", _bt_bar_charge_style)
	row3.add_child(_bt_bar)


func _build_radio_panel() -> void:
	# HK-AMS Cantonese Tactical Radio Briefing Box (appears cleanly during rail transitions)
	var radio_top: float = _safe_top_inset + TOP_BAR_HEIGHT + 6.0
	_radio_panel = PanelContainer.new()
	_radio_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_radio_panel.offset_left = 10
	_radio_panel.offset_right = -10
	_radio_panel.offset_top = radio_top
	_radio_panel.offset_bottom = radio_top + RADIO_PANEL_HEIGHT
	_radio_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.03, 0.08, 0.14, 0.90), Color(0.18, 0.92, 0.78, 0.88), 10, 2, 12, 7))
	_radio_panel.visible = false
	_radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_radio_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 2)
	_radio_panel.add_child(rvbox)

	_radio_speaker = Label.new()
	_radio_speaker.text = "[無線電] 陳Sir • HK-AMS 總部"
	_radio_speaker.add_theme_font_size_override("font_size", 13)
	_radio_speaker.add_theme_color_override("font_color", Color(0.25, 1.0, 0.78))
	rvbox.add_child(_radio_speaker)

	_radio_text = Label.new()
	_radio_text.text = ""
	_radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_text.add_theme_font_size_override("font_size", 15)
	_radio_text.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	rvbox.add_child(_radio_text)


func _build_banner() -> void:
	var banner_top: float = _safe_top_inset + TOP_BAR_HEIGHT + 6.0 + RADIO_PANEL_HEIGHT + 6.0
	_banner_label = Label.new()
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner_label.offset_left = 12
	_banner_label.offset_right = -12
	_banner_label.offset_top = banner_top
	_banner_label.offset_bottom = banner_top + BANNER_HEIGHT
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_label.text = ""
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_banner_label)


func _build_bottom_dock() -> void:
	var dock := VBoxContainer.new()
	dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 6
	dock.offset_right = -6
	dock.offset_bottom = -8
	dock.offset_top = -375
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.add_theme_constant_override("separation", 5)
	dock.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_ui.add_child(dock)

	_event_label = Label.new()
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_label.add_theme_font_size_override("font_size", 15)
	_event_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18))
	_event_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_event_label.add_theme_constant_override("outline_size", 4)
	_event_label.text = ""
	dock.add_child(_event_label)

	_queue_label = Label.new()
	_queue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_queue_label.add_theme_font_size_override("font_size", 14)
	_queue_label.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
	_queue_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_queue_label.add_theme_constant_override("outline_size", 4)
	_queue_label.text = ""
	dock.add_child(_queue_label)

	# Row holding FIXED Typing Box + 1-Tap HK-870 Shotgun Blast Button
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	dock.add_child(center)

	var typing_row := HBoxContainer.new()
	typing_row.add_theme_constant_override("separation", 6)
	center.add_child(typing_row)

	_typing_panel_normal_style = _make_box_style(Color(0.04, 0.05, 0.10, 0.92), Color(1.0, 0.22, 0.56, 0.95), 14, 3, 12, 7)
	_typing_panel_error_style = _make_box_style(Color(0.32, 0.04, 0.06, 0.96), Color(1.0, 0.16, 0.16, 1.0), 14, 3, 12, 7)
	_typing_panel_lpg_style = _make_box_style(Color(0.18, 0.08, 0.02, 0.95), Color(1.0, 0.72, 0.10, 1.0), 14, 3, 12, 7)
	_typing_panel_cleaver_style = _make_box_style(Color(0.26, 0.03, 0.05, 0.96), Color(1.0, 0.84, 0.12, 1.0), 14, 3, 12, 7)

	_typing_panel = PanelContainer.new()
	_typing_panel.custom_minimum_size = Vector2(276, 92)
	_typing_panel.add_theme_stylebox_override("panel", _typing_panel_normal_style)
	typing_row.add_child(_typing_panel)

	var tvbox := VBoxContainer.new()
	tvbox.add_theme_constant_override("separation", 2)
	_typing_panel.add_child(tvbox)

	var meta_row := HBoxContainer.new()
	tvbox.add_child(meta_row)

	_target_meta_label = Label.new()
	_target_meta_label.text = "推進中 — 準備射擊"
	_target_meta_label.add_theme_font_size_override("font_size", 13)
	_target_meta_label.add_theme_color_override("font_color", Color(0.35, 0.92, 1.0))
	meta_row.add_child(_target_meta_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(sp)

	_danger_bar = ProgressBar.new()
	_danger_bar.custom_minimum_size = Vector2(68, 12)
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
	_word_rich.add_theme_font_size_override("normal_font_size", 34)
	_word_rich.add_theme_font_size_override("bold_font_size", 34)
	_word_rich.text = "[center][color=#7f9bb8]MOVING...[/color][/center]"
	tvbox.add_child(_word_rich)

	# 1-Tap HK-870 Shotgun Blast Button right next to Fixed Typing Box!
	_shotgun_ready_style = _make_box_style(Color(0.75, 0.18, 0.08, 0.96), Color(1.0, 0.76, 0.20, 1.0), 14, 3, 8, 6)
	_shotgun_empty_style = _make_box_style(Color(0.12, 0.13, 0.17, 0.85), Color(0.32, 0.35, 0.42, 0.8), 14, 2, 8, 6)

	_shotgun_btn = Button.new()
	_shotgun_btn.text = "散彈\nx3"
	_shotgun_btn.focus_mode = Control.FOCUS_NONE
	_shotgun_btn.custom_minimum_size = Vector2(72, 92)
	_shotgun_btn.add_theme_font_size_override("font_size", 18)
	_shotgun_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_shotgun_btn.add_theme_stylebox_override("normal", _shotgun_ready_style)
	_shotgun_btn.add_theme_stylebox_override("hover", _shotgun_ready_style)
	_shotgun_btn.add_theme_stylebox_override("pressed", _typing_panel_error_style)
	_shotgun_btn.button_down.connect(func():
		if not _start_overlay.visible and not _end_overlay.visible:
			shotgun_pressed.emit()
	)
	typing_row.add_child(_shotgun_btn)

	# Built-in Zero-Latency Arcade QWERTY Keyboard
	_kbd_container = PanelContainer.new()
	_kbd_container.add_theme_stylebox_override("panel", _make_box_style(Color(0.03, 0.04, 0.08, 0.90), Color(0.22, 0.30, 0.45, 0.85), 14, 2, 6, 6))
	dock.add_child(_kbd_container)

	_key_normal_style = _make_box_style(Color(0.12, 0.15, 0.23, 0.98), Color(0.36, 0.44, 0.62, 0.9), 8, 2, 2, 2)
	_key_hint_style = _make_box_style(Color(1.0, 0.82, 0.14, 1.0), Color(1.0, 0.96, 0.65, 1.0), 8, 3, 2, 2)
	_key_pressed_style = _make_box_style(Color(0.95, 0.18, 0.48, 1.0), Color(1.0, 0.88, 0.4, 1.0), 8, 2, 2, 2)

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
			btn.custom_minimum_size = Vector2(28, 52)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", 22)
			btn.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(0.97, 0.98, 1.0))
			btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
			btn.add_theme_stylebox_override("normal", _key_normal_style)
			btn.add_theme_stylebox_override("hover", _key_normal_style)
			btn.add_theme_stylebox_override("pressed", _key_pressed_style)
			btn.button_down.connect(_on_virtual_key_down.bind(ch))
			rhbox.add_child(btn)
			_key_buttons[ch] = btn


func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.color = Color(0.02, 0.025, 0.05, 0.80)
	_start_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ui.add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(348, 348)
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.06, 0.12, 0.96), Color(1.0, 0.2, 0.55, 0.95), 18, 3, 18, 18))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "DEADTYPE: KOWLOON"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.25, 0.58))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "旺角霓虹雨夜窄巷 3D v4.0 (Sprint A)\n4 款港式喪屍 × 菜刀空中截擊 × 散彈轟擊\n特遣隊無線電劇本 × 連擊子彈時間"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0))
	vbox.add_child(sub)

	# Word Dictionary Mode Switcher
	_dict_start_btn = Button.new()
	_dict_start_btn.text = "詞庫模式：標準英文街機 (按此切換粵拼)"
	_dict_start_btn.custom_minimum_size = Vector2(296, 44)
	_dict_start_btn.add_theme_font_size_override("font_size", 15)
	_dict_start_btn.add_theme_color_override("font_color", Color(0.30, 0.96, 1.0))
	_dict_start_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.08, 0.14, 0.24, 0.95), Color(0.22, 0.85, 1.0, 0.9), 10, 2))
	_dict_start_btn.pressed.connect(_on_toggle_dict_mode)
	var dcenter := CenterContainer.new()
	dcenter.add_child(_dict_start_btn)
	vbox.add_child(dcenter)

	var btn := Button.new()
	btn.text = "▶ 開始旺角窄巷行動"
	btn.custom_minimum_size = Vector2(296, 56)
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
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
	_end_overlay.color = Color(0.02, 0.025, 0.05, 0.82)
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	_root_ui.add_child(_end_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(348, 310)
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.13, 0.96), Color(0.15, 0.92, 1.0, 0.95), 18, 3, 18, 18))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	_end_title = Label.new()
	_end_title.text = "旺角窄巷肅清完成！"
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 25)
	_end_title.add_theme_color_override("font_color", Color(0.25, 1.0, 0.65))
	vbox.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 16)
	_end_stats.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	vbox.add_child(_end_stats)

	var btn := Button.new()
	btn.text = "▶ 再玩一次"
	btn.custom_minimum_size = Vector2(260, 54)
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.08, 0.62, 0.85, 1.0), Color(0.75, 0.98, 1.0, 1.0), 12, 2))
	btn.pressed.connect(func():
		_end_overlay.visible = false
		restart_requested.emit()
	)
	var bcenter := CenterContainer.new()
	bcenter.add_child(btn)
	vbox.add_child(bcenter)


func _sync_dict_buttons() -> void:
	if _use_cantonese_dict:
		if _dict_start_btn != null:
			_dict_start_btn.text = "詞庫模式：港式粵拼搞笑 (按此切換英文)"
			_dict_start_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
		if _dict_top_btn != null:
			_dict_top_btn.text = "詞:粵"
			_dict_top_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	else:
		if _dict_start_btn != null:
			_dict_start_btn.text = "詞庫模式：標準英文街機 (按此切換粵拼)"
			_dict_start_btn.add_theme_color_override("font_color", Color(0.30, 0.96, 1.0))
		if _dict_top_btn != null:
			_dict_top_btn.text = "詞:英"
			_dict_top_btn.add_theme_color_override("font_color", Color(0.30, 0.96, 1.0))


func _on_toggle_dict_mode() -> void:
	_use_cantonese_dict = not _use_cantonese_dict
	_sync_dict_buttons()
	dict_mode_toggled.emit(_use_cantonese_dict)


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
		if ke.keycode == KEY_SPACE or ke.keycode == KEY_1:
			shotgun_pressed.emit()
			get_viewport().set_input_as_handled()
		elif ke.keycode >= KEY_A and ke.keycode <= KEY_Z:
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
	var prev := _current_next_letter
	_current_next_letter = ""
	_highlight_next_key(prev)


func _apply_keyboard_visibility() -> void:
	_kbd_container.visible = _show_keyboard
	_kbd_toggle_btn.text = "鍵盤:開" if _show_keyboard else "鍵盤:關"


func _set_key_highlighted(k: String, on: bool) -> void:
	if not _key_buttons.has(k):
		return
	var btn: Button = _key_buttons[k]
	if on:
		btn.add_theme_stylebox_override("normal", _key_hint_style)
		btn.add_theme_stylebox_override("hover", _key_hint_style)
		btn.add_theme_color_override("font_color", Color(0.05, 0.05, 0.08))
		btn.add_theme_color_override("font_hover_color", Color(0.05, 0.05, 0.08))
	else:
		btn.add_theme_stylebox_override("normal", _key_normal_style)
		btn.add_theme_stylebox_override("hover", _key_normal_style)
		btn.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.97, 0.98, 1.0))


func _highlight_next_key(next_ch: String) -> void:
	var target_ch := next_ch if _show_key_hint else ""
	if target_ch == _current_next_letter:
		return
	if not _current_next_letter.is_empty():
		_set_key_highlighted(_current_next_letter, false)
	_current_next_letter = target_ch
	if not _current_next_letter.is_empty():
		_set_key_highlighted(_current_next_letter, true)


func update_stats(hp: int, max_hp: int, score: int, combo: int, phase_text: String, elapsed: float, shells: int, bt_ttl: float = 0.0) -> void:
	if hp != _last_hp:
		_last_hp = hp
		var hearts := ""
		for i in range(max_hp):
			hearts += "♥" if i < hp else "♡"
		_hp_label.text = hearts

	if score != _last_score or combo != _last_combo:
		_last_score = score
		_last_combo = combo
		_score_label.text = "%d | x%d" % [score, combo]

	if phase_text != _last_phase:
		_last_phase = phase_text
		_phase_label.text = phase_text

	var tenths := int(elapsed * 10.0)
	if tenths != _last_timer_tenths:
		_last_timer_tenths = tenths
		_timer_label.text = "%.1fs" % (float(tenths) * 0.1)

	if shells != _last_shells:
		_last_shells = shells
		_shotgun_btn.text = "散彈\nx%d" % shells
		var st := _shotgun_ready_style if shells > 0 else _shotgun_empty_style
		_shotgun_btn.add_theme_stylebox_override("normal", st)
		_shotgun_btn.add_theme_stylebox_override("hover", st)

	var bt_active: bool = bt_ttl > 0.0
	if bt_active:
		if not _last_bt_active:
			_last_bt_active = true
			_last_bt_charge = -1
			_bt_bar.add_theme_stylebox_override("fill", _bt_bar_active_style)
			_bt_label.add_theme_color_override("font_color", Color(0.22, 0.96, 1.0))
		var bt_tenths: int = maxi(1, int(ceilf(bt_ttl * 10.0)))
		if bt_tenths != _last_bt_tenths:
			_last_bt_tenths = bt_tenths
			_bt_label.text = "★ 子彈時間 %.1fs" % (float(bt_tenths) * 0.1)
			_bt_bar.value = clampf((bt_ttl / 4.5) * 15.0, 0.0, 15.0)
	else:
		var charge: int = combo % 15
		if _last_bt_active:
			_last_bt_active = false
			_last_bt_tenths = -1
			_bt_bar.add_theme_stylebox_override("fill", _bt_bar_charge_style)
			_bt_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
		if charge != _last_bt_charge:
			_last_bt_charge = charge
			_bt_label.text = "連擊充能 %d/15" % charge
			_bt_bar.value = float(charge)


func show_radio(speaker: String, line: String, duration: float = 4.2) -> void:
	_radio_speaker.text = "[無線電] " + speaker
	_radio_text.text = line
	_radio_panel.visible = true
	_radio_ttl = duration


func set_bullet_time_visual(active: bool) -> void:
	_bullet_time_overlay.color.a = 0.14 if active else 0.0


func set_event_hint(msg: String) -> void:
	if msg != _last_event_text:
		_last_event_text = msg
		_event_label.text = msg


func _apply_lock_panel_style(mode: String) -> void:
	if _wrong_flash_ttl > 0.0:
		return
	if mode == "lpg":
		_typing_panel.add_theme_stylebox_override("panel", _typing_panel_lpg_style)
	elif mode == "cleaver":
		_typing_panel.add_theme_stylebox_override("panel", _typing_panel_cleaver_style)
	else:
		_typing_panel.add_theme_stylebox_override("panel", _typing_panel_normal_style)


func update_target_display(target_name: String, word: String, word_hint: String, typed_count: int, dist: float, lock_mode: String, phases_left: int, other_words: Array[String]) -> void:
	if word.is_empty():
		var idle_meta := "第一身推進中 — 留意前方轉角"
		if idle_meta != _last_meta_text:
			_last_meta_text = idle_meta
			_target_meta_label.text = idle_meta
		_danger_bar.value = 0.0
		var idle_bb := "[center][color=#6ea6cc]MOVING...[/color][/center]"
		if idle_bb != _last_word_bbcode:
			_last_word_bbcode = idle_bb
			_word_rich.text = idle_bb
		if _last_queue_text != "":
			_last_queue_text = ""
			_queue_label.text = ""
		if _last_lock_mode != "normal":
			_last_lock_mode = "normal"
			_apply_lock_panel_style("normal")
		_highlight_next_key("")
		return

	if lock_mode != _last_lock_mode:
		_last_lock_mode = lock_mode
		_apply_lock_panel_style(lock_mode)

	var danger := 0.0 if lock_mode == "lpg" else clampf((12.0 - dist) / 10.2 * 100.0, 0.0, 100.0)
	_danger_bar.value = danger

	var hint_tag := (" (%s)" % word_hint) if not word_hint.is_empty() else ""
	var phase_tag := (" [階段%d]" % phases_left) if phases_left > 1 else ""
	var meta := ""
	if lock_mode == "lpg":
		meta = "[石油氣罐] %s%s" % [target_name, hint_tag]
	elif lock_mode == "cleaver":
		meta = "⚠ 空中截擊飛刀%s • %.1fm" % [hint_tag, dist]
	else:
		meta = "%s%s%s • %.1fm" % [target_name, phase_tag, hint_tag, dist]

	if meta != _last_meta_text:
		_last_meta_text = meta
		_target_meta_label.text = meta

	var done_part := word.substr(0, typed_count)
	var next_part := word.substr(typed_count, 1) if typed_count < word.length() else ""
	var rest_part := word.substr(typed_count + 1) if typed_count + 1 < word.length() else ""
	var bb := "[center][b][color=#36ff9a]%s[/color][color=#ffd93b][u]%s[/u][/color][color=#f5f8ff]%s[/color][/b][/center]" % [
		done_part, next_part, rest_part
	]
	if bb != _last_word_bbcode:
		_last_word_bbcode = bb
		_word_rich.text = bb

	_highlight_next_key(next_part)

	var q_txt := "" if other_words.is_empty() else ("其他目標：" + " • ".join(other_words))
	if q_txt != _last_queue_text:
		_last_queue_text = q_txt
		_queue_label.text = q_txt


func flash_wrong_key() -> void:
	_wrong_flash_ttl = 0.16
	_typing_panel.add_theme_stylebox_override("panel", _typing_panel_error_style)


func flash_hurt() -> void:
	_hurt_alpha = 0.65


func show_banner(msg: String, duration: float = 1.6, col: Color = Color(1.0, 0.88, 0.22)) -> void:
	_banner_label.text = msg
	_banner_label.add_theme_color_override("font_color", col)
	_banner_ttl = duration


func show_end_screen(victory: bool, score: int, accuracy: float, wpm: float, max_combo: int, elapsed: float, hostage_saved: bool, parries: int) -> void:
	_end_overlay.visible = true
	_radio_panel.visible = false
	var rank := "C"
	if victory:
		if accuracy >= 90.0 and score >= 4800:
			rank = "S"
		elif accuracy >= 80.0 and score >= 3400:
			rank = "A"
		else:
			rank = "B"
		_end_title.text = "旺角窄巷完成！評級 ★ %s" % rank
		_end_title.add_theme_color_override("font_color", Color(0.25, 1.0, 0.65))
	else:
		_end_title.text = "行動失敗 — 遭到喪屍撲倒"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.24, 0.30))

	var rescue_str := "成功獲救" if hostage_saved else "未獲救"
	_end_stats.text = "分數：%d  |  準確率：%.1f%%\n速度：%.0f WPM  |  最高連擊：x%d\n空中斬飛刀：%d 次  |  人質：%s\n通關時間：%.1f 秒" % [
		score, accuracy, wpm, max_combo, parries, rescue_str, elapsed
	]


func hide_overlays() -> void:
	_start_overlay.visible = false
	_end_overlay.visible = false


func _process(delta: float) -> void:
	if _hurt_alpha > 0.005:
		_hurt_alpha = lerpf(_hurt_alpha, 0.0, minf(1.0, delta * 4.5))
		_hurt_overlay.color.a = _hurt_alpha
	elif _hurt_overlay.color.a > 0.0:
		_hurt_overlay.color.a = 0.0

	if _banner_ttl > 0.0:
		_banner_ttl -= delta
		if _banner_ttl <= 0.0:
			_banner_label.text = ""

	if _radio_ttl > 0.0:
		_radio_ttl -= delta
		if _radio_ttl <= 0.0:
			_radio_panel.visible = false

	if _wrong_flash_ttl > 0.0:
		_wrong_flash_ttl -= delta
		if _wrong_flash_ttl <= 0.0:
			_apply_lock_panel_style(_last_lock_mode)
