class_name Main
extends Node2D

enum Phase {
	PREP,
	WAVE,
	GAME_OVER,
}

var phase: int = Phase.PREP
var wave: int = 1
var prep_timer: float = GameData.PREP_DURATION
var paperclips: int = GameData.INITIAL_PAPERCLIPS
var base_hp: int = GameData.INITIAL_BASE_HP
var selected_slot: int = 0

var defense_levels: Dictionary = {}
var _grid_items: Dictionary = {} # Vector2i -> DefenseItem
var _enemies: Array[Enemy] = []
var _projectiles: Array[Projectile] = []
var _spawn_queue: Array[int] = []
var _spawn_timer: float = 0.0

var _player: Player
var _particles: ParticleManager
var _shop_ui: ShopUI
var _hud_label: Label
var _start_btn: Button
var _slot_bar_label: Label
var _game_over_panel: Control
var _game_over_label: Label

func _ready() -> void:
	for dt in GameData.DEFENSE_ORDER:
		defense_levels[dt] = 0

	_particles = ParticleManager.new()
	_particles.z_index = 10
	add_child(_particles)

	_player = Player.new()
	_player.position = Vector2(28, 64)
	_player.z_index = 5
	_player.fired_projectile.connect(_on_spawn_projectile)
	add_child(_player)

	_build_ui()
	_refresh_hud()

func _build_ui() -> void:
	var canvas: Node = get_node_or_null("../../../UILayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		add_child(canvas)

	var ui_root := Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := load("res://assets/fonts/monogram-extended.ttf") as FontFile
	if font != null:
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		var theme := Theme.new()
		theme.default_font = font
		theme.default_font_size = 32
		ui_root.theme = theme
	canvas.add_child(ui_root)

	# Top HUD bar (960x640 UI resolution)
	var top_bg := ColorRect.new()
	top_bg.color = Color(0.08, 0.1, 0.14, 0.78)
	top_bg.position = Vector2(0, 0)
	top_bg.size = Vector2(960, 40)
	top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(top_bg)

	_hud_label = Label.new()
	_hud_label.position = Vector2(14, 4)
	_hud_label.add_theme_font_size_override("font_size", 32)
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_hud_label)

	_start_btn = Button.new()
	_start_btn.text = "START"
	_start_btn.position = Vector2(820, 4)
	_start_btn.size = Vector2(126, 32)
	_start_btn.add_theme_font_size_override("font_size", 32)
	_start_btn.focus_mode = Control.FOCUS_NONE
	_start_btn.pivot_offset = Vector2(63, 16)
	_start_btn.pressed.connect(_start_wave)
	_start_btn.mouse_entered.connect(func() -> void: _start_btn.scale = Vector2(1.06, 1.06))
	_start_btn.mouse_exited.connect(func() -> void: _start_btn.scale = Vector2.ONE)
	ui_root.add_child(_start_btn)

	# Bottom Slot Bar
	var bot_bg := ColorRect.new()
	bot_bg.color = Color(0.08, 0.1, 0.14, 0.78)
	bot_bg.position = Vector2(0, 604)
	bot_bg.size = Vector2(960, 36)
	bot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bot_bg)

	_slot_bar_label = Label.new()
	_slot_bar_label.position = Vector2(14, 606)
	_slot_bar_label.add_theme_font_size_override("font_size", 32)
	_slot_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_slot_bar_label)

	# Shop UI
	_shop_ui = ShopUI.new()
	_shop_ui.upgrade_requested.connect(_on_upgrade_requested)
	_shop_ui.closed.connect(_close_shop)
	ui_root.add_child(_shop_ui)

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
	_game_over_label.position = Vector2(230, 190)
	_game_over_label.size = Vector2(500, 120)
	_game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_label.add_theme_font_size_override("font_size", 48)
	_game_over_panel.add_child(_game_over_label)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART"
	restart_btn.position = Vector2(380, 340)
	restart_btn.size = Vector2(200, 52)
	restart_btn.add_theme_font_size_override("font_size", 32)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.pressed.connect(_restart_game)
	_game_over_panel.add_child(restart_btn)

func handle_game_input(event: InputEvent) -> void:
	if phase == Phase.GAME_OVER:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_5:
			selected_slot = kc - KEY_1
			_refresh_hud()
		elif kc == KEY_ESCAPE and _shop_ui.visible:
			_close_shop()
		elif kc == KEY_ENTER and phase == Phase.PREP and not _shop_ui.visible:
			_start_wave()

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			selected_slot = (selected_slot - 1 + 5) % 5
			_refresh_hud()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selected_slot = (selected_slot + 1) % 5
			_refresh_hud()

	if event.is_action_pressed("interact"):
		if _shop_ui.visible:
			_close_shop()
			return
		var mouse_tile := GameData.world_to_tile(get_global_mouse_position())
		if _player.is_in_shop_zone() and (event is InputEventKey or mouse_tile.x == GameData.BASE_COL):
			_open_shop()
		else:
			_try_place_defense(mouse_tile)

