class_name Main
extends Node2D

enum Phase {
	PREP,
	WAVE,
	GAME_OVER,
}

const HelpUIScript := preload("res://scripts/help_ui.gd")
const SLOT_DESTROY: int = 6
const TOTAL_SLOTS: int = 7
const SPEED_STEPS: Array[float] = [1.0, 1.5, 2.0]

var phase: int = Phase.PREP
var wave: int = 1
var prep_timer: float = GameData.PREP_DURATION
var paperclips: int = GameData.INITIAL_PAPERCLIPS
var base_hp: int = GameData.INITIAL_BASE_HP
var score: int = 0
var difficulty: int = GameData.Difficulty.NORMAL
var current_slot: int = -1
var selected_slot: int = -1
var auto_skip: bool = false
var demo_mode: bool = false
var _demo_spawn_timer: float = 0.8
var _speed_index: int = 0

var defense_levels: Dictionary = {}
var placed_counts: Dictionary = {}
var _grid_items: Dictionary = {} # Vector2i -> DefenseItem
var _enemies: Array[Enemy] = []
var _projectiles: Array[Projectile] = []
var _spawn_queue: Array[int] = []
var _spawn_timer: float = 0.0
var _damage_numbers: Array[Dictionary] = []
var _glue_streams: Array[Dictionary] = []

var _player: Player
var _particles: ParticleManager
var _ui_root: Control
var _hud_root: Control
var _menu_ui: MenuUI
var _shop_ui: ShopUI
var _help_ui: HelpUIScript
var _hud_label: Label
var _hp_label: Label
var _clips_label: Label
var _pause_btn: Button
var _speed_btn: Button
var _auto_skip_btn: Button
var _start_btn: Button
var _enemies_left_label: Label
var _score_label: Label
var _prep_box: PanelContainer
var _prep_timer_label: Label
var _shop_hint_label: Label
var _hotbar_name_label: Label
var _hotbar_slots: Array[Dictionary] = []
var _tile_prompt_box: HBoxContainer
var _tile_prompt_label: Label
var _tile_prompt_clip_icon: TextureRect
var _shop_prompt_label: Label
var _pause_panel: Control
var _pause_score_label: Label
var _confirm_menu_panel: PanelContainer
var _game_over_panel: Control
var _game_over_label: Label
var _crosshair_tex: ImageTexture
var _blur_mat: ShaderMaterial
var _tex_base_shop: Texture2D
var _tex_border_box: Texture2D
var _tex_tile_floor: Texture2D
var _tex_tile_top_shadow: Texture2D
var _tex_place_hl: Texture2D
var _bottom_border_layer: Node2D
var _defense_layer: Node2D

func _ready() -> void:
	for dt in GameData.DEFENSE_ORDER:
		defense_levels[dt] = 0
		placed_counts[dt] = 0

	_particles = ParticleManager.new()
	_particles.z_index = 10
	add_child(_particles)

	_player = Player.new()
	_player.position = Vector2(56, 96)
	_player.z_index = 5
	_player.fired_projectile.connect(_on_spawn_projectile)
	add_child(_player)

	_tex_base_shop = load("res://assets/env/base_shop.png")
	_tex_border_box = load("res://assets/env/border_box.png")
	_tex_tile_floor = load("res://assets/env/tile_floor.png")
	_tex_tile_top_shadow = load("res://assets/env/tile_top_shadow.png")
	_tex_place_hl = load("res://assets/env/placement_highlight.png")

	var npc_tex := load("res://assets/env/shop_npc_idle.png") as Texture2D
	if npc_tex != null:
		var npc_sprite := AnimatedSprite2D.new()
		npc_sprite.centered = false
		npc_sprite.position = Vector2(0, GameData.PLAYABLE_MIN_ROW * GameData.TILE_SIZE)
		npc_sprite.z_index = 1
		npc_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var npc_frames := SpriteFrames.new()
		npc_frames.add_animation("idle")
		npc_frames.set_animation_speed("idle", 8.0)
		npc_frames.set_animation_loop("idle", true)
		var fw := npc_tex.get_width() / 8
		var fh := npc_tex.get_height()
		for i in range(8):
			var atlas := AtlasTexture.new()
			atlas.atlas = npc_tex
			atlas.region = Rect2(i * fw, 0, fw, fh)
			npc_frames.add_frame("idle", atlas)
		if npc_frames.has_animation("default"):
			npc_frames.remove_animation("default")
		npc_sprite.sprite_frames = npc_frames
		npc_sprite.play("idle")
		add_child(npc_sprite)

	_defense_layer = Node2D.new()
	_defense_layer.y_sort_enabled = true
	_defense_layer.z_index = 2
	add_child(_defense_layer)

	_bottom_border_layer = Node2D.new()
	_bottom_border_layer.z_index = 8
	_bottom_border_layer.draw.connect(_draw_bottom_border)
	add_child(_bottom_border_layer)
	_bottom_border_layer.queue_redraw()

	_crosshair_tex = _create_crosshair_texture()
	_build_ui()
	_start_demo_mode()

func _create_crosshair_texture() -> ImageTexture:
	var img := Image.create(17, 17, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.06, 0.08, 0.12, 0.95)
	var fill := Color.WHITE
	# Draw outline for 4 arms + center dot
	for i in range(1, 6):
		for d in [-1, 0, 1]:
			img.set_pixel(8 + d, i, outline)
			img.set_pixel(8 + d, 16 - i, outline)
			img.set_pixel(i, 8 + d, outline)
			img.set_pixel(16 - i, 8 + d, outline)
	img.set_pixel(8, 0, outline)
	img.set_pixel(8, 16, outline)
	img.set_pixel(0, 8, outline)
	img.set_pixel(16, 8, outline)
	# White inner arms
	for i in range(1, 6):
		img.set_pixel(8, i, fill)
		img.set_pixel(8, 16 - i, fill)
		img.set_pixel(i, 8, fill)
		img.set_pixel(16 - i, 8, fill)
	# Center dot
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			img.set_pixel(8 + dx, 8 + dy, outline)
	img.set_pixel(8, 8, Color("#f4d58d"))
	return ImageTexture.create_from_image(img)

