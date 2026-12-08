class_name GameHUD
extends CanvasLayer

signal start_game_requested
signal resume_requested
signal restart_requested
signal quit_to_menu_requested
signal quit_game_requested

const JUMPSCARE_DURATION := 1.7

var _hud_root: Control
var _timer_label: Label
var _keys_label: Label
var _mode_label: Label
var _speed_label: Label
var _stamina_bar: ProgressBar
var _stamina_fill: StyleBoxFlat
var _flashlight_label: Label
var _noise_label: Label
var _prompt_label: Label
var _banner_label: Label
var _danger_label: Label
var _vhs_overlay: TextureRect
var _vignette_overlay: ColorRect
var _vignette_shader: ShaderMaterial
var _impact_flash: ColorRect

var _jumpscare_root: Control
var _jumpscare_flash: ColorRect
var _jumpscare_face: TextureRect
var _jumpscare_mat: ShaderMaterial
var _jumpscare_vignette: ColorRect
var _jumpscare_vignette_mat: ShaderMaterial
var _jumpscare_timer: float = 0.0
var _jumpscare_active: bool = false

var _dread: float = 0.0
var _dread_beat: float = 0.0

var _menu_root: Control
var _menu_panel: PanelContainer
var _menu_title: Label
var _menu_subtitle: Label
var _records_label: Label
var _mode_btn: OptionButton
var _monster_btn: OptionButton
var _diff_btn: OptionButton
var _sens_slider: HSlider
var _vol_slider: HSlider
var _bhop_check: CheckBox
var _controls_panel: PanelContainer

var _pause_root: Control
var _end_root: Control
var _end_title: Label
var _end_stats: Label

var _banner_timer: float = 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_vhs_and_vignette()
	_build_hud()
	_build_jumpscare()
	_build_main_menu()
	_build_pause_menu()
	_build_end_screen()
	show_main_menu()


func _build_vhs_and_vignette() -> void:
	_vignette_overlay = ColorRect.new()
	_vignette_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_overlay.color = Color(1.0, 1.0, 1.0, 1.0)
	_vignette_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_shader = ShaderMaterial.new()
	_vignette_shader.shader = load("res://assets/shaders/dread_vignette.gdshader")
	_vignette_shader.set_shader_parameter("amount", 0.0)
	_vignette_shader.set_shader_parameter("close", 0.0)
	_vignette_shader.set_shader_parameter("edge_color", Color(0.70, 0.02, 0.02, 1.0))
	_vignette_overlay.material = _vignette_shader
	add_child(_vignette_overlay)

	_vhs_overlay = TextureRect.new()
	_vhs_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vhs_overlay.texture = load("res://assets/textures/tex_vhs_noise.png")
	_vhs_overlay.stretch_mode = TextureRect.STRETCH_TILE
	_vhs_overlay.modulate = Color(1.0, 0.9, 0.9, 0.0)
	_vhs_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vhs_overlay)

	# Full-screen red impact flash that throbs with the approaching predator
	_impact_flash = ColorRect.new()
	_impact_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_impact_flash.color = Color(0.70, 0.0, 0.0, 0.0)
	_impact_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_impact_flash)


