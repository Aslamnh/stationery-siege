class_name ShopUI
extends Control

signal upgrade_requested(upgrade_id: String)
signal closed()

var _buttons: Dictionary = {}
var _panel: PanelContainer
var _clips_label: Label
var _barrel_label: Label

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.6)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_panel = PanelContainer.new()
	_panel.position = Vector2(160, 76)
	_panel.size = Vector2(640, 488)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1d2432")
	style.border_color = Color("#e9c46a")
	style.set_border_width_all(3)
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "BASE SHOP"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#e9c46a"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_clips_label = Label.new()
	_clips_label.text = "Clips: 0"
	_clips_label.add_theme_font_size_override("font_size", 32)
	_clips_label.add_theme_color_override("font_color", Color("#a8dadc"))
	header.add_child(_clips_label)

	var close_btn := _make_btn("X", func() -> void:
		closed.emit()
	)
	close_btn.custom_minimum_size = Vector2(44, 34)
	header.add_child(close_btn)

	# Weapon upgrades
	_add_upgrade_row(vbox, "pencil_vel", "Pencil Rate & Speed")
	_add_upgrade_row(vbox, "pencil_dmg", "Pencil Damage")

	_barrel_label = Label.new()
	_barrel_label.text = "Barrels: 1 (Next +1 at Lv 10)"
	_barrel_label.add_theme_font_size_override("font_size", 24)
	_barrel_label.add_theme_color_override("font_color", Color("#f4a261"))
	vbox.add_child(_barrel_label)

	# Defense upgrades
	for def_type in GameData.DEFENSE_ORDER:
		var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
		_add_upgrade_row(vbox, "def_%d" % def_type, str(def["name"]))

func _add_upgrade_row(parent: VBoxContainer, id: String, label_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var btn := _make_btn("Lv 0 | 10", func() -> void:
		upgrade_requested.emit(id)
	)
	btn.custom_minimum_size = Vector2(210, 34)
	row.add_child(btn)
	_buttons[id] = btn

func _make_btn(text: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 28)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pivot_offset = Vector2(105, 17)
	btn.pressed.connect(on_press)
	btn.mouse_entered.connect(func() -> void:
		btn.scale = Vector2(1.05, 1.05)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.scale = Vector2.ONE
	)
	return btn

func refresh(
	paperclips: int,
	vel_lv: int,
	dmg_lv: int,
	barrels: int,
	def_levels: Dictionary
) -> void:
	_clips_label.text = "Clips: %d " % paperclips
	var total_lv := vel_lv + dmg_lv
	var next_split := (int(floor(float(total_lv) / 10.0)) + 1) * 10
	_barrel_label.text = "Barrels: %d  (Next +1 at Pencil Lv %d)" % [barrels, next_split]

	_update_btn("pencil_vel", vel_lv, GameData.upgrade_cost(15, vel_lv), paperclips)
	_update_btn("pencil_dmg", dmg_lv, GameData.upgrade_cost(15, dmg_lv), paperclips)

	for def_type in GameData.DEFENSE_ORDER:
		var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
		var lv: int = int(def_levels.get(def_type, 0))
		var cost := GameData.upgrade_cost(int(def["upg_base"]), lv)
		_update_btn("def_%d" % def_type, lv, cost, paperclips)

func _update_btn(id: String, lv: int, cost: int, paperclips: int) -> void:
	var btn: Button = _buttons[id]
	btn.text = "Lv %d | %d" % [lv, cost]
	btn.disabled = paperclips < cost
