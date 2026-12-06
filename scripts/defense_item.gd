class_name DefenseItem
extends Node2D

signal fired_projectile(kind: int, pos: Vector2, vel: Vector2, damage: float, knockback: float, pierce: int)
signal repaired_target(from_pos: Vector2, to_pos: Vector2, amount: float)
signal destroyed(item: DefenseItem)

var type: int = GameData.DefenseType.RAPID
var grid_pos: Vector2i = Vector2i.ZERO
var level: int = 0
var purchase_cost: int = 0
var hp: float = 45.0
var max_hp: float = 45.0

var _fire_timer: float = 0.0
var _crank_angle: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _hit_flash: float = 0.0
var _windup_active: bool = false
var _windup_timer: float = 0.0

func _calc_max_hp(lv: int) -> float:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	var mhp := float(def["hp"]) * (1.0 + 0.18 * lv)
	if type == GameData.DefenseType.BARRIER:
		mhp *= pow(1.20, int(floor(float(lv) / 10.0)))
	return mhp

func setup(p_type: int, p_grid_pos: Vector2i, p_level: int) -> void:
	type = p_type
	grid_pos = p_grid_pos
	position = GameData.tile_to_world_center(p_grid_pos.x, p_grid_pos.y)
	level = p_level
	max_hp = _calc_max_hp(level)
	hp = max_hp
	if type == GameData.DefenseType.TRAP:
		z_index = -1

func is_floor_trap() -> bool:
	return type == GameData.DefenseType.TRAP

func apply_upgrade_level(new_level: int) -> void:
	var old_max := max_hp
	level = new_level
	max_hp = _calc_max_hp(level)
	hp = minf(max_hp, hp + (max_hp - old_max))

func get_damage() -> float:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	var dmg := float(def.get("damage", 0.0)) * (1.0 + 0.22 * level)
	if type == GameData.DefenseType.BALANCED:
		var tier := int(floor(float(level) / 10.0))
		dmg *= pow(1.45, tier)
	return dmg

func get_slow_factor() -> float:
	if type == GameData.DefenseType.TRAP:
		var slow_pct := minf(0.80, 0.30 + 0.05 * float(int(floor(float(level) / 5.0))))
		return 1.0 - slow_pct
	return 1.0

func get_fire_rate() -> float:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	return float(def.get("fire_rate", 0.0)) * (1.0 + 0.06 * level)

func get_pierce() -> int:
	if type == GameData.DefenseType.BALANCED:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return int(def.get("pierce", 2)) + int(floor(float(level) / 5.0))
	return 1

func get_knockback() -> float:
	if type == GameData.DefenseType.HEAVY:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return float(def.get("knockback", 10.0)) + float(int(floor(float(level) / 5.0))) * 4.0
	return 0.0

func get_projectile_count() -> int:
	if type == GameData.DefenseType.RAPID:
		return 1 + int(floor(float(level) / 10.0))
	return 1

func get_heal_amount() -> float:
	if type == GameData.DefenseType.REPAIR:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return float(def.get("heal", 8.0)) * (1.0 + 0.22 * level)
	return 0.0

func get_repair_radius() -> int:
	if type == GameData.DefenseType.REPAIR:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return int(def.get("radius", 1)) + int(floor(float(level) / 10.0))
	return 0

func get_repair_targets() -> int:
	if type == GameData.DefenseType.REPAIR:
		return 1 + int(floor(float(level) / 10.0))
	return 0

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)

func take_damage(amount: float) -> void:
	hp -= amount
	_hit_flash = 0.1
	if hp <= 0.0:
		hp = 0.0
		destroyed.emit(self)

func update_defense(delta: float, has_enemy_in_lane: bool) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(delta * 10.0, 0.0, 1.0))

	if type == GameData.DefenseType.BARRIER or type == GameData.DefenseType.TRAP or type == GameData.DefenseType.REPAIR:
		queue_redraw()
		return

	if has_enemy_in_lane:
		if type == GameData.DefenseType.RAPID:
			_crank_angle += delta * 18.0
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			if type == GameData.DefenseType.HEAVY and not _windup_active:
				_windup_active = true
				_windup_timer = 0.14
				_squash_scale = Vector2(0.75, 1.3)
			elif type != GameData.DefenseType.HEAVY:
				_fire_sentry()
				_fire_timer = 1.0 / maxf(0.1, get_fire_rate())
	else:
		_fire_timer = minf(_fire_timer, 0.15)
		_windup_active = false

	if _windup_active:
		_windup_timer -= delta
		if _windup_timer <= 0.0:
			_windup_active = false
			_squash_scale = Vector2(1.32, 0.76)
			_fire_sentry()
			_fire_timer = 1.0 / maxf(0.1, get_fire_rate())

	queue_redraw()

func update_repair(delta: float, grid_items: Dictionary) -> void:
	if type != GameData.DefenseType.REPAIR:
		return
	_fire_timer -= delta
	if _fire_timer > 0.0:
		return

	var r := get_repair_radius()
	var heal_amt := get_heal_amount()
	var candidates: Array[DefenseItem] = []
	for other: DefenseItem in grid_items.values():
		if other == self:
			continue
		if abs(other.grid_pos.x - grid_pos.x) <= r and abs(other.grid_pos.y - grid_pos.y) <= r:
			if other.hp < other.max_hp:
				candidates.append(other)

	if candidates.is_empty():
		_fire_timer = 0.15
		return

	candidates.sort_custom(func(a: DefenseItem, b: DefenseItem) -> bool:
		return (a.hp / a.max_hp) < (b.hp / b.max_hp)
	)

	var max_targets := mini(get_repair_targets(), candidates.size())
	for i in range(max_targets):
		var target := candidates[i]
		var actual_heal := minf(heal_amt, target.max_hp - target.hp)
		target.heal(heal_amt)
		repaired_target.emit(position + Vector2(0, -6), target.position, actual_heal)

	_squash_scale = Vector2(1.24, 0.78)
	_fire_timer = 1.0 / maxf(0.1, get_fire_rate())