func _make_card_style(bg: Color = Color(0.05, 0.06, 0.08, 0.78), border: Color = Color(0.35, 0.42, 0.50, 0.55)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(12)
	return sb


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Top-left status box (Timer + Keys)
	var tl_panel := PanelContainer.new()
	tl_panel.add_theme_stylebox_override("panel", _make_card_style())
	tl_panel.position = Vector2(20, 20)
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tl_panel)

	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_box)

	_mode_label = Label.new()
	_mode_label.add_theme_font_size_override("font_size", 13)
	_mode_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90))
	tl_box.add_child(_mode_label)

	_timer_label = Label.new()
	_timer_label.text = "Время: 00:00.00"
	_timer_label.add_theme_font_size_override("font_size", 22)
	_timer_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	tl_box.add_child(_timer_label)

	_keys_label = Label.new()
	_keys_label.text = "Ключи: 0 / 5"
	_keys_label.add_theme_font_size_override("font_size", 18)
	_keys_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.30))
	tl_box.add_child(_keys_label)

	# Top-right compact GMod hints + Speedometer
	var tr_panel := PanelContainer.new()
	tr_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.04, 0.05, 0.07, 0.65)))
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -350
	tr_panel.offset_top = 20
	tr_panel.offset_right = -20
	tr_panel.offset_bottom = 112
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tr_panel)

	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 4)
	tr_panel.add_child(tr_box)

	var hint := Label.new()
	hint.text = "[WASD] Ходьба  [Shift] Спринт  [Space] Распрыжка\n[Ctrl] Присед  [F] Фонарик  [E] Дверь/Ключ  [Esc] Пауза"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.74, 0.78, 0.84))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr_box.add_child(hint)

	_speed_label = Label.new()
	_speed_label.text = "Скорость: 0.0 м/с"
	_speed_label.add_theme_font_size_override("font_size", 14)
	_speed_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr_box.add_child(_speed_label)

	# Bottom-left Stamina + Flashlight
	var bl_panel := PanelContainer.new()
	bl_panel.add_theme_stylebox_override("panel", _make_card_style())
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.offset_left = 20
	bl_panel.offset_top = -124
	bl_panel.offset_right = 330
	bl_panel.offset_bottom = -20
	bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bl_panel)

	var bl_box := VBoxContainer.new()
	bl_box.add_theme_constant_override("separation", 6)
	bl_panel.add_child(bl_box)

	var stam_row := HBoxContainer.new()
	bl_box.add_child(stam_row)
	var stam_lbl := Label.new()
	stam_lbl.text = "ВЫНОСЛИВОСТЬ"
	stam_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stam_lbl.add_theme_font_size_override("font_size", 13)
	stam_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	stam_row.add_child(stam_lbl)

	_flashlight_label = Label.new()
	_flashlight_label.text = "[F] Фонарик: ВКЛ"
	_flashlight_label.add_theme_font_size_override("font_size", 13)
	_flashlight_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
	stam_row.add_child(_flashlight_label)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.min_value = 0.0
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	_stamina_bar.custom_minimum_size = Vector2(280, 14)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.12, 0.14, 0.17, 0.9)
	bg_sb.set_corner_radius_all(3)
	_stamina_fill = StyleBoxFlat.new()
	_stamina_fill.bg_color = Color(0.28, 0.82, 0.95)
	_stamina_fill.set_corner_radius_all(3)
	_stamina_bar.add_theme_stylebox_override("background", bg_sb)
	_stamina_bar.add_theme_stylebox_override("fill", _stamina_fill)
	bl_box.add_child(_stamina_bar)

	_noise_label = Label.new()
	_noise_label.text = "ЗВУК: ТИХО (Ctrl — бесшумно)"
	_noise_label.add_theme_font_size_override("font_size", 12)
	_noise_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.62))
	bl_box.add_child(_noise_label)

	# Center Crosshair
	var cross := ColorRect.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -2
	cross.offset_top = -2
	cross.offset_right = 2
	cross.offset_bottom = 2
	cross.color = Color(1.0, 1.0, 1.0, 0.82)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(cross)

	# Interaction prompt below crosshair
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_label.offset_left = -240
	_prompt_label.offset_top = 26
	_prompt_label.offset_right = 240
	_prompt_label.offset_bottom = 58
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 4)
	_hud_root.add_child(_prompt_label)

	# Top-center banner for objective updates
	_banner_label = Label.new()
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -360
	_banner_label.offset_top = 28
	_banner_label.offset_right = 360
	_banner_label.offset_bottom = 86
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.add_theme_font_size_override("font_size", 19)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	_banner_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	_banner_label.add_theme_constant_override("outline_size", 5)
	_hud_root.add_child(_banner_label)

	# Bottom-center proximity warning
	_danger_label = Label.new()
	_danger_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_danger_label.offset_left = -220
	_danger_label.offset_top = -64
	_danger_label.offset_right = 220
	_danger_label.offset_bottom = -28
	_danger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_danger_label.add_theme_font_size_override("font_size", 17)
	_danger_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.20))
	_danger_label.visible = false
	_hud_root.add_child(_danger_label)


