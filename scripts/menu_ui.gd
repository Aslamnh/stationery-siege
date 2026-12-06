class_name MenuUI
extends Control

signal start_save_requested(slot_idx: int, save_data: Dictionary)

var _main_page: Control
var _save_page: Control
var _diff_page: Control
var _options_page: Control
var _slot_container: VBoxContainer
var _pending_slot: int = 0
var _fullscreen_btn: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Blurred + semi-transparent dark gray/black overlay over the game behind
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bbc)

	var blur_rect := ColorRect.new()
	blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 2.5;
	vec4 c = texture(screen_tex, SCREEN_UV) * 0.2;
	c += texture(screen_tex, SCREEN_UV + vec2(-px.x, -px.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(0.0, -px.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(px.x, -px.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(-px.x, 0.0)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(-px.x, px.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(px.x, px.y)) * 0.1;
	COLOR = vec4(c.rgb, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	blur_rect.material = mat
	add_child(blur_rect)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.08, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	# Outer dark border
	var border := Panel.new()
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0, 0, 0, 0)
	bstyle.border_color = Color("#2b2d42")
	bstyle.set_border_width_all(6)
	border.add_theme_stylebox_override("panel", bstyle)
	add_child(border)

	_build_main_page()
	_build_save_page()
	_build_diff_page()
	_build_options_page()
	_show_page(_main_page)

func open_menu() -> void:
	visible = true
	_show_page(_main_page)

func _show_page(page: Control) -> void:
	_main_page.visible = (page == _main_page)
	_save_page.visible = (page == _save_page)
	_diff_page.visible = (page == _diff_page)
	_options_page.visible = (page == _options_page)
	if page == _save_page:
		_refresh_save_slots()

func _make_sprite_btn(prefix: String, pos: Vector2, sz: Vector2, on_press: Callable) -> TextureButton:
	var btn := TextureButton.new()
	btn.position = pos
	btn.size = sz
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.texture_normal = load("res://assets/ui/%s_1.png" % prefix)
	btn.texture_hover = load("res://assets/ui/%s_2.png" % prefix)
	btn.texture_pressed = load("res://assets/ui/%s_3.png" % prefix)
	btn.pressed.connect(on_press)
	return btn

func _build_main_page() -> void:
	_main_page = Control.new()
	_main_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_main_page)

	var title := TextureRect.new()
	title.texture = load("res://assets/ui/title.png")
	title.position = Vector2(286, 110)
	title.size = Vector2(452, 188)
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_main_page.add_child(title)

	_main_page.add_child(_make_sprite_btn("play", Vector2(458, 370), Vector2(108, 52), func() -> void:
		_show_page(_save_page)
	))
	_main_page.add_child(_make_sprite_btn("options", Vector2(422, 454), Vector2(180, 52), func() -> void:
		_show_page(_options_page)
	))
	_main_page.add_child(_make_sprite_btn("exit", Vector2(458, 538), Vector2(108, 44), func() -> void:
		get_tree().quit()
	))

func _build_save_page() -> void:
	_save_page = Control.new()
	_save_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_save_page)

	_save_page.add_child(_make_sprite_btn("back", Vector2(40, 36), Vector2(60, 68), func() -> void:
		_show_page(_main_page)
	))

	var heading := TextureRect.new()
	heading.texture = load("res://assets/ui/select_save_file.png")
	heading.position = Vector2(314, 104)
	heading.size = Vector2(396, 44)
	heading.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heading.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heading.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_save_page.add_child(heading)

	var line := ColorRect.new()
	line.color = Color.BLACK
	line.position = Vector2(282, 158)
	line.size = Vector2(460, 4)
	_save_page.add_child(line)

	_slot_container = VBoxContainer.new()
	_slot_container.position = Vector2(232, 188)
	_slot_container.size = Vector2(560, 490)
	_slot_container.add_theme_constant_override("separation", 18)
	_save_page.add_child(_slot_container)

func _refresh_save_slots() -> void:
	for child in _slot_container.get_children():
		child.queue_free()

	for i in range(SaveManager.MAX_SLOTS):
		var data := SaveManager.load_slot(i)
		var is_filled := not data.is_empty()

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(560, 104)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pivot_offset = Vector2(280, 52)
		btn.mouse_entered.connect(func() -> void: btn.scale = Vector2(1.02, 1.02))
		btn.mouse_exited.connect(func() -> void: btn.scale = Vector2.ONE)

		var style := StyleBoxFlat.new()
		style.border_color = Color.BLACK
		style.set_border_width_all(3)
		style.bg_color = Color(0.36, 0.40, 0.37, 0.76) if is_filled else Color(0, 0, 0, 0.0)
		var hover_style := style.duplicate() as StyleBoxFlat
		hover_style.bg_color = Color(0.44, 0.48, 0.45, 0.85) if is_filled else Color(0, 0, 0, 0.12)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", hover_style)
		btn.add_theme_stylebox_override("pressed", hover_style)

		if is_filled:
			var diff_id: int = int(data.get("difficulty", GameData.Difficulty.NORMAL))
			var diff_name := str(GameData.DIFFICULTY_DEFS.get(diff_id, GameData.DIFFICULTY_DEFS[GameData.Difficulty.NORMAL])["name"])
			var w: int = int(data.get("wave", 1))
			var sc: int = int(data.get("score", 0))
			var clips: int = int(data.get("paperclips", 60))
			btn.text = "Slot %d  |  %s\nWave %d  |  Score: %d  |  Clips: %d" % [i + 1, diff_name, w, sc, clips]
			btn.add_theme_font_size_override("font_size", 26)
			btn.add_theme_color_override("font_color", Color("#f1faee"))
			btn.pressed.connect(func() -> void:
				visible = false
				start_save_requested.emit(i, data)
			)

			var del_btn := Button.new()
			del_btn.text = "DEL"
			del_btn.position = Vector2(486, 34)
			del_btn.size = Vector2(58, 36)
			del_btn.add_theme_font_size_override("font_size", 22)
			del_btn.focus_mode = Control.FOCUS_NONE
			del_btn.pressed.connect(func() -> void:
				SaveManager.delete_slot(i)
				_refresh_save_slots()
			)
			btn.add_child(del_btn)
		else:
			btn.text = "+ New Game"
			btn.add_theme_font_size_override("font_size", 32)
			btn.add_theme_color_override("font_color", Color("#f1faee"))
			btn.pressed.connect(func() -> void:
				_pending_slot = i
				_show_page(_diff_page)
			)

		_slot_container.add_child(btn)

func _build_diff_page() -> void:
	_diff_page = Control.new()
	_diff_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_diff_page)

	_diff_page.add_child(_make_sprite_btn("back", Vector2(40, 36), Vector2(60, 68), func() -> void:
		_show_page(_save_page)
	))

	var title := Label.new()
	title.text = "Select Difficulty"
	title.position = Vector2(262, 100)
	title.size = Vector2(500, 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	_diff_page.add_child(title)

	var line := ColorRect.new()
	line.color = Color.BLACK
	line.position = Vector2(282, 158)
	line.size = Vector2(460, 4)
	_diff_page.add_child(line)

	_diff_page.add_child(_make_diff_card(
		Vector2(194, 210),
		Color("#697068"),
		Color.WHITE,
		"Normal",
		"The classic Stationery Siege experience.\n\nBalanced waves and standard 5-wave enemy scaling.",
		GameData.Difficulty.NORMAL
	))

	_diff_page.add_child(_make_diff_card(
		Vector2(540, 210),
		Color("#a63a2b"),
		Color("#ffccd5"),
		"Hard",
		"For seasoned defenders:\n- Increased enemy scaling\n- Unique enemy attributes\n- Faster Scissors\n- Knockback-resistant Tanks\n- Agile, unstoppable Boss",
		GameData.Difficulty.HARD
	))

func _make_diff_card(
	pos: Vector2,
	bg_color: Color,
	title_color: Color,
	heading_text: String,
	desc_text: String,
	diff_id: int
) -> Button:
	var card := Button.new()
	card.position = pos
	card.size = Vector2(290, 390)
	card.focus_mode = Control.FOCUS_NONE
	card.pivot_offset = Vector2(145, 195)
	card.mouse_entered.connect(func() -> void: card.scale = Vector2(1.03, 1.03))
	card.mouse_exited.connect(func() -> void: card.scale = Vector2.ONE)

	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = Color.BLACK
	style.set_border_width_all(3)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = bg_color.lightened(0.08)
	card.add_theme_stylebox_override("normal", style)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(inner)

	var lbl := Label.new()
	lbl.text = heading_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 40)
	lbl.add_theme_color_override("font_color", title_color)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(lbl)

	var ul := ColorRect.new()
	ul.color = Color.BLACK
	ul.custom_minimum_size = Vector2(180, 3)
	ul.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ul.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(ul)

	var desc := Label.new()
	desc.text = desc_text
	desc.custom_minimum_size = Vector2(246, 0)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 22)
	desc.add_theme_color_override("font_color", Color("#f1faee"))
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(desc)

	card.pressed.connect(func() -> void:
		var data := SaveManager.create_new_save(_pending_slot, diff_id)
		visible = false
		start_save_requested.emit(_pending_slot, data)
	)
	return card

