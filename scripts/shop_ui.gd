class_name ShopUI
extends Control

signal upgrade_requested(upgrade_id: String)
signal closed()

var _buttons: Dictionary = {}
var _btn_contents: Dictionary = {}
var _panel: PanelContainer
var _stats_panel: PanelContainer
var _clips_label: Label
var _barrel_label: Label
var _stats_title: Label
var _place_cost_row: HBoxContainer
var _place_cost_label: Label
var _stats_body: Label
var _clip_tex: Texture2D

var _hovered_id: String = ""
var _state: Dictionary = {}

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_clip_tex = load("res://assets/ui/clip_icon.png")

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.62)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Left Panel: Shop (horizontally left, vertically centered)
	_panel = PanelContainer.new()
	_panel.position = Vector2(24, 104)
	_panel.size = Vector2(560, 560)
	_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#e9c46a")))
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "BASE SHOP"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#e9c46a"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var clips_box := HBoxContainer.new()
	clips_box.add_theme_constant_override("separation", 6)
	header.add_child(clips_box)

	_clips_label = Label.new()
	_clips_label.text = "0"
	_clips_label.add_theme_font_size_override("font_size", 32)
	_clips_label.add_theme_color_override("font_color", Color("#a8dadc"))
	clips_box.add_child(_clips_label)

	var header_clip_icon := TextureRect.new()
	header_clip_icon.texture = _clip_tex
	header_clip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header_clip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	header_clip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_clip_icon.custom_minimum_size = Vector2(32, 32)
	clips_box.add_child(header_clip_icon)

	var close_btn := _make_btn("X", func() -> void:
		closed.emit()
	)
	close_btn.custom_minimum_size = Vector2(44, 34)
	close_btn.pivot_offset = Vector2(22, 17)
	header.add_child(close_btn)

	# Weapon upgrades
	_add_upgrade_row(vbox, "pencil_vel", "Pencil Rate & Speed")
	_add_upgrade_row(vbox, "pencil_dmg", "Pencil Damage")

	_barrel_label = Label.new()
	_barrel_label.text = "Barrels: 1 (Next +1 at Lv 10)"
	_barrel_label.add_theme_font_size_override("font_size", 32)
	_barrel_label.add_theme_color_override("font_color", Color("#f4a261"))
	vbox.add_child(_barrel_label)

	# Defense upgrades
	for def_type in GameData.DEFENSE_ORDER:
		var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
		_add_upgrade_row(vbox, "def_%d" % def_type, str(def["name"]))

	# Right Panel: Live Stats & Upgrade Preview
	_stats_panel = PanelContainer.new()
	_stats_panel.position = Vector2(600, 104)
	_stats_panel.size = Vector2(400, 560)
	_stats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#a8dadc")))
	add_child(_stats_panel)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 10)
	_stats_panel.add_child(stats_vbox)

	_stats_title = Label.new()
	_stats_title.text = "WEAPON STATS"
	_stats_title.add_theme_font_size_override("font_size", 32)
	_stats_title.add_theme_color_override("font_color", Color("#a8dadc"))
	stats_vbox.add_child(_stats_title)

	_place_cost_row = HBoxContainer.new()
	_place_cost_row.visible = false
	_place_cost_row.add_theme_constant_override("separation", 6)
	stats_vbox.add_child(_place_cost_row)

	_place_cost_label = Label.new()
	_place_cost_label.add_theme_font_size_override("font_size", 32)
	_place_cost_label.add_theme_color_override("font_color", Color("#f1faee"))
	_place_cost_row.add_child(_place_cost_label)

	var place_clip_icon := TextureRect.new()
	place_clip_icon.texture = _clip_tex
	place_clip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	place_clip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place_clip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place_clip_icon.custom_minimum_size = Vector2(32, 32)
	_place_cost_row.add_child(place_clip_icon)

	_stats_body = Label.new()
	_stats_body.text = ""
	_stats_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_body.add_theme_font_size_override("font_size", 32)
	_stats_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_vbox.add_child(_stats_body)