func _build_jumpscare() -> void:
	_jumpscare_root = Control.new()
	_jumpscare_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_root.visible = false
	_jumpscare_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_jumpscare_root)

	_jumpscare_flash = ColorRect.new()
	_jumpscare_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_flash.color = Color(0.05, 0.0, 0.0, 1.0)
	_jumpscare_root.add_child(_jumpscare_flash)

	_jumpscare_face = TextureRect.new()
	_jumpscare_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_face.texture = load("res://assets/textures/tex_nextbot_jumpscare.png")
	_jumpscare_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_jumpscare_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_jumpscare_face.pivot_offset = Vector2(576, 324)
	_jumpscare_mat = ShaderMaterial.new()
	_jumpscare_mat.shader = load("res://assets/shaders/jumpscare_face.gdshader")
	_jumpscare_mat.set_shader_parameter("progress", 0.0)
	_jumpscare_mat.set_shader_parameter("glitch", 1.0)
	_jumpscare_mat.set_shader_parameter("flash", 0.0)
	_jumpscare_mat.set_shader_parameter("invert", 0.0)
	_jumpscare_face.material = _jumpscare_mat
	_jumpscare_root.add_child(_jumpscare_face)

	# Blood-red vignette that snaps shut over the face
	_jumpscare_vignette = ColorRect.new()
	_jumpscare_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_vignette.color = Color(1.0, 1.0, 1.0, 1.0)
	_jumpscare_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jumpscare_vignette_mat = ShaderMaterial.new()
	_jumpscare_vignette_mat.shader = load("res://assets/shaders/dread_vignette.gdshader")
	_jumpscare_vignette_mat.set_shader_parameter("amount", 0.0)
	_jumpscare_vignette_mat.set_shader_parameter("close", 0.0)
	_jumpscare_vignette_mat.set_shader_parameter("edge_color", Color(0.05, 0.0, 0.0, 1.0))
	_jumpscare_vignette.material = _jumpscare_vignette_mat
	_jumpscare_root.add_child(_jumpscare_vignette)


