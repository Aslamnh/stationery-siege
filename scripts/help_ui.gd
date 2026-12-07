class_name HelpUI
extends Control

signal closed()

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(GameData.UI_W, GameData.UI_H)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var back_btn := TextureButton.new()
	back_btn.position = Vector2(40, 36)
	back_btn.size = Vector2(60, 68)
	back_btn.ignore_texture_size = true
	back_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	back_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.texture_normal = load("res://assets/ui/back_1.png")
	back_btn.texture_hover = load("res://assets/ui/back_2.png")
	back_btn.texture_pressed = load("res://assets/ui/back_3.png")
	back_btn.pressed.connect(close_help)
	add_child(back_btn)

	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.position = Vector2(262, 34)
	title.size = Vector2(500, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("#ffd166"))
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(title)

	var divider := ColorRect.new()
	divider.color = Color.BLACK
	divider.position = Vector2(282, 92)
	divider.size = Vector2(460, 4)
	add_child(divider)

	var hbox := HBoxContainer.new()
	hbox.position = Vector2(52, 128)
	hbox.size = Vector2(920, 560)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	add_child(hbox)

	hbox.add_child(_make_card(
		"1. DEFEND BASE",
		Color("#e63946"),
		"Stop stationery enemies marching from the right before they breach your base!\n\nMove with WASD and aim with your mouse — your Pencil auto-fires.\n\nDefeat waves to earn Clips and Score. Don't let Base HP hit 0!"
	))

	hbox.add_child(_make_card(
		"2. HOTBAR",
		Color("#ffd166"),
		"Select a tool with keys 1-6 (or click the hotbar), then press F or Left Click on a brown tile to place Sentries, Walls, or Traps.\n\nUse key 7 (Sell) to remove a defense and refund 50% of its cost."
	))

	hbox.add_child(_make_card(
		"3. SHOP UPGRADES",
		Color("#a8dadc"),
		"Walk into the green Shop zone on the left and press B to open Upgrades.\n\nSpend Clips to level up your Pencil weapon and every Defense.\n\nEvery 5-10 levels unlocks bonus stats or extra projectiles!"
	))

func open_help() -> void:
	visible = true

func close_help() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_help()

func _make_card(heading: String, accent: Color, body_text: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(292, 540)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1d2432")
	style.border_color = accent
	style.set_border_width_all(3)
	style.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", style)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	card.add_child(inner)

	var h_lbl := Label.new()
	h_lbl.text = heading
	h_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_lbl.add_theme_font_size_override("font_size", 32)
	h_lbl.add_theme_color_override("font_color", accent)
	h_lbl.add_theme_constant_override("outline_size", 4)
	h_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	inner.add_child(h_lbl)

	var ul := ColorRect.new()
	ul.color = accent
	ul.custom_minimum_size = Vector2(200, 3)
	ul.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(ul)

	var b_lbl := Label.new()
	b_lbl.text = body_text
	b_lbl.custom_minimum_size = Vector2(250, 0)
	b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 32)
	b_lbl.add_theme_color_override("font_color", Color("#f1faee"))
	inner.add_child(b_lbl)

	return card