func _get_blur_material() -> ShaderMaterial:
	if _blur_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * 0.75;
	vec4 c = texture(TEXTURE, UV) * 0.2;
	c += texture(TEXTURE, UV + vec2(-px.x, -px.y)) * 0.1;
	c += texture(TEXTURE, UV + vec2(0.0, -px.y)) * 0.1;
	c += texture(TEXTURE, UV + vec2(px.x, -px.y)) * 0.1;
	c += texture(TEXTURE, UV + vec2(-px.x, 0.0)) * 0.1;
	c += texture(TEXTURE, UV + vec2(px.x, 0.0)) * 0.1;
	c += texture(TEXTURE, UV + vec2(-px.x, px.y)) * 0.1;
	c += texture(TEXTURE, UV + vec2(0.0, px.y)) * 0.1;
	c += texture(TEXTURE, UV + vec2(px.x, px.y)) * 0.1;
	COLOR = vec4(mix(c.rgb, vec3(0.06, 0.07, 0.09), 0.25), 1.0);
}
"""
		_blur_mat = ShaderMaterial.new()
		_blur_mat.shader = sh
	return _blur_mat

func _update_cursor() -> void:
	var menu_open := _menu_ui != null and _menu_ui.visible
	var sub_container := get_node_or_null("../..") as SubViewportContainer
	if sub_container != null:
		sub_container.material = _get_blur_material() if menu_open else null
	var help_open := _help_ui != null and _help_ui.visible
	var use_crosshair := phase != Phase.GAME_OVER and not get_tree().paused and not _shop_ui.visible and not menu_open and not help_open
	if use_crosshair and _crosshair_tex != null:
		Input.set_custom_mouse_cursor(_crosshair_tex, Input.CURSOR_ARROW, Vector2(8, 8))
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)

func _build_ui() -> void:
	var canvas: Node = get_node_or_null("../../../UILayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		add_child(canvas)

	var ui_root := Control.new()
	_ui_root = ui_root
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := load("res://assets/fonts/monogram-extended.ttf") as FontFile
	if font != null:
		font.hinting = TextServer.HINTING_NONE
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		var theme := Theme.new()
		theme.default_font = font
		theme.default_font_size = 32
		ui_root.theme = theme
	canvas.add_child(ui_root)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	ui_root.add_child(_hud_root)

	# Top HUD bar (1024x768 UI resolution)
	var top_bg := ColorRect.new()
	top_bg.color = Color(0.08, 0.1, 0.14, 0.78)
	top_bg.position = Vector2(0, 0)
	top_bg.size = Vector2(GameData.UI_W, 40)
	top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_bg)

	_pause_btn = Button.new()
	_pause_btn.text = "PAUSE"
	_pause_btn.position = Vector2(8, 4)
	_pause_btn.size = Vector2(96, 32)
	_pause_btn.add_theme_font_size_override("font_size", 32)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.pivot_offset = Vector2(48, 16)
	_pause_btn.pressed.connect(_toggle_pause)
	_pause_btn.mouse_entered.connect(func() -> void: _pause_btn.scale = Vector2(1.06, 1.06))
	_pause_btn.mouse_exited.connect(func() -> void: _pause_btn.scale = Vector2.ONE)
	_hud_root.add_child(_pause_btn)

	var top_left_box := HBoxContainer.new()
	top_left_box.position = Vector2(114, 4)
	top_left_box.size = Vector2(560, 34)
	top_left_box.add_theme_constant_override("separation", 6)
	top_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_left_box)

	_hp_label = Label.new()
	_hp_label.text = "100"
	_hp_label.add_theme_font_size_override("font_size", 32)
	_hp_label.add_theme_color_override("font_color", Color("#f1faee"))
	_hp_label.add_theme_constant_override("outline_size", 4)
	_hp_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_child(_hp_label)

	var hp_icon := TextureRect.new()
	hp_icon.texture = _make_cropped_atlas("res://assets/ui/hp_icon.png")
	hp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hp_icon.custom_minimum_size = Vector2(32, 28)
	hp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_child(hp_icon)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(10, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_child(spacer)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 32)
	_hud_label.add_theme_color_override("font_color", Color("#f1faee"))
	_hud_label.add_theme_constant_override("outline_size", 4)
	_hud_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_child(_hud_label)

	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.position = Vector2(684, 4)
	_speed_btn.size = Vector2(80, 32)
	_speed_btn.add_theme_font_size_override("font_size", 32)
	_speed_btn.focus_mode = Control.FOCUS_NONE
	_speed_btn.pivot_offset = Vector2(40, 16)
	_speed_btn.pressed.connect(_cycle_speed)
	_speed_btn.mouse_entered.connect(func() -> void: _speed_btn.scale = Vector2(1.06, 1.06))
	_speed_btn.mouse_exited.connect(func() -> void: _speed_btn.scale = Vector2.ONE)
	_hud_root.add_child(_speed_btn)

	_auto_skip_btn = Button.new()
	_auto_skip_btn.text = "AUTO:OFF"
	_auto_skip_btn.position = Vector2(772, 4)
	_auto_skip_btn.size = Vector2(140, 32)
	_auto_skip_btn.add_theme_font_size_override("font_size", 32)
	_auto_skip_btn.focus_mode = Control.FOCUS_NONE
	_auto_skip_btn.pivot_offset = Vector2(70, 16)
	_auto_skip_btn.pressed.connect(_toggle_auto_skip)
	_auto_skip_btn.mouse_entered.connect(func() -> void: _auto_skip_btn.scale = Vector2(1.06, 1.06))
	_auto_skip_btn.mouse_exited.connect(func() -> void: _auto_skip_btn.scale = Vector2.ONE)
	_hud_root.add_child(_auto_skip_btn)

	_start_btn = Button.new()
	_start_btn.text = "SKIP"
	_start_btn.position = Vector2(920, 4)
	_start_btn.size = Vector2(92, 32)
	_start_btn.add_theme_font_size_override("font_size", 32)
	_start_btn.focus_mode = Control.FOCUS_NONE
	_start_btn.pivot_offset = Vector2(46, 16)
	_start_btn.pressed.connect(_start_wave)
	_start_btn.mouse_entered.connect(func() -> void: _start_btn.scale = Vector2(1.06, 1.06))
	_start_btn.mouse_exited.connect(func() -> void: _start_btn.scale = Vector2.ONE)
	_hud_root.add_child(_start_btn)

	_enemies_left_label = Label.new()
	_enemies_left_label.position = Vector2(684, 44)
	_enemies_left_label.size = Vector2(326, 32)
	_enemies_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_enemies_left_label.add_theme_font_size_override("font_size", 32)
	_enemies_left_label.add_theme_color_override("font_color", Color("#f1faee"))
	_enemies_left_label.add_theme_constant_override("outline_size", 4)
	_enemies_left_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_enemies_left_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemies_left_label.visible = false
	_hud_root.add_child(_enemies_left_label)

	var clips_box := HBoxContainer.new()
	clips_box.position = Vector2(684, 78)
	clips_box.size = Vector2(326, 32)
	clips_box.alignment = BoxContainer.ALIGNMENT_END
	clips_box.add_theme_constant_override("separation", 6)
	clips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(clips_box)

	_clips_label = Label.new()
	_clips_label.text = "60"
	_clips_label.add_theme_font_size_override("font_size", 32)
	_clips_label.add_theme_color_override("font_color", Color("#a8dadc"))
	_clips_label.add_theme_constant_override("outline_size", 4)
	_clips_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_clips_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clips_box.add_child(_clips_label)

	var clip_icon := TextureRect.new()
	clip_icon.texture = load("res://assets/ui/clip_icon.png")
	clip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	clip_icon.custom_minimum_size = Vector2(32, 32)
	clip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clips_box.add_child(clip_icon)

	_score_label = Label.new()
	_score_label.position = Vector2(362, 44)
	_score_label.size = Vector2(300, 32)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 32)
	_score_label.add_theme_color_override("font_color", Color("#ffd166"))
	_score_label.add_theme_constant_override("outline_size", 4)
	_score_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_score_label)

	# Small semi-transparent black Preparation Time box below Score
	_prep_box = PanelContainer.new()
	_prep_box.position = Vector2(382, 76)
	_prep_box.size = Vector2(260, 68)
	_prep_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prep_style := StyleBoxFlat.new()
	prep_style.bg_color = Color(0.05, 0.06, 0.09, 0.72)
	prep_style.set_content_margin_all(6)
	_prep_box.add_theme_stylebox_override("panel", prep_style)
	_hud_root.add_child(_prep_box)

	var prep_vbox := VBoxContainer.new()
	prep_vbox.add_theme_constant_override("separation", 2)
	prep_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prep_box.add_child(prep_vbox)

	var prep_title := Label.new()
	prep_title.text = "Preparation Time:"
	prep_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prep_title.add_theme_font_size_override("font_size", 32)
	prep_title.add_theme_color_override("font_color", Color("#f1faee"))
	prep_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prep_vbox.add_child(prep_title)

	_prep_timer_label = Label.new()
	_prep_timer_label.text = "30s"
	_prep_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prep_timer_label.add_theme_font_size_override("font_size", 32)
	_prep_timer_label.add_theme_color_override("font_color", Color("#f4d58d"))
	_prep_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prep_vbox.add_child(_prep_timer_label)

	# Shop upgrade hint at top of playable area, right next to shop during Prep
	_shop_hint_label = Label.new()
	_shop_hint_label.text = "<-- UPGRADES IN SHOP"
	_shop_hint_label.position = Vector2(204, 148)
	_shop_hint_label.add_theme_font_size_override("font_size", 48)
	_shop_hint_label.add_theme_color_override("font_color", Color("#a8dadc"))
	_shop_hint_label.add_theme_constant_override("outline_size", 6)
	_shop_hint_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_shop_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_hint_label.visible = false
	_hud_root.add_child(_shop_hint_label)

	# Floating contextual prompts
	_tile_prompt_box = HBoxContainer.new()
	_tile_prompt_box.visible = false
	_tile_prompt_box.add_theme_constant_override("separation", 5)
	_tile_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_tile_prompt_box)

	_tile_prompt_label = _make_floating_prompt(Color("#f4d58d"))
	_tile_prompt_label.visible = true
	_tile_prompt_box.add_child(_tile_prompt_label)

	_tile_prompt_clip_icon = TextureRect.new()
	_tile_prompt_clip_icon.texture = load("res://assets/ui/clip_icon.png")
	_tile_prompt_clip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tile_prompt_clip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tile_prompt_clip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tile_prompt_clip_icon.custom_minimum_size = Vector2(32, 32)
	_tile_prompt_clip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile_prompt_box.add_child(_tile_prompt_clip_icon)

	_shop_prompt_label = _make_floating_prompt(Color("#a8dadc"))
	_hud_root.add_child(_shop_prompt_label)

	# Bottom Sprite Hotbar (7 slots)
	_hotbar_name_label = Label.new()
	_hotbar_name_label.position = Vector2(0, float(GameData.UI_H) - 136.0)
	_hotbar_name_label.size = Vector2(GameData.UI_W, 32)
	_hotbar_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotbar_name_label.add_theme_font_size_override("font_size", 32)
	_hotbar_name_label.add_theme_color_override("font_color", Color("#ffd166"))
	_hotbar_name_label.add_theme_constant_override("outline_size", 4)
	_hotbar_name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	_hotbar_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_name_label.visible = false
	_hud_root.add_child(_hotbar_name_label)

	_hotbar_slots.clear()
	var slot_w := 76.0
	var slot_h := 94.0
	var slot_gap := 12.0
	var total_w := float(TOTAL_SLOTS) * slot_w + float(TOTAL_SLOTS - 1) * slot_gap
	var start_x := (float(GameData.UI_W) - total_w) * 0.5
	var start_y := float(GameData.UI_H) - 100.0
	var hl_tex := GameData.make_cropped_atlas("res://assets/ui/hotbar_highlight.png")
	var clip_tex := load("res://assets/ui/clip_icon.png") as Texture2D

	for i in range(TOTAL_SLOTS):
		var slot_root := Control.new()
		slot_root.position = Vector2(start_x + float(i) * (slot_w + slot_gap), start_y)
		slot_root.size = Vector2(slot_w, slot_h)
		slot_root.mouse_filter = Control.MOUSE_FILTER_STOP
		var slot_idx := i
		slot_root.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				selected_slot = -1 if selected_slot == slot_idx else slot_idx
				_refresh_hud()
		)
		_hud_root.add_child(slot_root)

		var icon_rect := TextureRect.new()
		icon_rect.texture = _make_cropped_atlas("res://assets/ui/hotbar/hotbar%d.png" % (i + 1))
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.position = Vector2(8, 4)
		icon_rect.size = Vector2(60, 60)
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(icon_rect)

		var hl_rect := TextureRect.new()
		hl_rect.texture = hl_tex
		hl_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hl_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hl_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hl_rect.position = Vector2(5, -3)
		hl_rect.size = Vector2(66, 66)
		hl_rect.visible = false
		hl_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(hl_rect)

		var key_lbl := Label.new()
		key_lbl.text = "%d" % (i + 1)
		key_lbl.position = Vector2(6, -6)
		key_lbl.add_theme_font_size_override("font_size", 32)
		key_lbl.add_theme_color_override("font_color", Color("#f1faee"))
		key_lbl.add_theme_constant_override("outline_size", 4)
		key_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(key_lbl)

		var cost_box := HBoxContainer.new()
		cost_box.position = Vector2(0, 62)
		cost_box.size = Vector2(slot_w, 32)
		cost_box.alignment = BoxContainer.ALIGNMENT_CENTER
		cost_box.add_theme_constant_override("separation", 3)
		cost_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(cost_box)

		var cost_lbl := Label.new()
		cost_lbl.add_theme_font_size_override("font_size", 32)
		cost_lbl.add_theme_constant_override("outline_size", 4)
		cost_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_box.add_child(cost_lbl)

		var cost_clip := TextureRect.new()
		cost_clip.texture = clip_tex
		cost_clip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cost_clip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cost_clip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cost_clip.custom_minimum_size = Vector2(16, 16)
		cost_clip.visible = (i < GameData.DEFENSE_ORDER.size())
		cost_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_box.add_child(cost_clip)

		_hotbar_slots.append({
			"root": slot_root,
			"hl": hl_rect,
			"icon": icon_rect,
			"key": key_lbl,
			"cost": cost_lbl,
			"cost_clip": cost_clip,
		})

	var hud_help_btn := TextureButton.new()
	hud_help_btn.position = Vector2(944, 668)
	hud_help_btn.size = Vector2(56, 80)
	hud_help_btn.ignore_texture_size = true
	hud_help_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	hud_help_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud_help_btn.focus_mode = Control.FOCUS_NONE
	hud_help_btn.texture_normal = load("res://assets/ui/help_1.png")
	hud_help_btn.texture_hover = load("res://assets/ui/help_2.png")
	hud_help_btn.texture_pressed = load("res://assets/ui/help_3.png")
	hud_help_btn.pressed.connect(_open_help)
	_hud_root.add_child(hud_help_btn)

	# Shop UI
	_shop_ui = ShopUI.new()
	_shop_ui.upgrade_requested.connect(_on_upgrade_requested)
	_shop_ui.closed.connect(_close_shop)
	ui_root.add_child(_shop_ui)

	# Pause overlay
	_pause_panel = Control.new()
	_pause_panel.visible = false
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(_pause_panel)

	var p_bg := ColorRect.new()
	p_bg.color = Color(0, 0, 0, 0.65)
	p_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(p_bg)

	var p_lbl := Label.new()
	p_lbl.text = "PAUSED"
	p_lbl.position = Vector2(312, 220)
	p_lbl.size = Vector2(400, 60)
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.add_theme_font_size_override("font_size", 48)
	_pause_panel.add_child(p_lbl)

	_pause_score_label = Label.new()
	_pause_score_label.text = "Score: 0"
	_pause_score_label.position = Vector2(312, 284)
	_pause_score_label.size = Vector2(400, 38)
	_pause_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_score_label.add_theme_font_size_override("font_size", 32)
	_pause_score_label.add_theme_color_override("font_color", Color("#ffd166"))
	_pause_panel.add_child(_pause_score_label)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME"
	resume_btn.position = Vector2(412, 340)
	resume_btn.size = Vector2(200, 48)
	resume_btn.add_theme_font_size_override("font_size", 32)
	resume_btn.focus_mode = Control.FOCUS_NONE
	resume_btn.pressed.connect(_toggle_pause)
	_pause_panel.add_child(resume_btn)

	var p_options_btn := Button.new()
	p_options_btn.text = "OPTIONS"
	p_options_btn.position = Vector2(412, 404)
	p_options_btn.size = Vector2(200, 48)
	p_options_btn.add_theme_font_size_override("font_size", 32)
	p_options_btn.focus_mode = Control.FOCUS_NONE
	p_options_btn.pressed.connect(func() -> void:
		_pause_panel.visible = false
		_menu_ui.open_options_from_pause()
	)
	_pause_panel.add_child(p_options_btn)

	var p_menu_btn := Button.new()
	p_menu_btn.text = "MAIN MENU"
	p_menu_btn.position = Vector2(412, 468)
	p_menu_btn.size = Vector2(200, 48)
	p_menu_btn.add_theme_font_size_override("font_size", 32)
	p_menu_btn.focus_mode = Control.FOCUS_NONE
	p_menu_btn.pressed.connect(func() -> void: _confirm_menu_panel.visible = true)
	_pause_panel.add_child(p_menu_btn)

	# Warning confirmation box before returning to Main Menu
	_confirm_menu_panel = PanelContainer.new()
	_confirm_menu_panel.visible = false
	_confirm_menu_panel.position = Vector2(222, 220)
	_confirm_menu_panel.size = Vector2(580, 290)
	var cstyle := StyleBoxFlat.new()
	cstyle.bg_color = Color("#1d2432")
	cstyle.border_color = Color("#e63946")
	cstyle.set_border_width_all(3)
	cstyle.set_content_margin_all(20)
	_confirm_menu_panel.add_theme_stylebox_override("panel", cstyle)
	_pause_panel.add_child(_confirm_menu_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 18)
	_confirm_menu_panel.add_child(c_vbox)

	var c_lbl := Label.new()
	c_lbl.text = "Progress is only saved after\ncompleting a wave.\nUnsaved progress in the current\nwave will be lost. Return?"
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_lbl.add_theme_font_size_override("font_size", 32)
	c_lbl.add_theme_color_override("font_color", Color("#f1faee"))
	c_vbox.add_child(c_lbl)

	var c_btns := HBoxContainer.new()
	c_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	c_btns.add_theme_constant_override("separation", 24)
	c_vbox.add_child(c_btns)

	var c_yes := Button.new()
	c_yes.text = "YES"
	c_yes.custom_minimum_size = Vector2(140, 44)
	c_yes.add_theme_font_size_override("font_size", 32)
	c_yes.focus_mode = Control.FOCUS_NONE
	c_yes.pressed.connect(_return_to_menu)
	c_btns.add_child(c_yes)

	var c_no := Button.new()
	c_no.text = "CANCEL"
	c_no.custom_minimum_size = Vector2(140, 44)
	c_no.add_theme_font_size_override("font_size", 32)
	c_no.focus_mode = Control.FOCUS_NONE
	c_no.pressed.connect(func() -> void: _confirm_menu_panel.visible = false)
	c_btns.add_child(c_no)

	# Game Over overlay
	_game_over_panel = Control.new()
	_game_over_panel.visible = false
	_game_over_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(_game_over_panel)

	var go_bg := ColorRect.new()
	go_bg.color = Color(0, 0, 0, 0.72)
	go_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_panel.add_child(go_bg)

	_game_over_label = Label.new()
	_game_over_label.position = Vector2(262, 210)
	_game_over_label.size = Vector2(500, 165)
	_game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_label.add_theme_font_size_override("font_size", 48)
	_game_over_panel.add_child(_game_over_label)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART"
	restart_btn.position = Vector2(412, 400)
	restart_btn.size = Vector2(200, 52)
	restart_btn.add_theme_font_size_override("font_size", 32)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.pressed.connect(_restart_game)
	_game_over_panel.add_child(restart_btn)

	var go_menu_btn := Button.new()
	go_menu_btn.text = "MAIN MENU"
	go_menu_btn.position = Vector2(412, 464)
	go_menu_btn.size = Vector2(200, 52)
	go_menu_btn.add_theme_font_size_override("font_size", 32)
	go_menu_btn.focus_mode = Control.FOCUS_NONE
	go_menu_btn.pressed.connect(_return_to_menu)
	_game_over_panel.add_child(go_menu_btn)

	# Main Menu UI
	_menu_ui = MenuUI.new()
	_menu_ui.start_save_requested.connect(_on_start_save_requested)
	_menu_ui.options_closed_from_pause.connect(func() -> void: _pause_panel.visible = true)
	_menu_ui.help_requested.connect(_open_help)
	ui_root.add_child(_menu_ui)

	# Help UI (topmost)
	_help_ui = HelpUIScript.new()
	_help_ui.closed.connect(_on_help_closed)
	ui_root.add_child(_help_ui)

func _open_help() -> void:
	if not demo_mode:
		get_tree().paused = true
	_help_ui.open_help()
	_update_cursor()

func _on_help_closed() -> void:
	if not demo_mode and not _pause_panel.visible and not _shop_ui.visible and phase != Phase.GAME_OVER:
		get_tree().paused = false
	_update_cursor()

func handle_game_input(event: InputEvent) -> void:
	if _menu_ui.visible or (_help_ui != null and _help_ui.visible) or phase == Phase.GAME_OVER:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_ESCAPE:
			if _shop_ui.visible:
				_close_shop()
			else:
				_toggle_pause()
			return
		if kc == KEY_P and not _shop_ui.visible:
			_toggle_pause()
			return

	if get_tree().paused:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_7:
			var idx := kc - KEY_1
			selected_slot = -1 if selected_slot == idx else idx
			_refresh_hud()
		elif kc == KEY_ENTER and phase == Phase.PREP and not _shop_ui.visible:
			_start_wave()

	if event.is_action_pressed("shop"):
		if _shop_ui.visible:
			_close_shop()
		elif _player.is_in_shop_zone():
			_open_shop()
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			selected_slot = TOTAL_SLOTS - 1 if selected_slot == -1 else (selected_slot - 1 + TOTAL_SLOTS) % TOTAL_SLOTS
			_refresh_hud()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selected_slot = 0 if selected_slot == -1 else (selected_slot + 1) % TOTAL_SLOTS
			_refresh_hud()

	if event.is_action_pressed("interact"):
		if _shop_ui.visible or selected_slot == -1:
			return
		var mouse_tile := GameData.world_to_tile(get_global_mouse_position())
		if selected_slot == SLOT_DESTROY:
			_try_sell_defense(mouse_tile)
		else:
			_try_place_defense(mouse_tile)

func _toggle_pause() -> void:
	if phase == Phase.GAME_OVER or _shop_ui.visible:
		return
	var next_paused := not get_tree().paused
	get_tree().paused = next_paused
	_pause_score_label.text = "Score: %d" % score
	_pause_panel.visible = next_paused
	_confirm_menu_panel.visible = false
	_pause_btn.text = "RESUME" if next_paused else "PAUSE"
	_update_cursor()

func _cycle_speed() -> void:
	_speed_index = (_speed_index + 1) % SPEED_STEPS.size()
	var spd := SPEED_STEPS[_speed_index]
	Engine.time_scale = spd
	_speed_btn.text = "%sx" % ("1.5" if is_equal_approx(spd, 1.5) else str(int(spd)))

func _toggle_auto_skip() -> void:
	auto_skip = not auto_skip
	_auto_skip_btn.text = "AUTO:ON" if auto_skip else "AUTO:OFF"
	_auto_skip_btn.modulate = Color("#80ed99") if auto_skip else Color.WHITE
	if auto_skip and phase == Phase.PREP and not _shop_ui.visible and not get_tree().paused:
		_start_wave()

func _open_shop() -> void:
	var place_costs: Dictionary = {}
	for dt in GameData.DEFENSE_ORDER:
		place_costs[dt] = get_place_cost(dt)
	_shop_ui.refresh(
		paperclips,
		_player.velocity_level,
		_player.damage_level,
		_player.get_barrel_count(),
		defense_levels,
		place_costs
	)
	_shop_ui.visible = true
	_update_cursor()

func _close_shop() -> void:
	_shop_ui.visible = false
	_update_cursor()

func _on_upgrade_requested(upgrade_id: String) -> void:
	if upgrade_id == "pencil_vel":
		var cost := GameData.upgrade_cost(15, _player.velocity_level)
		if paperclips >= cost:
			paperclips -= cost
			_player.velocity_level += 1
	elif upgrade_id == "pencil_dmg":
		var cost := GameData.upgrade_cost(15, _player.damage_level)
		if paperclips >= cost:
			paperclips -= cost
			_player.damage_level += 1
	elif upgrade_id.begins_with("def_"):
		var def_type := int(upgrade_id.substr(4))
		var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
		var lv: int = int(defense_levels[def_type])
		var cost := GameData.upgrade_cost(int(def["upg_base"]), lv)
		if paperclips >= cost:
			paperclips -= cost
			defense_levels[def_type] = lv + 1
			for item in _grid_items.values():
				if item.type == def_type:
					item.apply_upgrade_level(lv + 1)

	_open_shop()
	_refresh_hud()

func get_place_cost(def_type: int) -> int:
	var base_cost := int(GameData.DEFENSE_DEFS[def_type]["cost"])
	var count := int(placed_counts.get(def_type, 0))
	return GameData.upgrade_cost(base_cost, count)

func get_sell_refund(def_type: int) -> int:
	var count := int(placed_counts.get(def_type, 0))
	if count <= 0:
		return 0
	var base_cost := int(GameData.DEFENSE_DEFS[def_type]["cost"])
	var last_tier_cost := GameData.upgrade_cost(base_cost, count - 1)
	return int(floor(float(last_tier_cost) * 0.5))

func _try_place_defense(tile: Vector2i) -> void:
	if not GameData.is_buildable_tile(tile):
		return
	if _grid_items.has(tile):
		return

	var def_type: int = GameData.DEFENSE_ORDER[selected_slot]
	var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
	var cost := get_place_cost(def_type)
	if paperclips < cost:
		return

	paperclips -= cost
	placed_counts[def_type] = int(placed_counts.get(def_type, 0)) + 1
	var item := _create_defense_item(def_type, tile, int(defense_levels[def_type]))
	item.purchase_cost = cost
	_particles.spawn_burst(item.position, def["color"], 6, 12.0, 32.0, 1, 0.25)
	_refresh_hud()

func _try_sell_defense(tile: Vector2i) -> void:
	if not _grid_items.has(tile):
		return
	var item: DefenseItem = _grid_items[tile]
	var refund := get_sell_refund(item.type)
	paperclips += refund
	placed_counts[item.type] = maxi(0, int(placed_counts.get(item.type, 0)) - 1)
	_particles.spawn_burst(item.position, Color("#f4d58d"), 8, 12.0, 36.0, 2, 0.3)
	_grid_items.erase(tile)
	item.queue_free()
	_refresh_hud()

func _on_repaired_target(from_pos: Vector2, to_pos: Vector2, amount: float) -> void:
	_particles.spawn_burst(to_pos, Color("#f8f9fa"), 4, 8.0, 22.0, 2, 0.3)
	_particles.spawn_burst(to_pos, Color("#48cae4"), 3, 6.0, 18.0, 1, 0.25)
	_glue_streams.append({
		"from": from_pos,
		"to": to_pos,
		"life": 0.18,
		"max_life": 0.18,
	})
	if not demo_mode:
		_spawn_floating_number(to_pos, "+" + _format_number(amount), Color("#80ed99"))

func _on_defense_destroyed(item: DefenseItem) -> void:
	var burst_c := Color("#f4a261") if item.type == GameData.DefenseType.ERASER_WALL else Color("#adb5bd")
	_particles.spawn_burst(item.position, burst_c, 10, 15.0, 45.0, 2, 0.35)
	placed_counts[item.type] = maxi(0, int(placed_counts.get(item.type, 0)) - 1)
	_grid_items.erase(item.grid_pos)
	item.queue_free()
	_refresh_hud()

func _on_spawn_projectile(kind: int, pos: Vector2, vel: Vector2, damage: float, knockback: float, pierce: int = 1) -> void:
	var p := Projectile.new()
	p.setup(kind, pos, vel, damage, knockback, pierce)
	p.z_index = 4
	add_child(p)
	_projectiles.append(p)

func _start_wave() -> void:
	if phase != Phase.PREP:
		return
	phase = Phase.WAVE
	_start_btn.visible = false
	for dn in _damage_numbers:
		var lbl: Label = dn["label"]
		if is_instance_valid(lbl):
			lbl.queue_free()
	_damage_numbers.clear()
	_glue_streams.clear()
	_spawn_queue.clear()

	var total_count := 5 + wave * 3
	for i in range(total_count):
		var roll := randf()
		if wave >= 3 and roll < 0.22:
			_spawn_queue.append(GameData.EnemyType.SCISSORS)
		elif wave >= 2 and roll < 0.44:
			_spawn_queue.append(GameData.EnemyType.BOOK)
		else:
			_spawn_queue.append(GameData.EnemyType.PAPER_BALL)

	if wave % 5 == 0:
		_spawn_queue.append(GameData.EnemyType.BOARD_ERASER)

	_spawn_timer = 0.4
	_refresh_hud()

func _spawn_next_enemy() -> void:
	if _spawn_queue.is_empty():
		return
	var etype: int = _spawn_queue.pop_front()
	var lane := randi_range(GameData.PLAYABLE_MIN_ROW, GameData.PLAYABLE_MAX_ROW)
	var e := Enemy.new()
	e.setup(etype, lane, wave, difficulty)
	e.z_index = 3
	e.died.connect(_on_enemy_died)
	e.reached_base.connect(_on_enemy_reached_base)
	e.damaged.connect(_on_enemy_damaged)
	add_child(e)
	_enemies.append(e)

func _format_number(amount: float) -> String:
	var rounded := snappedf(amount, 0.1)
	if is_equal_approx(rounded, roundf(rounded)):
		return "%d" % int(roundf(rounded))
	return "%.1f" % rounded

func _spawn_floating_number(world_pos: Vector2, text: String, color: Color, font_size: int = 32) -> void:
	if not is_instance_valid(_ui_root):
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.position = world_pos * GameData.UI_SCALE + Vector2(randf_range(-14.0, 14.0), randf_range(-20.0, -8.0))
	_ui_root.add_child(lbl)
	_damage_numbers.append({
		"label": lbl,
		"vel": Vector2(randf_range(-10.0, 10.0), -38.0),
		"life": 0.45,
		"max_life": 0.45,
	})

func _on_enemy_damaged(world_pos: Vector2, amount: float) -> void:
	if demo_mode:
		return
	var color := Color("#ffea00") if amount >= 20.0 else Color.WHITE
	_spawn_floating_number(world_pos, _format_number(amount), color)

func _on_enemy_died(enemy: Enemy) -> void:
	if not demo_mode:
		paperclips += enemy.reward
		score += enemy.score_reward
	var def: Dictionary = GameData.ENEMY_DEFS[enemy.type]
	_particles.spawn_burst(enemy.position, def["color"], 12, 18.0, 55.0, 2, 0.4)
	if enemy.trait_type == GameData.EnemyTrait.VOLATILE:
		_particles.spawn_burst(enemy.position, Color("#f77f00"), 18, 24.0, 68.0, 2, 0.45)
		var blast_dmg := 22.0 + 4.0 * float(int(floor(float(wave) / 5.0)))
		for item: DefenseItem in _grid_items.values().duplicate():
			if is_instance_valid(item) and item.position.distance_to(enemy.position) <= 24.0:
				item.take_damage(blast_dmg)
	_enemies.erase(enemy)
	enemy.queue_free()
	if not demo_mode:
		_refresh_hud()

func _on_enemy_reached_base(enemy: Enemy, dmg: int) -> void:
	if demo_mode:
		_enemies.erase(enemy)
		enemy.queue_free()
		return
	base_hp = maxi(0, base_hp - dmg)
	_particles.spawn_burst(enemy.position, Color("#e63946"), 10, 15.0, 40.0, 2, 0.35)
	_enemies.erase(enemy)
	enemy.queue_free()
	if base_hp <= 0:
		phase = Phase.GAME_OVER
		_game_over_label.text = "GAME OVER\nReached Wave %d\nScore: %d" % [wave, score]
		_game_over_panel.visible = true
		_update_cursor()
	_refresh_hud()

func _restart_game() -> void:
	for item in _grid_items.values():
		item.queue_free()
	_grid_items.clear()
	for e in _enemies:
		e.queue_free()
	_enemies.clear()
	for p in _projectiles:
		if is_instance_valid(p):
			p.queue_free()
	_projectiles.clear()
	for dn in _damage_numbers:
		var lbl: Label = dn["label"]
		if is_instance_valid(lbl):
			lbl.queue_free()
	_damage_numbers.clear()
	_glue_streams.clear()
	_spawn_queue.clear()

	wave = 1
	prep_timer = GameData.PREP_DURATION
	paperclips = GameData.INITIAL_PAPERCLIPS
	base_hp = GameData.INITIAL_BASE_HP
	score = 0
	_player.velocity_level = 0
	_player.damage_level = 0
	_player.position = Vector2(56, 96)
	for dt in GameData.DEFENSE_ORDER:
		defense_levels[dt] = 0
		placed_counts[dt] = 0
	phase = Phase.PREP
	selected_slot = -1
	get_tree().paused = false
	_pause_panel.visible = false
	_pause_btn.text = "PAUSE"
	_game_over_panel.visible = false
	_start_btn.visible = true
	_hud_root.visible = true
	_refresh_hud()
	_update_cursor()
	_save_current_game()

func _clear_world_entities() -> void:
	for item in _grid_items.values():
		item.queue_free()
	_grid_items.clear()
	for e in _enemies:
		e.queue_free()
	_enemies.clear()
	for p in _projectiles:
		if is_instance_valid(p):
			p.queue_free()
	_projectiles.clear()
	for dn in _damage_numbers:
		var lbl: Label = dn["label"]
		if is_instance_valid(lbl):
			lbl.queue_free()
	_damage_numbers.clear()
	_glue_streams.clear()
	_spawn_queue.clear()

func _on_start_save_requested(slot_idx: int, save_data: Dictionary, is_new_save: bool = false) -> void:
	demo_mode = false
	_player.set_process(true)
	Engine.time_scale = SPEED_STEPS[_speed_index]
	_clear_world_entities()
	current_slot = slot_idx
	difficulty = int(save_data.get("difficulty", GameData.Difficulty.NORMAL))
	wave = int(save_data.get("wave", 1))
	score = int(save_data.get("score", 0))
	paperclips = int(save_data.get("paperclips", GameData.INITIAL_PAPERCLIPS))
	base_hp = int(save_data.get("base_hp", GameData.INITIAL_BASE_HP))
	auto_skip = bool(save_data.get("auto_skip", false))
	_auto_skip_btn.text = "AUTO:ON" if auto_skip else "AUTO:OFF"
	_auto_skip_btn.modulate = Color("#80ed99") if auto_skip else Color.WHITE

	_player.velocity_level = int(save_data.get("velocity_level", 0))
	_player.damage_level = int(save_data.get("damage_level", 0))
	_player.position = Vector2(56, 96)

	var saved_dl: Dictionary = save_data.get("defense_levels", {})
	var saved_pc: Dictionary = save_data.get("placed_counts", {})
	for dt in GameData.DEFENSE_ORDER:
		defense_levels[dt] = int(saved_dl.get(str(dt), 0))
		placed_counts[dt] = int(saved_pc.get(str(dt), 0))

	var saved_items: Array = save_data.get("grid_items", [])
	for entry in saved_items:
		var dt := int(entry.get("type", 0))
		var tile := Vector2i(int(entry.get("col", 3)), int(entry.get("row", 2)))
		var lv := int(entry.get("level", defense_levels.get(dt, 0)))
		var item := _create_defense_item(dt, tile, lv)
		item.hp = minf(item.max_hp, float(entry.get("hp", item.max_hp)))

	phase = Phase.PREP
	prep_timer = GameData.PREP_DURATION
	selected_slot = -1
	get_tree().paused = false
	_pause_panel.visible = false
	_pause_btn.text = "PAUSE"
	_game_over_panel.visible = false
	_start_btn.visible = true
	_hud_root.visible = true
	_refresh_hud()
	_update_cursor()
	if is_new_save:
		_open_help()

func _save_current_game() -> void:
	if demo_mode or current_slot < 0 or phase == Phase.GAME_OVER:
		return
	var def_lv_dict := {}
	var placed_dict := {}
	for dt in GameData.DEFENSE_ORDER:
		def_lv_dict[str(dt)] = int(defense_levels.get(dt, 0))
		placed_dict[str(dt)] = int(placed_counts.get(dt, 0))

	var items_arr: Array = []
	for item: DefenseItem in _grid_items.values():
		items_arr.append({
			"type": item.type,
			"col": item.grid_pos.x,
			"row": item.grid_pos.y,
			"hp": item.hp,
			"level": item.level,
		})

	SaveManager.save_slot(current_slot, {
		"slot": current_slot,
		"difficulty": difficulty,
		"wave": wave,
		"score": score,
		"paperclips": paperclips,
		"base_hp": base_hp,
		"auto_skip": auto_skip,
		"velocity_level": _player.velocity_level,
		"damage_level": _player.damage_level,
		"defense_levels": def_lv_dict,
		"placed_counts": placed_dict,
		"grid_items": items_arr,
	})

func _start_demo_mode() -> void:
	demo_mode = true
	Engine.time_scale = 1.0
	_clear_world_entities()
	_player.set_process(false)
	_player.position = Vector2(40, 96)
	_player.reset_visuals()
	_hud_root.visible = false
	_shop_ui.visible = false
	_pause_panel.visible = false
	_game_over_panel.visible = false
	get_tree().paused = false

	var preset := randi_range(0, 2)
	for r in range(GameData.PLAYABLE_MIN_ROW, GameData.PLAYABLE_MAX_ROW + 1):
		match preset:
			0:
				_place_demo_item(GameData.DefenseType.SHARPENER, Vector2i(4, r), 2)
				_place_demo_item(GameData.DefenseType.ERASER_WALL, Vector2i(7, r), 1)
			1:
				_place_demo_item(GameData.DefenseType.NEEDLE_CANNON, Vector2i(4, r), 1)
				if r % 2 == 0:
					_place_demo_item(GameData.DefenseType.SHARPENER, Vector2i(5, r), 1)
				else:
					_place_demo_item(GameData.DefenseType.GLUE_TRAP, Vector2i(8, r), 1)
				_place_demo_item(GameData.DefenseType.ERASER_WALL, Vector2i(7, r), 1)
			2:
				if r % 2 == 0:
					_place_demo_item(GameData.DefenseType.HOLE_PUNCH, Vector2i(3, r), 1)
				else:
					_place_demo_item(GameData.DefenseType.NEEDLE_CANNON, Vector2i(3, r), 1)
				_place_demo_item(GameData.DefenseType.SHARPENER, Vector2i(5, r), 1)
				_place_demo_item(GameData.DefenseType.ERASER_WALL, Vector2i(7, r), 1)

	if preset == 0:
		_place_demo_item(GameData.DefenseType.GLUE_REPAIR, Vector2i(6, 3), 1)
		_place_demo_item(GameData.DefenseType.GLUE_REPAIR, Vector2i(6, 7), 1)
	elif preset == 2:
		_place_demo_item(GameData.DefenseType.GLUE_REPAIR, Vector2i(6, 4), 1)
		_place_demo_item(GameData.DefenseType.GLUE_REPAIR, Vector2i(6, 7), 1)

	_demo_spawn_timer = 0.5
	_update_cursor()

func _create_defense_item(def_type: int, tile: Vector2i, lv: int) -> DefenseItem:
	var item := DefenseItem.new()
	item.setup(def_type, tile, lv)
	item.fired_projectile.connect(_on_spawn_projectile)
	item.repaired_target.connect(_on_repaired_target)
	item.destroyed.connect(_on_defense_destroyed)
	_defense_layer.add_child(item)
	_grid_items[tile] = item
	return item

func _place_demo_item(def_type: int, tile: Vector2i, lv: int) -> void:
	if _grid_items.has(tile):
		return
	_create_defense_item(def_type, tile, lv)

func _return_to_menu() -> void:
	if phase == Phase.GAME_OVER:
		SaveManager.delete_slot(current_slot)
	_confirm_menu_panel.visible = false
	_menu_ui.open_menu()
	_start_demo_mode()

func _process(delta: float) -> void:
	if (not demo_mode and phase == Phase.GAME_OVER) or _shop_ui.visible or get_tree().paused:
		queue_redraw()
		return

	if demo_mode:
		_demo_spawn_timer -= delta
		if _demo_spawn_timer <= 0.0:
			_demo_spawn_timer = 1.45
			var roll := randf()
			var etype := GameData.EnemyType.PAPER_BALL
			if roll < 0.2:
				etype = GameData.EnemyType.BOOK
			elif roll < 0.45:
				etype = GameData.EnemyType.SCISSORS
			var lane := randi_range(GameData.PLAYABLE_MIN_ROW, GameData.PLAYABLE_MAX_ROW)
			var e := Enemy.new()
			e.setup(etype, lane, 1, GameData.Difficulty.NORMAL)
			e.z_index = 3
			e.died.connect(_on_enemy_died)
			e.reached_base.connect(_on_enemy_reached_base)
			e.damaged.connect(_on_enemy_damaged)
			add_child(e)
			_enemies.append(e)

	var di := _damage_numbers.size() - 1
	while di >= 0:
		var dn: Dictionary = _damage_numbers[di]
		dn["life"] -= delta
		var lbl: Label = dn["label"]
		if dn["life"] <= 0.0 or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			_damage_numbers.remove_at(di)
		else:
			lbl.position += dn["vel"] * delta
			dn["vel"].y *= pow(0.25, delta)
			lbl.modulate.a = clampf(dn["life"] / dn["max_life"], 0.0, 1.0)
		di -= 1

	if not demo_mode and phase == Phase.PREP:
		prep_timer -= delta
		if prep_timer <= 0.0:
			_start_wave()
		_refresh_hud()
	elif not demo_mode and phase == Phase.WAVE:
		if not _spawn_queue.is_empty():
			_spawn_timer -= delta
			if _spawn_timer <= 0.0:
				_spawn_next_enemy()
				_spawn_timer = maxf(0.45, 1.5 - float(wave) * 0.07)
		elif _enemies.is_empty():
			wave += 1
			phase = Phase.PREP
			_save_current_game()
			if auto_skip:
				_start_wave()
			else:
				prep_timer = GameData.PREP_DURATION
				_start_btn.visible = true
				_refresh_hud()

	# Update glue streams
	var gi := _glue_streams.size() - 1
	while gi >= 0:
		_glue_streams[gi]["life"] -= delta
		if _glue_streams[gi]["life"] <= 0.0:
			_glue_streams.remove_at(gi)
		gi -= 1

	# Update defenses
	for item: DefenseItem in _grid_items.values():
		if item.type == GameData.DefenseType.GLUE_REPAIR:
			item.update_defense(delta, false)
			item.update_repair(delta, _grid_items)
			continue
		var has_enemy := false
		for e in _enemies:
			if e.occupies_lane(item.grid_pos.y) and e.position.x >= item.position.x:
				has_enemy = true
				break
		item.update_defense(delta, has_enemy)

	# Update enemies
	var enemies_copy: Array[Enemy] = _enemies.duplicate()
	for e: Enemy in enemies_copy:
		if not is_instance_valid(e):
			continue
		var blocking: Array = []
		var traps: Array = []
		var er: Rect2 = e.get_hit_rect()
		for item: DefenseItem in _grid_items.values():
			if not e.occupies_lane(item.grid_pos.y):
				continue
			var ir: Rect2 = Rect2(item.position - Vector2(6, 6), Vector2(12, 12))
			if er.intersects(ir):
				if item.is_floor_trap():
					traps.append(item)
				else:
					blocking.append(item)
		e.update_enemy(delta, blocking, traps)

	# Projectile collisions
	var pi := _projectiles.size() - 1
	while pi >= 0:
		var p: Projectile = _projectiles[pi]
		if not is_instance_valid(p):
			_projectiles.remove_at(pi)
			pi -= 1
			continue
		for e in _enemies:
			if not is_instance_valid(e) or e in p.hit_enemies:
				continue
			if e.get_hit_rect().grow(p.radius).has_point(p.position):
				p.hit_enemies.append(e)
				p.pierce_left -= 1
				e.take_damage(p.damage, p.knockback)
				_particles.spawn_burst(p.position, Color("#f1faee"), 4, 10.0, 28.0, 1, 0.2)
				if p.pierce_left <= 0:
					break
		if p.pierce_left <= 0:
			_projectiles.remove_at(pi)
			p.queue_free()
		pi -= 1

	_update_prompt()
	queue_redraw()

func _make_floating_prompt(text_color: Color) -> Label:
	var lbl := Label.new()
	lbl.visible = false
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.95))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl

func _place_prompt_near(ctrl: Control, anchor_ui: Vector2, half_target_h: float) -> void:
	ctrl.reset_size()
	var sz := ctrl.get_combined_minimum_size()
	var x := clampf(anchor_ui.x - sz.x * 0.5, 8.0, float(GameData.UI_W) - sz.x - 8.0)
	var above_y := anchor_ui.y - half_target_h - sz.y - 4.0
	var y := above_y
	if above_y < 42.0:
		y = anchor_ui.y + half_target_h + 4.0
	ctrl.position = Vector2(x, y)

func _update_prompt() -> void:
	if phase == Phase.GAME_OVER or get_tree().paused or _shop_ui.visible:
		_tile_prompt_box.visible = false
		_shop_prompt_label.visible = false
		_shop_hint_label.visible = false
		return

	if phase == Phase.PREP:
		var elapsed := GameData.PREP_DURATION - prep_timer
		if elapsed < 10.0:
			_shop_hint_label.visible = true
			_shop_hint_label.modulate.a = 1.0
			_shop_hint_label.position.x = 204.0 + sin(float(Time.get_ticks_msec()) * 0.005) * 6.0
		elif elapsed < 11.0:
			_shop_hint_label.visible = true
			_shop_hint_label.modulate.a = clampf(1.0 - (elapsed - 10.0), 0.0, 1.0)
			_shop_hint_label.position.x = 204.0 + sin(float(Time.get_ticks_msec()) * 0.005) * 6.0
		else:
			_shop_hint_label.visible = false
	else:
		_shop_hint_label.visible = false

	# Shop prompt above/below player
	if _player.is_in_shop_zone():
		_shop_prompt_label.text = "(B) Buy"
		_shop_prompt_label.visible = true
		_place_prompt_near(_shop_prompt_label, _player.position * GameData.UI_SCALE, 24.0)
	else:
		_shop_prompt_label.visible = false

	# Tile prompt above/below hovered tile
	var tile_text := ""
	var tile := GameData.world_to_tile(get_global_mouse_position())
	if selected_slot != -1 and GameData.is_buildable_tile(tile):
		if selected_slot == SLOT_DESTROY:
			if _grid_items.has(tile):
				var item: DefenseItem = _grid_items[tile]
				var refund := get_sell_refund(item.type)
				tile_text = "(F) Sell +%d" % refund
		else:
			if not _grid_items.has(tile):
				var def_type: int = GameData.DEFENSE_ORDER[selected_slot]
				var cost := get_place_cost(def_type)
				if paperclips >= cost:
					tile_text = "(F) Place %d" % cost
				else:
					tile_text = "Need %d" % cost

	if tile_text != "":
		_tile_prompt_label.text = tile_text
		_tile_prompt_box.visible = true
		var tile_center_ui := GameData.tile_to_world_center(tile.x, tile.y) * GameData.UI_SCALE
		_place_prompt_near(_tile_prompt_box, tile_center_ui, float(GameData.TILE_SIZE) * 0.5 * GameData.UI_SCALE)
	else:
		_tile_prompt_box.visible = false

func _make_cropped_atlas(tex_path: String) -> Texture2D:
	return GameData.make_cropped_atlas(tex_path)

func _refresh_hud() -> void:
	_hp_label.text = "%d" % base_hp
	_clips_label.text = "%d" % paperclips
	_hud_label.text = "WAVE %d" % wave
	_score_label.text = "Score: %d" % score

	if phase == Phase.PREP:
		_prep_timer_label.text = "%ds" % int(ceilf(prep_timer))
		_prep_box.visible = true
	else:
		_prep_box.visible = false

	if phase == Phase.WAVE:
		_enemies_left_label.text = "Enemies Left: %d" % (_spawn_queue.size() + _enemies.size())
		_enemies_left_label.visible = true
	else:
		_enemies_left_label.visible = false

	if selected_slot >= 0 and selected_slot < GameData.DEFENSE_ORDER.size():
		var sel_dt: int = GameData.DEFENSE_ORDER[selected_slot]
		_hotbar_name_label.text = str(GameData.DEFENSE_DEFS[sel_dt]["name"])
		_hotbar_name_label.visible = true
	elif selected_slot == SLOT_DESTROY:
		_hotbar_name_label.text = "Sell Defense"
		_hotbar_name_label.visible = true
	else:
		_hotbar_name_label.visible = false

	for i in range(_hotbar_slots.size()):
		var slot: Dictionary = _hotbar_slots[i]
		var slot_root: Control = slot["root"]
		var hl_rect: TextureRect = slot["hl"]
		var icon_rect: TextureRect = slot["icon"]
		var key_lbl: Label = slot["key"]
		var cost_lbl: Label = slot["cost"]
		var is_sel := (i == selected_slot)

		slot_root.z_index = 2 if is_sel else 0
		hl_rect.visible = is_sel
		icon_rect.position.y = 0.0 if is_sel else 4.0
		key_lbl.position.y = -10.0 if is_sel else -6.0

		if i < GameData.DEFENSE_ORDER.size():
			var dt: int = GameData.DEFENSE_ORDER[i]
			var cost := get_place_cost(dt)
			var affordable := paperclips >= cost
			cost_lbl.text = "%d" % cost
			cost_lbl.add_theme_color_override("font_color", Color("#ffd166") if is_sel else (Color("#f1faee") if affordable else Color("#e63946")))
			icon_rect.modulate = Color.WHITE if (affordable or is_sel) else Color(0.6, 0.6, 0.6, 0.9)
		else:
			cost_lbl.text = "SELL"
			cost_lbl.add_theme_color_override("font_color", Color("#ffd166") if is_sel else Color("#ffb703"))
			icon_rect.modulate = Color.WHITE

func _draw() -> void:
	var ts := GameData.TILE_SIZE
	var play_y := GameData.PLAYABLE_MIN_ROW * ts
	var play_h := (GameData.PLAYABLE_MAX_ROW - GameData.PLAYABLE_MIN_ROW + 1) * ts

	# Base background fill
	draw_rect(Rect2(0, 0, GameData.VIEWPORT_W, GameData.VIEWPORT_H), Color("#2b1d17"))

	# Left 3x8 Base & Shop sprite (Cols 0..2, Rows 2..9)
	if _tex_base_shop != null:
		draw_texture_rect(_tex_base_shop, Rect2(0, play_y, 3 * ts, play_h), false)
	else:
		var base_w := (GameData.BASE_END_COL + 1) * ts
		draw_rect(Rect2(0, play_y, base_w, play_h), Color("#3d405b"))

	# Playable floor tiles (Cols 3..15, Rows 2..9)
	for r in range(GameData.PLAYABLE_MIN_ROW, GameData.PLAYABLE_MAX_ROW + 1):
		var floor_tex := _tex_tile_top_shadow if r == GameData.PLAYABLE_MIN_ROW else _tex_tile_floor
		for c in range(GameData.BUILD_MIN_COL, GameData.GRID_COLS):
			var tile_rect := Rect2(c * ts, r * ts, ts, ts)
			if floor_tex != null:
				draw_texture_rect(floor_tex, tile_rect, false)
			else:
				draw_rect(tile_rect, Color("#d4a373"))

	# Unplaceable right-side gray filter (Cols 13..15, Rows 2..9)
	var spawn_x := GameData.SPAWN_MIN_COL * ts
	draw_rect(Rect2(spawn_x, play_y, GameData.VIEWPORT_W - spawn_x, play_h), Color(0.14, 0.14, 0.18, 0.30))

	# Subtle grid lines on buildable & spawn tiles
	for c in range(GameData.BUILD_MIN_COL, GameData.GRID_COLS):
		var x := c * ts
		draw_line(Vector2(x, play_y), Vector2(x, play_y + play_h), Color(0, 0, 0, 0.08), 1.0)
	for r in range(GameData.PLAYABLE_MIN_ROW + 1, GameData.PLAYABLE_MAX_ROW + 1):
		var y := r * ts
		draw_line(Vector2(GameData.BUILD_MIN_COL * ts, y), Vector2(GameData.VIEWPORT_W, y), Color(0, 0, 0, 0.08), 1.0)

	# Top 2 rows 16x22 border boxes (bottom 2 rows are drawn on _bottom_border_layer at z_index 8)
	for r in range(GameData.PLAYABLE_MIN_ROW):
		var by := r * ts - 6
		for c in range(GameData.GRID_COLS):
			var bx := c * ts
			if _tex_border_box != null:
				draw_texture_rect(_tex_border_box, Rect2(bx, by, 16, 22), false)
			else:
				draw_rect(Rect2(bx, r * ts, ts, ts), Color("#5c4033"))

	# Glue repair streams
	for gs in _glue_streams:
		var alpha := clampf(gs["life"] / gs["max_life"], 0.0, 1.0)
		draw_line(gs["from"], gs["to"], Color(0.95, 0.98, 1.0, alpha), 1.5)

	# Hovered buildable / sellable tile highlight
	if phase != Phase.GAME_OVER and not _shop_ui.visible and selected_slot != -1:
		var tile := GameData.world_to_tile(get_global_mouse_position())
		if GameData.is_buildable_tile(tile):
			var tile_rect := Rect2(tile.x * ts, tile.y * ts, ts, ts)
			var tint: Color
			if selected_slot == SLOT_DESTROY:
				var can_sell := _grid_items.has(tile)
				tint = Color(1.0, 0.8, 0.2, 0.72) if can_sell else Color(0.6, 0.6, 0.6, 0.35)
			else:
				var def_type: int = GameData.DEFENSE_ORDER[selected_slot]
				var cost := get_place_cost(def_type)
				var can_place := not _grid_items.has(tile) and paperclips >= cost
				tint = Color(1.0, 1.0, 1.0, 0.68) if can_place else Color(1.0, 0.3, 0.3, 0.68)
				if def_type == GameData.DefenseType.GLUE_REPAIR:
					var r := 1 + int(floor(float(defense_levels.get(GameData.DefenseType.GLUE_REPAIR, 0)) / 10.0))
					var rx := (tile.x - r) * ts
					var ry := (tile.y - r) * ts
					var rw := (2 * r + 1) * ts
					draw_rect(Rect2(rx, ry, rw, rw), Color(0.28, 0.79, 0.89, 0.55), false, 1.0)
			if _tex_place_hl != null:
				draw_texture_rect(_tex_place_hl, tile_rect, false, tint)
			else:
				draw_rect(tile_rect, tint)

func _draw_bottom_border() -> void:
	var ts := GameData.TILE_SIZE
	for r in range(GameData.PLAYABLE_MAX_ROW + 1, GameData.GRID_ROWS):
		var by := r * ts - 6
		for c in range(GameData.GRID_COLS):
			var bx := c * ts
			if _tex_border_box != null:
				_bottom_border_layer.draw_texture_rect(_tex_border_box, Rect2(bx, by, 16, 22), false)
			else:
				_bottom_border_layer.draw_rect(Rect2(bx, r * ts, ts, ts), Color("#5c4033"))