func _build_main_menu() -> void:
	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.01, 0.015, 0.025, 0.56)
	_menu_root.add_child(dimmer)

	_menu_panel = PanelContainer.new()
	_menu_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.04, 0.05, 0.07, 0.90), Color(0.45, 0.14, 0.14, 0.8)))
	_menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	_menu_panel.offset_left = -260
	_menu_panel.offset_top = -295
	_menu_panel.offset_right = 260
	_menu_panel.offset_bottom = 295
	_menu_root.add_child(_menu_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_menu_panel.add_child(vb)

	_menu_title = Label.new()
	_menu_title.text = "ЗАБРОШЕННАЯ ШКОЛА"
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_title.add_theme_font_size_override("font_size", 30)
	_menu_title.add_theme_color_override("font_color", Color(0.95, 0.22, 0.20))
	vb.add_child(_menu_title)

	_menu_subtitle = Label.new()
	_menu_subtitle.text = "Garry's Mod / Nextbot Horror"
	_menu_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_subtitle.add_theme_font_size_override("font_size", 14)
	_menu_subtitle.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	vb.add_child(_menu_subtitle)

	_records_label = Label.new()
	_records_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_records_label.add_theme_font_size_override("font_size", 13)
	_records_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.36))
	vb.add_child(_records_label)

	var monster_lbl := Label.new()
	monster_lbl.text = "Выбор персонажа / Монстра:"
	vb.add_child(monster_lbl)
	_monster_btn = OptionButton.new()
	_monster_btn.add_item("NEXTBOT (CLASSIC)", GameSettings.MonsterType.NEXTBOT)
	_monster_btn.add_item("FREDBEAR (IMPOSSIBLE)", GameSettings.MonsterType.FREDBEAR)
	_monster_btn.selected = GameSettings.monster_type
	_monster_btn.item_selected.connect(func(idx: int):
		GameSettings.monster_type = _monster_btn.get_item_id(idx)
		GameSettings.save_settings()
	)
	vb.add_child(_monster_btn)

	var mode_lbl := Label.new()
	mode_lbl.text = "Режим игры:"
	vb.add_child(mode_lbl)
	_mode_btn = OptionButton.new()
	_mode_btn.add_item("Побег (собрать 5 ключей и открыть ворота)", GameSettings.GameMode.ESCAPE)
	_mode_btn.add_item("Выживание (бесконечная погоня)", GameSettings.GameMode.ENDLESS)
	_mode_btn.selected = GameSettings.game_mode
	_mode_btn.item_selected.connect(func(idx: int):
		GameSettings.game_mode = _mode_btn.get_item_id(idx)
		GameSettings.save_settings()
	)
	vb.add_child(_mode_btn)

	var diff_lbl := Label.new()
	diff_lbl.text = "Сложность:"
	vb.add_child(diff_lbl)
	_diff_btn = OptionButton.new()
	_diff_btn.add_item("Обычный (классический Nextbot)", GameSettings.Difficulty.NORMAL)
	_diff_btn.add_item("Кошмар (быстрый преследователь)", GameSettings.Difficulty.NIGHTMARE)
	_diff_btn.selected = GameSettings.difficulty
	_diff_btn.item_selected.connect(func(idx: int):
		GameSettings.difficulty = _diff_btn.get_item_id(idx)
		GameSettings.save_settings()
	)
	vb.add_child(_diff_btn)

	var sens_lbl := Label.new()
	sens_lbl.text = "Чувствительность мыши:"
	vb.add_child(sens_lbl)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0008
	_sens_slider.max_value = 0.0060
	_sens_slider.step = 0.0002
	_sens_slider.value = GameSettings.mouse_sensitivity
	_sens_slider.value_changed.connect(func(v: float):
		GameSettings.mouse_sensitivity = v
		GameSettings.save_settings()
	)
	vb.add_child(_sens_slider)

	var vol_lbl := Label.new()
	vol_lbl.text = "Громкость звука:"
	vb.add_child(vol_lbl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.05
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = GameSettings.master_volume
	_vol_slider.value_changed.connect(func(v: float):
		GameSettings.master_volume = v
		GameSettings.apply_audio_volume()
		GameSettings.save_settings()
	)
	vb.add_child(_vol_slider)

	_bhop_check = CheckBox.new()
	_bhop_check.text = "Авто-распрыжка при удержании Пробела (GMod style)"
	_bhop_check.button_pressed = GameSettings.auto_bhop
	_bhop_check.toggled.connect(func(on: bool):
		GameSettings.auto_bhop = on
		GameSettings.save_settings()
	)
	vb.add_child(_bhop_check)

	var play_btn := Button.new()
	play_btn.text = "НАЧАТЬ ПОГОНЮ"
	play_btn.custom_minimum_size = Vector2(0, 44)
	play_btn.pressed.connect(func(): start_game_requested.emit())
	vb.add_child(play_btn)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "Управление"
	ctrl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_btn.pressed.connect(func(): _controls_panel.visible = not _controls_panel.visible)
	btn_row.add_child(ctrl_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Выход"
	exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_btn.pressed.connect(func(): quit_game_requested.emit())
	btn_row.add_child(exit_btn)

	# Controls popup
	_controls_panel = PanelContainer.new()
	_controls_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.03, 0.04, 0.06, 0.96)))
	_controls_panel.set_anchors_preset(Control.PRESET_CENTER)
	_controls_panel.offset_left = -240
	_controls_panel.offset_top = -170
	_controls_panel.offset_right = 240
	_controls_panel.offset_bottom = 170
	_controls_panel.visible = false
	_menu_root.add_child(_controls_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 10)
	_controls_panel.add_child(cvb)
	var ctitle := Label.new()
	ctitle.text = "УПРАВЛЕНИЕ И СОВЕТЫ"
	ctitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctitle.add_theme_font_size_override("font_size", 20)
	cvb.add_child(ctitle)

	var ctext := Label.new()
	ctext.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctext.text = (
		"• WASD — движение\n"
		+ "• Мышь — обзор\n"
		+ "• Shift — спринт (ОЧЕНЬ ГРОМКО — враг слышит вас издалека!)\n"
		+ "• Space — прыжок / распрыжка (без Ctrl создаёт громкий шум!)\n"
		+ "• Ctrl / C — присесть (БЕСШУМНО — враг не слышит, можно прятаться и лезть в окна)\n"
		+ "• F — фонарик (выключайте в темноте, чтобы сложнее было заметить)\n"
		+ "• E — открыть/закрыть дверь, взять ключ, открыть ворота\n\n"
		+ "Совет: ИИ выслеживает по звуку шагов, бега и дверей и умеет сам открывать двери. Бег на Shift слышно очень далеко, а на Ctrl вас не слышно!"
	)
	cvb.add_child(ctext)
	var close_c := Button.new()
	close_c.text = "Закрыть"
	close_c.pressed.connect(func(): _controls_panel.visible = false)
	cvb.add_child(close_c)