func _make_panel_style(border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1d2432")
	style.border_color = border_color
	style.set_border_width_all(3)
	style.set_content_margin_all(18)
	return style

func _add_upgrade_row(parent: VBoxContainer, id: String, label_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_entered.connect(func() -> void: _set_hovered(id))
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var btn := _make_btn("", func() -> void:
		upgrade_requested.emit(id)
	)
	btn.custom_minimum_size = Vector2(200, 34)
	btn.pivot_offset = Vector2(100, 17)
	btn.mouse_entered.connect(func() -> void: _set_hovered(id))
	row.add_child(btn)

	var btn_hbox := HBoxContainer.new()
	btn_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hbox.add_theme_constant_override("separation", 6)
	btn_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(btn_hbox)

	var btn_lbl := Label.new()
	btn_lbl.text = "Lv 0 | 10"
	btn_lbl.add_theme_font_size_override("font_size", 32)
	btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_hbox.add_child(btn_lbl)

	var btn_clip := TextureRect.new()
	btn_clip.texture = _clip_tex
	btn_clip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn_clip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	btn_clip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	btn_clip.custom_minimum_size = Vector2(32, 32)
	btn_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_hbox.add_child(btn_clip)

	_buttons[id] = btn
	_btn_contents[id] = {"lbl": btn_lbl, "icon": btn_clip}

func _make_btn(text: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 32)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_press)
	btn.mouse_entered.connect(func() -> void:
		btn.scale = Vector2(1.05, 1.05)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.scale = Vector2.ONE
	)
	return btn

func _set_hovered(id: String) -> void:
	_hovered_id = id
	_update_stats_panel()

func refresh(
	paperclips: int,
	vel_lv: int,
	dmg_lv: int,
	barrels: int,
	def_levels: Dictionary,
	place_costs: Dictionary = {}
) -> void:
	_state = {
		"paperclips": paperclips,
		"vel_lv": vel_lv,
		"dmg_lv": dmg_lv,
		"barrels": barrels,
		"def_levels": def_levels.duplicate(),
		"place_costs": place_costs.duplicate(),
	}

	_clips_label.text = "%d" % paperclips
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

	_update_stats_panel()

func _update_btn(id: String, lv: int, cost: int, paperclips: int) -> void:
	var btn: Button = _buttons[id]
	var content: Dictionary = _btn_contents[id]
	var btn_lbl: Label = content["lbl"]
	var btn_icon: TextureRect = content["icon"]
	var affordable := paperclips >= cost
	btn.disabled = not affordable
	btn_lbl.text = "Lv %d | %d" % [lv, cost]
	var c := Color.WHITE if affordable else Color(0.55, 0.55, 0.55, 0.8)
	btn_lbl.modulate = c
	btn_icon.modulate = c

func _update_stats_panel() -> void:
	if _state.is_empty():
		return

	var vel_lv: int = _state["vel_lv"]
	var dmg_lv: int = _state["dmg_lv"]
	var barrels: int = _state["barrels"]
	var cur_rate := 2.2 + vel_lv * 0.25
	var cur_spd := 165.0 + vel_lv * 14.0
	var cur_dmg := 12.0 + dmg_lv * 3.5

	var cur_dps := cur_dmg * cur_rate * float(barrels)

	if _hovered_id == "pencil_vel":
		_place_cost_row.visible = false
		var next_rate := 2.2 + (vel_lv + 1) * 0.25
		var next_spd := 165.0 + (vel_lv + 1) * 14.0
		var next_barrels := 1 + int(floor(float(vel_lv + 1 + dmg_lv) / 10.0))
		var next_dps := cur_dmg * next_rate * float(next_barrels)
		_stats_title.text = "PENCIL RATE & SPD"
		_stats_body.text = (
			"Level: %d -> %d\n\n" +
			"Fire Rate:\n  %.2f/s -> %.2f/s\n" +
			"Proj Speed:\n  %d -> %d px/s\n" +
			"Projectiles:\n  %d -> %d Barrel(s)\n" +
			"DPS:\n  %.1f -> %.1f\n\n" +
			"Damage: %.1f / lead"
		) % [vel_lv, vel_lv + 1, cur_rate, next_rate, int(cur_spd), int(next_spd), barrels, next_barrels, cur_dps, next_dps, cur_dmg]
		return

	if _hovered_id == "pencil_dmg":
		_place_cost_row.visible = false
		var next_dmg := 12.0 + (dmg_lv + 1) * 3.5
		var next_barrels := 1 + int(floor(float(vel_lv + dmg_lv + 1) / 10.0))
		var next_dps := next_dmg * cur_rate * float(next_barrels)
		_stats_title.text = "PENCIL DAMAGE"
		_stats_body.text = (
			"Level: %d -> %d\n\n" +
			"Damage:\n  %.1f -> %.1f / lead\n" +
			"Projectiles:\n  %d -> %d Barrel(s)\n" +
			"DPS:\n  %.1f -> %.1f\n\n" +
			"Fire Rate: %.2f/s\n" +
			"Proj Speed: %d px/s"
		) % [dmg_lv, dmg_lv + 1, cur_dmg, next_dmg, barrels, next_barrels, cur_dps, next_dps, cur_rate, int(cur_spd)]
		return

	if _hovered_id.begins_with("def_"):
		var def_type := int(_hovered_id.substr(4))
		var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
		var def_levels: Dictionary = _state["def_levels"]
		var place_costs: Dictionary = _state["place_costs"]
		var lv: int = int(def_levels.get(def_type, 0))
		var place_cost: int = int(place_costs.get(def_type, def["cost"]))

		var hp_cur := float(def["hp"]) * (1.0 + 0.18 * lv)
		var hp_nxt := float(def["hp"]) * (1.0 + 0.18 * (lv + 1))

		_stats_title.text = str(def["name"]).to_upper()
		_place_cost_row.visible = true
		_place_cost_label.text = "Level: %d -> %d   Cost: %d" % [lv, lv + 1, place_cost]

		if def_type == GameData.DefenseType.ERASER_WALL:
			hp_cur *= pow(1.20, int(floor(float(lv) / 10.0)))
			hp_nxt *= pow(1.20, int(floor(float(lv + 1) / 10.0)))
			_stats_body.text = (
				"Barrier HP:\n  %d -> %d\n\n" +
				"Role:\n  Blocks enemy lane\n  +20%% HP / 10 lv"
			) % [int(round(hp_cur)), int(round(hp_nxt))]
		elif def_type == GameData.DefenseType.GLUE_TRAP:
			var rate_cur := float(def["fire_rate"]) * (1.0 + 0.06 * lv)
			var rate_nxt := float(def["fire_rate"]) * (1.0 + 0.06 * (lv + 1))
			var dmg_cur := float(def["damage"]) * (1.0 + 0.22 * lv)
			var dmg_nxt := float(def["damage"]) * (1.0 + 0.22 * (lv + 1))
			var dps_cur := dmg_cur * rate_cur
			var dps_nxt := dmg_nxt * rate_nxt
			var slow_cur := int(round(minf(80.0, 30.0 + 5.0 * float(int(floor(float(lv) / 5.0))))))
			var slow_nxt := int(round(minf(80.0, 30.0 + 5.0 * float(int(floor(float(lv + 1) / 5.0))))))
			_stats_body.text = (
				"Durability: %d -> %d\n" +
				"Tick Dmg: %.1f -> %.1f\n" +
				"Tick Rate: %.2f -> %.2f/s\n" +
				"DPS: %.1f -> %.1f\n" +
				"Slow: %d%% -> %d%%\n\n" +
				"Role:\n  Floor trap: slows &\n  +5%% slow / 5 lv"
			) % [int(round(hp_cur)), int(round(hp_nxt)), dmg_cur, dmg_nxt, rate_cur, rate_nxt, dps_cur, dps_nxt, slow_cur, slow_nxt]
		elif def_type == GameData.DefenseType.GLUE_REPAIR:
			var rate_cur := float(def["fire_rate"]) * (1.0 + 0.06 * lv)
			var rate_nxt := float(def["fire_rate"]) * (1.0 + 0.06 * (lv + 1))
			var heal_cur := float(def["heal"]) * (1.0 + 0.22 * lv)
			var heal_nxt := float(def["heal"]) * (1.0 + 0.22 * (lv + 1))
			var hps_cur := heal_cur * rate_cur
			var hps_nxt := heal_nxt * rate_nxt
			var r_cur := 2 * (int(def["radius"]) + int(floor(float(lv) / 10.0))) + 1
			var r_nxt := 2 * (int(def["radius"]) + int(floor(float(lv + 1) / 10.0))) + 1
			var tgt_cur := 1 + int(floor(float(lv) / 10.0))
			var tgt_nxt := 1 + int(floor(float(lv + 1) / 10.0))
			_stats_body.text = (
				"Tower HP: %d -> %d\n" +
				"Heal/Tick: %.1f -> %.1f\n" +
				"Tick Rate: %.2f -> %.2f/s\n" +
				"Heal/s: %.1f -> %.1f\n" +
				"Targets: %d -> %d\n" +
				"Radius: %dx%d -> %dx%d\n\n" +
				"Role:\n  Repairs lowest-HP building\n  +1 target & radius / 10 lv"
			) % [int(round(hp_cur)), int(round(hp_nxt)), heal_cur, heal_nxt, rate_cur, rate_nxt, hps_cur, hps_nxt, tgt_cur, tgt_nxt, r_cur, r_cur, r_nxt, r_nxt]
		else:
			var rate_cur := float(def["fire_rate"]) * (1.0 + 0.06 * lv)
			var rate_nxt := float(def["fire_rate"]) * (1.0 + 0.06 * (lv + 1))
			var dmg_cur := float(def["damage"]) * (1.0 + 0.22 * lv)
			var dmg_nxt := float(def["damage"]) * (1.0 + 0.22 * (lv + 1))
			if def_type == GameData.DefenseType.NEEDLE_CANNON:
				dmg_cur *= pow(1.45, int(floor(float(lv) / 10.0)))
				dmg_nxt *= pow(1.45, int(floor(float(lv + 1) / 10.0)))
			var proj_cur := 1 + int(floor(float(lv) / 10.0)) if def_type == GameData.DefenseType.SHARPENER else 1
			var proj_nxt := 1 + int(floor(float(lv + 1) / 10.0)) if def_type == GameData.DefenseType.SHARPENER else 1
			var dps_cur := dmg_cur * rate_cur * float(proj_cur)
			var dps_nxt := dmg_nxt * rate_nxt * float(proj_nxt)
			var spd := int(def.get("proj_speed", 100))
			var extra_line := ""
			var role_text := ""
			if def_type == GameData.DefenseType.SHARPENER:
				extra_line = "\nProjectiles: %d -> %d" % [proj_cur, proj_nxt]
				role_text = "\n\nRole:\n  Rapid-fire swarmer killer\n  +1 proj every 10 levels"
			elif def_type == GameData.DefenseType.NEEDLE_CANNON:
				var pierce_cur := int(def.get("pierce", 2)) + int(floor(float(lv) / 5.0))
				var pierce_nxt := int(def.get("pierce", 2)) + int(floor(float(lv + 1) / 5.0))
				extra_line = "\nPierce: %d -> %d" % [pierce_cur, pierce_nxt]
				role_text = "\n\nRole:\n  Piercing all-rounder\n  +1 pierce / 5 lv\n  +45% dmg / 10 lv"
			elif def_type == GameData.DefenseType.HOLE_PUNCH:
				var kb_cur := int(round(float(def.get("knockback", 10.0)) + float(int(floor(float(lv) / 5.0))) * 4.0))
				var kb_nxt := int(round(float(def.get("knockback", 10.0)) + float(int(floor(float(lv + 1) / 5.0))) * 4.0))
				extra_line = "\nKnockback: %d -> %d px" % [kb_cur, kb_nxt]
				role_text = "\n\nRole:\n  Heavy tank/boss breaker\n  +knockback every 5 levels"
			_stats_body.text = (
				"Sentry HP: %d -> %d\n" +
				"Damage: %.1f -> %.1f\n" +
				"Fire Rate: %.2f -> %.2f/s\n" +
				"DPS: %.1f -> %.1f\n" +
				"Proj Speed: %d px/s%s%s"
			) % [int(round(hp_cur)), int(round(hp_nxt)), dmg_cur, dmg_nxt, rate_cur, rate_nxt, dps_cur, dps_nxt, spd, extra_line, role_text]
		return

	# Default overview
	_place_cost_row.visible = false
	_stats_title.text = "CURRENT WEAPON"
	_stats_body.text = (
		"Mechanical Pencil:\n" +
		"  Damage: %.1f / lead\n" +
		"  Fire Rate: %.2f / sec\n" +
		"  DPS: %.1f\n" +
		"  Proj Speed: %d px/s\n" +
		"  Projectiles: %d Barrel(s)\n\n" +
		"Hover any upgrade on the\n" +
		"left to preview its stats!"
	) % [cur_dmg, cur_rate, cur_dps, int(cur_spd), barrels]