func _open_shop() -> void:
	_shop_ui.refresh(
		paperclips,
		_player.velocity_level,
		_player.damage_level,
		_player.get_barrel_count(),
		defense_levels
	)
	_shop_ui.visible = true

func _close_shop() -> void:
	_shop_ui.visible = false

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

func _try_place_defense(tile: Vector2i) -> void:
	if tile.x < GameData.BUILD_MIN_COL or tile.x > GameData.BUILD_MAX_COL:
		return
	if tile.y < 0 or tile.y >= GameData.GRID_ROWS:
		return
	if _grid_items.has(tile):
		return

	var def_type: int = GameData.DEFENSE_ORDER[selected_slot]
	var def: Dictionary = GameData.DEFENSE_DEFS[def_type]
	var cost := int(def["cost"])
	if paperclips < cost:
		return

	paperclips -= cost
	var item := DefenseItem.new()
	item.setup(def_type, tile, int(defense_levels[def_type]))
	item.fired_projectile.connect(_on_spawn_projectile)
	item.destroyed.connect(_on_defense_destroyed)
	add_child(item)
	_grid_items[tile] = item
	_particles.spawn_burst(item.position, def["color"], 6, 12.0, 32.0, 1, 0.25)
	_refresh_hud()

func _on_defense_destroyed(item: DefenseItem) -> void:
	var burst_c := Color("#f4a261") if item.type == GameData.DefenseType.BARRIER else Color("#adb5bd")
	_particles.spawn_burst(item.position, burst_c, 10, 15.0, 45.0, 2, 0.35)
	_grid_items.erase(item.grid_pos)
	item.queue_free()

func _on_spawn_projectile(kind: int, pos: Vector2, vel: Vector2, damage: float, knockback: float) -> void:
	var p := Projectile.new()
	p.setup(kind, pos, vel, damage, knockback)
	p.z_index = 4
	add_child(p)
	_projectiles.append(p)

func _start_wave() -> void:
	if phase != Phase.PREP:
		return
	phase = Phase.WAVE
	_start_btn.visible = false
	_spawn_queue.clear()

	var total_count := 5 + wave * 3
	for i in range(total_count):
		var roll := randf()
		if wave >= 3 and roll < 0.22:
			_spawn_queue.append(GameData.EnemyType.SCISSORS)
		elif wave >= 2 and roll < 0.44:
			_spawn_queue.append(GameData.EnemyType.BINDER)
		else:
			_spawn_queue.append(GameData.EnemyType.DUST_BUNNY)

	if wave % 5 == 0:
		_spawn_queue.append(GameData.EnemyType.ERASER_BOSS)

	_spawn_timer = 0.4
	_refresh_hud()

func _spawn_next_enemy() -> void:
	if _spawn_queue.is_empty():
		return
	var etype: int = _spawn_queue.pop_front()
	var lane := randi_range(0, GameData.GRID_ROWS - 1)
	var e := Enemy.new()
	e.setup(etype, lane, wave)
	e.z_index = 3
	e.died.connect(_on_enemy_died)
	e.reached_base.connect(_on_enemy_reached_base)
	add_child(e)
	_enemies.append(e)

func _on_enemy_died(enemy: Enemy) -> void:
	paperclips += enemy.reward
	var def: Dictionary = GameData.ENEMY_DEFS[enemy.type]
	_particles.spawn_burst(enemy.position, def["color"], 12, 18.0, 55.0, 2, 0.4)
	_enemies.erase(enemy)
	enemy.queue_free()
	_refresh_hud()

func _on_enemy_reached_base(enemy: Enemy, dmg: int) -> void:
	base_hp = maxi(0, base_hp - dmg)
	_particles.spawn_burst(enemy.position, Color("#e63946"), 10, 15.0, 40.0, 2, 0.35)
	_enemies.erase(enemy)
	enemy.queue_free()
	if base_hp <= 0:
		phase = Phase.GAME_OVER
		_game_over_label.text = "GAME OVER\nReached Wave %d" % wave
		_game_over_panel.visible = true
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
	_spawn_queue.clear()

	wave = 1
	prep_timer = GameData.PREP_DURATION
	paperclips = GameData.INITIAL_PAPERCLIPS
	base_hp = GameData.INITIAL_BASE_HP
	_player.velocity_level = 0
	_player.damage_level = 0
	_player.position = Vector2(28, 64)
	for dt in GameData.DEFENSE_ORDER:
		defense_levels[dt] = 0
	phase = Phase.PREP
	_game_over_panel.visible = false
	_start_btn.visible = true
	_refresh_hud()