func _build_pause_menu() -> void:
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.visible = false
	add_child(_pause_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 0.62)
	_pause_root.add_child(bg)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_card_style())
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -180
	panel.offset_top = -135
	panel.offset_right = 180
	panel.offset_bottom = 135
	_pause_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = "ПАУЗА"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)
	vb.add_child(lbl)

	var b_resume := Button.new()
	b_resume.text = "Продолжить"
	b_resume.custom_minimum_size = Vector2(0, 40)
	b_resume.pressed.connect(func(): resume_requested.emit())
	vb.add_child(b_resume)

	var b_restart := Button.new()
	b_restart.text = "Начать заново"
	b_restart.custom_minimum_size = Vector2(0, 40)
	b_restart.pressed.connect(func(): restart_requested.emit())
	vb.add_child(b_restart)

	var b_menu := Button.new()
	b_menu.text = "В главное меню"
	b_menu.custom_minimum_size = Vector2(0, 40)
	b_menu.pressed.connect(func(): quit_to_menu_requested.emit())
	vb.add_child(b_menu)


func _build_end_screen() -> void:
	_end_root = Control.new()
	_end_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_root.visible = false
	add_child(_end_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.01, 0.01, 0.78)
	_end_root.add_child(bg)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.05, 0.07, 0.94)))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -230
	panel.offset_top = -170
	panel.offset_right = 230
	panel.offset_bottom = 170
	_end_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	vb.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 17)
	vb.add_child(_end_stats)

	var b_retry := Button.new()
	b_retry.text = "Играть снова [R]"
	b_retry.custom_minimum_size = Vector2(0, 44)
	b_retry.pressed.connect(func(): restart_requested.emit())
	vb.add_child(b_retry)

	var b_menu := Button.new()
	b_menu.text = "Главное меню"
	b_menu.custom_minimum_size = Vector2(0, 40)
	b_menu.pressed.connect(func(): quit_to_menu_requested.emit())
	vb.add_child(b_menu)


# ---------- STATE API ----------

func show_main_menu() -> void:
	_menu_root.visible = true
	_hud_root.visible = false
	_pause_root.visible = false
	_end_root.visible = false
	_jumpscare_root.visible = false
	_jumpscare_active = false
	if _monster_btn:
		_monster_btn.selected = GameSettings.monster_type
	if _mode_btn:
		_mode_btn.selected = GameSettings.game_mode
	if _diff_btn:
		_diff_btn.selected = GameSettings.difficulty
	set_proximity_fx(0.0, 99.0)
	var rec := "Рекорд выживания: %s" % GameSettings.format_time(GameSettings.best_survival_time)
	if GameSettings.best_escape_time > 0.0:
		rec += "   |   Быстрый побег: %s" % GameSettings.format_time(GameSettings.best_escape_time)
	_records_label.text = rec


func show_gameplay_hud() -> void:
	_menu_root.visible = false
	_hud_root.visible = true
	_pause_root.visible = false
	_end_root.visible = false
	_jumpscare_root.visible = false
	_jumpscare_active = false
	var mode_name := "ПОБЕГ ИЗ ШКОЛЫ" if GameSettings.game_mode == GameSettings.GameMode.ESCAPE else "БЕСКОНЕЧНАЯ ПОГОНЯ"
	var mon_name := "FREDBEAR (IMPOSSIBLE)" if GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR else "NEXTBOT (CLASSIC)"
	_mode_label.text = "РЕЖИМ: %s | %s" % [mode_name, mon_name]
	_keys_label.visible = (GameSettings.game_mode == GameSettings.GameMode.ESCAPE)


func set_paused(paused: bool) -> void:
	_pause_root.visible = paused


func update_timer(sec: float) -> void:
	_timer_label.text = "Время: %s" % GameSettings.format_time(sec)


func update_keys(found: int, total: int) -> void:
	if found >= total:
		_keys_label.text = "Ключи: %d / %d — БЕГИТЕ К ВОРОТАМ!" % [found, total]
		_keys_label.add_theme_color_override("font_color", Color(0.32, 1.0, 0.45))
	else:
		_keys_label.text = "Ключи: %d / %d" % [found, total]
		_keys_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.30))


func update_stamina(ratio: float, exhausted: bool) -> void:
	_stamina_bar.value = ratio * 100.0
	if exhausted:
		_stamina_fill.bg_color = Color(0.95, 0.25, 0.22)
	elif ratio < 0.3:
		_stamina_fill.bg_color = Color(0.95, 0.65, 0.20)
	else:
		_stamina_fill.bg_color = Color(0.28, 0.82, 0.95)