func _build_options_page() -> void:
	_options_page = Control.new()
	_options_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_options_page)

	_options_page.add_child(_make_sprite_btn("back", Vector2(40, 36), Vector2(60, 68), func() -> void:
		_show_page(_main_page)
	))

	var title := Label.new()
	title.text = "Options"
	title.position = Vector2(312, 100)
	title.size = Vector2(400, 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	_options_page.add_child(title)

	var line := ColorRect.new()
	line.color = Color.BLACK
	line.position = Vector2(282, 158)
	line.size = Vector2(460, 4)
	_options_page.add_child(line)

	_fullscreen_btn = Button.new()
	_fullscreen_btn.text = "Display: Windowed (1024x768)"
	_fullscreen_btn.position = Vector2(262, 220)
	_fullscreen_btn.size = Vector2(500, 52)
	_fullscreen_btn.add_theme_font_size_override("font_size", 28)
	_fullscreen_btn.focus_mode = Control.FOCUS_NONE
	_fullscreen_btn.pressed.connect(func() -> void:
		var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_fullscreen_btn.text = "Display: Windowed (1024x768)"
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			_fullscreen_btn.text = "Display: Fullscreen"
	)
	_options_page.add_child(_fullscreen_btn)

	var controls_lbl := Label.new()
	controls_lbl.text = (
		"Controls:\n" +
		"  WASD / Arrows : Move\n" +
		"  Left Click / Space : Shoot\n" +
		"  1 - 7 / Scroll : Select Slot / Sell\n" +
		"  F / Right Click : Place / Sell Building\n" +
		"  B : Open Base Shop (in Green Zone)\n" +
		"  P / ESC : Pause"
	)
	controls_lbl.position = Vector2(262, 310)
	controls_lbl.size = Vector2(500, 280)
	controls_lbl.add_theme_font_size_override("font_size", 26)
	controls_lbl.add_theme_color_override("font_color", Color("#f1faee"))
	_options_page.add_child(controls_lbl)