func _fire_sentry() -> void:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	var spd := float(def.get("proj_speed", 100.0))
	var dmg := get_damage()
	var kb := get_knockback()
	var pierce := get_pierce()
	var proj_kind := Projectile.ProjKind.RAPID_CHIP
	match type:
		GameData.DefenseType.RAPID:
			proj_kind = Projectile.ProjKind.RAPID_CHIP
		GameData.DefenseType.BALANCED:
			proj_kind = Projectile.ProjKind.PAPER_PIN
		GameData.DefenseType.HEAVY:
			proj_kind = Projectile.ProjKind.CONFETTI_SLUG
	var count := get_projectile_count()
	var spacing := 3.0
	for i in range(count):
		var offset_y := (float(i) - float(count - 1) * 0.5) * spacing
		fired_projectile.emit(proj_kind, position + Vector2(6.0, offset_y), Vector2.RIGHT * spd, dmg, kb, pierce)

func _draw() -> void:
	if not is_floor_trap():
		draw_set_transform(Vector2(0, 5.5), 0.0, Vector2(1.25, 0.55))
		draw_circle(Vector2.ZERO, 4.8, Color(0.0, 0.0, 0.0, 0.25))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	draw_set_transform(Vector2.ZERO, 0.0, _squash_scale)
	var flash := _hit_flash > 0.0

	match type:
		GameData.DefenseType.RAPID:
			var body_c := Color.WHITE if flash else Color("#e07a5f")
			draw_rect(Rect2(-5, -5, 10, 10), body_c)
			draw_rect(Rect2(3, -2, 3, 4), Color.WHITE if flash else Color("#3d405b"))
			# Rotating crank
			var cx := cos(_crank_angle) * 3.5
			var cy := sin(_crank_angle) * 3.5
			draw_line(Vector2(-2, 0), Vector2(-2 + cx, cy), Color("#f4f1de"), 1.0)
			draw_circle(Vector2(-2 + cx, cy), 1.3, Color("#f2cc8f"))
		GameData.DefenseType.BALANCED:
			var body_c := Color.WHITE if flash else Color("#3d5a80")
			draw_rect(Rect2(-5, -4, 9, 8), body_c)
			draw_rect(Rect2(2, -1.5, 5, 3), Color.WHITE if flash else Color("#98c1d9"))
			draw_circle(Vector2(-1, 0), 1.8, Color("#e63946"))
		GameData.DefenseType.HEAVY:
			var body_c := Color.WHITE if flash else Color("#6d597a")
			draw_rect(Rect2(-6, -5.5, 11, 11), body_c)
			draw_rect(Rect2(-4, -3.5, 7, 3), Color.WHITE if flash else Color("#b56576"))
			draw_rect(Rect2(4, -2.5, 3, 5), Color.WHITE if flash else Color("#e56b6f"))
		GameData.DefenseType.BARRIER:
			var ratio := clampf(hp / max_hp, 0.0, 1.0)
			var h := lerpf(6.0, 12.0, ratio)
			var base_c := Color("#f4a261").lerp(Color("#9c6644"), 1.0 - ratio)
			var body_c := Color.WHITE if flash else base_c
			draw_rect(Rect2(-5, -h * 0.5, 10, h), body_c)
			draw_rect(Rect2(-5, -h * 0.5, 10, 2.5), Color.WHITE if flash else Color("#e76f51"))
			if ratio < 0.7:
				draw_line(Vector2(-3, -2), Vector2(2, 1), Color("#5c3a21"), 1.0)
			if ratio < 0.4:
				draw_line(Vector2(2, -3), Vector2(-2, 3), Color("#5c3a21"), 1.0)
		GameData.DefenseType.TRAP:
			var ratio := clampf(hp / max_hp, 0.0, 1.0)
			var c := Color("#90be6d")
			c.a = lerpf(0.35, 0.9, ratio)
			if flash:
				c = Color.WHITE
			draw_rect(Rect2(-6, -5, 12, 10), c)
			# Sawtooth / glue dots
			for sx in [-4, -1, 2, 4]:
				draw_rect(Rect2(sx, -2, 1.5, 1.5), Color("#f9c74f"))
				draw_rect(Rect2(sx - 1, 2, 1.5, 1.5), Color("#f9c74f"))
		GameData.DefenseType.REPAIR:
			var bottle_c := Color.WHITE if flash else Color("#f8f9fa")
			var label_c := Color.WHITE if flash else Color("#48cae4")
			var cap_c := Color.WHITE if flash else Color("#f77f00")
			# Glue bottle body + label + orange cap + nozzle
			draw_rect(Rect2(-4, -2.5, 8, 7.5), bottle_c)
			draw_rect(Rect2(-4, 0.0, 8, 2.5), label_c)
			draw_rect(Rect2(-2.5, -5.0, 5, 2.5), cap_c)
			draw_rect(Rect2(-1.0, -7.0, 2, 2.0), bottle_c)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Compact HP bar when damaged
	if hp < max_hp:
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-5, -7.5, 10, 1.5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-5, -7.5, 10 * ratio, 1.5), Color("#80ed99") if ratio > 0.4 else Color("#e63946"))