func update_flashlight(is_on: bool) -> void:
	_flashlight_label.text = "[F] Фонарик: ВКЛ" if is_on else "[F] Фонарик: ВЫКЛ"
	_flashlight_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55) if is_on else Color(0.55, 0.58, 0.65))


func update_stealth(noise_radius: float, is_silent: bool) -> void:
	if not _noise_label:
		return
	if is_silent or noise_radius <= 0.1:
		_noise_label.text = "ЗВУК: ТИХО (вас не слышно)"
		_noise_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.62))
	elif noise_radius >= 30.0:
		_noise_label.text = "ЗВУК: ОЧЕНЬ ГРОМКО! (до %.0f м)" % noise_radius
		_noise_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.20))
	elif noise_radius >= 20.0:
		_noise_label.text = "ЗВУК: ГРОМКО! (слышно до %.0f м)" % noise_radius
		_noise_label.add_theme_color_override("font_color", Color(1.0, 0.50, 0.22))
	else:
		_noise_label.text = "ЗВУК: ШАГИ (слышно до %.0f м)" % noise_radius
		_noise_label.add_theme_color_override("font_color", Color(0.98, 0.78, 0.28))


func update_speed(spd: float) -> void:
	_speed_label.text = "Скорость: %.1f м/с" % spd


func update_prompt(text: String) -> void:
	_prompt_label.text = text


func show_banner(text: String, duration: float = 3.5) -> void:
	_banner_label.text = text
	_banner_label.visible = true
	_banner_timer = duration


func set_proximity_fx(prox: float, dist: float) -> void:
	var p := clampf(prox, 0.0, 1.0)
	_dread = p
	if _vignette_shader:
		_vignette_shader.set_shader_parameter("amount", pow(p, 1.35) * 0.9)
		_vignette_shader.set_shader_parameter("close", p)
	_vhs_overlay.modulate = Color(1.0, 0.85, 0.85, pow(p, 1.4) * 0.38)
	_danger_label.visible = p > 0.65 and _hud_root.visible
	if _danger_label.visible:
		var m_name := "FREDBEAR" if GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR else "ПРЕСЛЕДОВАТЕЛЬ"
		_danger_label.text = "! %s БЛИЗКО (%.0f м) !" % [m_name, dist]


func trigger_jumpscare() -> void:
	_hud_root.visible = false
	_pause_root.visible = false
	_jumpscare_root.visible = true
	_jumpscare_root.position = Vector2.ZERO
	offset = Vector2.ZERO
	_dread = 0.0
	_jumpscare_active = true
	_jumpscare_timer = JUMPSCARE_DURATION
	if _impact_flash:
		_impact_flash.color = Color(0.70, 0.0, 0.0, 0.0)

	var is_fred := (GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR)
	# For 3D Fredbear, keep full-screen 2D overlays hidden so the real 3D Fredbear jumpscares right in front of the camera!
	_jumpscare_flash.visible = not is_fred
	_jumpscare_face.visible = not is_fred
	if not is_fred:
		var tex: Texture2D = load("res://assets/textures/tex_nextbot_jumpscare.png")
		if tex:
			_jumpscare_face.texture = tex