func _process(delta: float) -> void:
	if phase == Phase.GAME_OVER or _shop_ui.visible:
		queue_redraw()
		return

	if phase == Phase.PREP:
		prep_timer -= delta
		if prep_timer <= 0.0:
			_start_wave()
		_refresh_hud()
	elif phase == Phase.WAVE:
		if not _spawn_queue.is_empty():
			_spawn_timer -= delta
			if _spawn_timer <= 0.0:
				_spawn_next_enemy()
				_spawn_timer = maxf(0.45, 1.5 - float(wave) * 0.07)
		elif _enemies.is_empty():
			wave += 1
			phase = Phase.PREP
			prep_timer = GameData.PREP_DURATION
			_start_btn.visible = true
			_refresh_hud()

	# Update defenses
	for item in _grid_items.values():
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
		var hit := false
		for e in _enemies:
			if not is_instance_valid(e):
				continue
			if e.get_hit_rect().grow(p.radius).has_point(p.position):
				e.take_damage(p.damage, p.knockback)
				_particles.spawn_burst(p.position, Color("#f1faee"), 4, 10.0, 28.0, 1, 0.2)
				hit = true
				break
		if hit:
			_projectiles.remove_at(pi)
			p.queue_free()
		pi -= 1

	queue_redraw()

func _refresh_hud() -> void:
	var phase_str := "PREP %.0fs" % ceilf(prep_timer) if phase == Phase.PREP else "WAVE %d" % wave
	var shop_hint := " [E:Shop]" if _player.is_in_shop_zone() else ""
	_hud_label.text = "HP:%d  Clips:%d  W%d  %s%s" % [base_hp, paperclips, wave, phase_str, shop_hint]

	var parts: PackedStringArray = []
	for i in range(GameData.DEFENSE_ORDER.size()):
		var dt: int = GameData.DEFENSE_ORDER[i]
		var def: Dictionary = GameData.DEFENSE_DEFS[dt]
		var prefix := ">" if i == selected_slot else ""
		parts.append("%s%d:%s(%d)" % [prefix, i + 1, def["short"], int(def["cost"])])
	_slot_bar_label.text = " ".join(parts)

func _draw() -> void:
	# Desk surface background
	draw_rect(Rect2(0, 0, GameData.VIEWPORT_W, GameData.VIEWPORT_H), Color("#d4a373"))

	# Base / Shop column (Col 0)
	draw_rect(Rect2(0, 0, GameData.TILE_SIZE, GameData.VIEWPORT_H), Color("#3d405b"))
	draw_line(Vector2(GameData.TILE_SIZE, 0), Vector2(GameData.TILE_SIZE, GameData.VIEWPORT_H), Color("#e9c46a"), 1.0)

	# Enemy entry columns (Cols 8..11)
	var spawn_x := GameData.SPAWN_MIN_COL * GameData.TILE_SIZE
	draw_rect(Rect2(spawn_x, 0, GameData.VIEWPORT_W - spawn_x, GameData.VIEWPORT_H), Color("#bc8a5f"))

	# 12x8 Grid lines
	for c in range(1, GameData.GRID_COLS):
		var x := c * GameData.TILE_SIZE
		draw_line(Vector2(x, 0), Vector2(x, GameData.VIEWPORT_H), Color(0, 0, 0, 0.1), 1.0)
	for r in range(1, GameData.GRID_ROWS):
		var y := r * GameData.TILE_SIZE
		draw_line(Vector2(0, y), Vector2(GameData.VIEWPORT_W, y), Color(0, 0, 0, 0.1), 1.0)

	# Hovered buildable tile highlight
	if phase != Phase.GAME_OVER and not _shop_ui.visible:
		var tile := GameData.world_to_tile(get_global_mouse_position())
		if tile.x >= GameData.BUILD_MIN_COL and tile.x <= GameData.BUILD_MAX_COL and tile.y >= 0 and tile.y < GameData.GRID_ROWS:
			var def_type: int = GameData.DEFENSE_ORDER[selected_slot]
			var cost := int(GameData.DEFENSE_DEFS[def_type]["cost"])
			var can_place := not _grid_items.has(tile) and paperclips >= cost
			var hl_color := Color(0.3, 0.9, 0.4, 0.28) if can_place else Color(0.95, 0.25, 0.25, 0.28)
			draw_rect(Rect2(tile.x * GameData.TILE_SIZE, tile.y * GameData.TILE_SIZE, GameData.TILE_SIZE, GameData.TILE_SIZE), hl_color)