func show_end_screen(escaped: bool, survived_sec: float, keys_found: int, keys_total: int) -> void:
	_jumpscare_root.visible = false
	_jumpscare_active = false
	_hud_root.visible = false
	_end_root.visible = true
	set_proximity_fx(0.0, 99.0)

	if escaped:
		_end_title.text = "ПОБЕГ УДАЛСЯ!"
		_end_title.add_theme_color_override("font_color", Color(0.32, 1.0, 0.45))
		_end_stats.text = (
			"Вы сбежали со школьного двора!\n\n"
			+ "Время побега: %s\n" % GameSettings.format_time(survived_sec)
			+ "Лучший побег: %s\n" % GameSettings.format_time(GameSettings.best_escape_time)
			+ "Всего побегов: %d" % GameSettings.total_escapes
		)
	else:
		_end_title.text = "ВАС ПОЙМАЛИ"
		_end_title.add_theme_color_override("font_color", Color(0.95, 0.20, 0.20))
		var stats := "Вы прожили: %s\n" % GameSettings.format_time(survived_sec)
		if GameSettings.game_mode == GameSettings.GameMode.ESCAPE:
			stats += "Собрано ключей: %d / %d\n" % [keys_found, keys_total]
		stats += "Рекорд выживания: %s" % GameSettings.format_time(GameSettings.best_survival_time)
		_end_stats.text = stats


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_label.visible = false

	if _vhs_overlay.modulate.a > 0.01:
		_vhs_overlay.position = Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))

	# --- Approaching predator: the whole screen knocks and jerks ---
	if not _jumpscare_active:
		if _dread > 0.05 and _hud_root.visible:
			# A driving heartbeat "knock" that gets faster and harder as it nears
			_dread_beat += delta * lerpf(6.0, 16.0, _dread)
			var beat := pow(maxf(0.0, sin(_dread_beat * TAU)), 8.0)
			var amp := lerpf(2.0, 24.0, _dread)
			# Random jerk + a downward slam on each beat
			var jolt := Vector2(randf_range(-amp, amp), randf_range(-amp, amp) - beat * amp * 1.15)
			offset = offset.lerp(jolt, clampf(delta * 22.0, 0.0, 1.0))
			if _impact_flash:
				_impact_flash.color = Color(0.70, 0.0, 0.0, beat * _dread * 0.60)
		else:
			offset = offset.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
			if _impact_flash and _impact_flash.color.a > 0.001:
				_impact_flash.color = _impact_flash.color.lerp(Color(0.70, 0.0, 0.0, 0.0), clampf(delta * 9.0, 0.0, 1.0))

	if _jumpscare_active:
		_jumpscare_timer -= delta
		var prog := clampf(1.0 - (_jumpscare_timer / JUMPSCARE_DURATION), 0.0, 1.0)
		var vp_size := get_viewport().get_visible_rect().size
		_jumpscare_face.pivot_offset = vp_size * 0.5

		var is_fredbear := (GameSettings.monster_type == GameSettings.MonsterType.FREDBEAR)
		if is_fredbear:
			# 3D Fredbear jumpscare happens live in 3D space; HUD adds camera/vignette shake & strobe tint
			var shake_amp := lerpf(10.0, 42.0, clampf(prog * 1.4, 0.0, 1.0))
			_jumpscare_root.position = Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp))
			if _jumpscare_vignette_mat:
				_jumpscare_vignette_mat.set_shader_parameter("amount", clampf(prog * 1.35, 0.0, 1.0))
				_jumpscare_vignette_mat.set_shader_parameter("close", prog * 0.8)
			if _impact_flash:
				var strobe := int(float(Time.get_ticks_msec()) / 36.0) % 2 == 0
				_impact_flash.color = Color(0.85, 0.25, 0.02, 0.22 if strobe else 0.04)
		else:
			# The face slams in from tiny to huge, overshooting, then keeps creeping closer
			var slam := 1.0 - pow(1.0 - clampf(prog / 0.32, 0.0, 1.0), 3.0)
			var sc := 0.30 + slam * 0.90 + prog * 0.5
			if prog > 0.3:
				sc += randf_range(-0.12, 0.16)
			_jumpscare_face.scale = Vector2(sc, sc)

			# Violent shaking of the whole overlay + the face itself
			var shake_amp := lerpf(6.0, 48.0, clampf(prog * 1.4, 0.0, 1.0))
			_jumpscare_root.position = Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp))
			_jumpscare_face.position = Vector2(randf_range(-32.0, 32.0), randf_range(-28.0, 28.0))
			_jumpscare_face.rotation = randf_range(-0.15, 0.15)

			if _jumpscare_mat:
				_jumpscare_mat.set_shader_parameter("progress", prog)
				_jumpscare_mat.set_shader_parameter("glitch", clampf(prog * 2.0, 0.0, 1.0))
				var inv := 1.0 if (int(float(Time.get_ticks_msec()) / 70.0) % 3 == 0 and prog > 0.25) else 0.0
				_jumpscare_mat.set_shader_parameter("invert", inv)
				_jumpscare_mat.set_shader_parameter("flash", randf_range(0.0, 0.18))

			if _jumpscare_vignette_mat:
				_jumpscare_vignette_mat.set_shader_parameter("amount", clampf(prog * 1.6, 0.0, 1.0))
				_jumpscare_vignette_mat.set_shader_parameter("close", prog)

			var strobe := int(float(Time.get_ticks_msec()) / 38.0) % 2 == 0
			_jumpscare_flash.color = Color(0.90, 0.03, 0.03, 1.0) if strobe else Color(0.02, 0.0, 0.0, 1.0)
