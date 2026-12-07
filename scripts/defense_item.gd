class_name DefenseItem
extends Node2D

signal fired_projectile(kind: int, pos: Vector2, vel: Vector2, damage: float, knockback: float, pierce: int)
signal repaired_target(from_pos: Vector2, to_pos: Vector2, amount: float)
signal destroyed(item: DefenseItem)

var type: int = GameData.DefenseType.SHARPENER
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

var _visual_root: Node2D
var _body_sprite: Sprite2D
var _crank_sprite: Sprite2D
var _anim_sprite: AnimatedSprite2D

func _calc_max_hp(lv: int) -> float:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	var mhp := float(def["hp"]) * (1.0 + 0.18 * lv)
	if type == GameData.DefenseType.ERASER_WALL:
		mhp *= pow(1.20, int(floor(float(lv) / 10.0)))
	return mhp

func setup(p_type: int, p_grid_pos: Vector2i, p_level: int) -> void:
	type = p_type
	grid_pos = p_grid_pos
	position = GameData.tile_to_world_center(p_grid_pos.x, p_grid_pos.y)
	level = p_level
	max_hp = _calc_max_hp(level)
	hp = max_hp
	if type == GameData.DefenseType.GLUE_TRAP:
		z_index = -1
	_setup_visuals()

func _setup_visuals() -> void:
	if _visual_root != null:
		_visual_root.queue_free()
	_visual_root = Node2D.new()
	add_child(_visual_root)
	_body_sprite = null
	_crank_sprite = null
	_anim_sprite = null

	match type:
		GameData.DefenseType.SHARPENER:
			_body_sprite = Sprite2D.new()
			_body_sprite.texture = load("res://assets/objects/sharpener.png")
			_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_visual_root.add_child(_body_sprite)

			var crank_tex := load("res://assets/objects/sharpener-handle.png") as Texture2D
			if crank_tex != null:
				_crank_sprite = Sprite2D.new()
				_crank_sprite.texture = crank_tex
				_crank_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_crank_sprite.centered = false
				_crank_sprite.z_index = 0
				var pivot := _find_bottom_sprite_pivot(crank_tex)
				_crank_sprite.offset = -pivot
				_crank_sprite.position = pivot - crank_tex.get_size() * 0.5
				_visual_root.add_child(_crank_sprite)
		GameData.DefenseType.NEEDLE_CANNON:
			_setup_anim_sprite("res://assets/objects/needle-cannon.png", "res://assets/objects/needle-cannon-shoot.png", 4, 18.0)
		GameData.DefenseType.HOLE_PUNCH:
			_setup_anim_sprite("res://assets/objects/hole-punch.png", "res://assets/objects/hole-punch-shoot.png", 4, 16.0)
		GameData.DefenseType.ERASER_WALL:
			_setup_static_sprite("res://assets/objects/eraser-wall.png")
		GameData.DefenseType.GLUE_TRAP:
			_setup_static_sprite("res://assets/objects/glue-trap.png")
		GameData.DefenseType.GLUE_REPAIR:
			_setup_static_sprite("res://assets/objects/glue-repair.png")

func _setup_static_sprite(tex_path: String) -> void:
	_body_sprite = Sprite2D.new()
	_body_sprite.texture = load(tex_path)
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visual_root.add_child(_body_sprite)

func _setup_anim_sprite(idle_path: String, shoot_path: String, shoot_frames: int, shoot_fps: float) -> void:
	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames := SpriteFrames.new()
	_add_strip_frames(frames, "idle", idle_path, 1, 1.0, false)
	_add_strip_frames(frames, "shoot", shoot_path, shoot_frames, shoot_fps, false)
	if frames.has_animation("default"):
		frames.remove_animation("default")
	_anim_sprite.sprite_frames = frames
	_anim_sprite.play("idle")
	_anim_sprite.animation_finished.connect(func() -> void:
		if _anim_sprite != null and _anim_sprite.animation == "shoot":
			_anim_sprite.play("idle")
	)
	_visual_root.add_child(_anim_sprite)

func _add_strip_frames(frames: SpriteFrames, anim_name: String, tex_path: String, count: int, fps: float, loop: bool) -> void:
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	var fw := tex.get_width() / maxi(1, count)
	var fh := tex.get_height()
	for i in range(count):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * fw, 0, fw, fh)
		frames.add_frame(anim_name, atlas)

func _find_bottom_sprite_pivot(tex: Texture2D) -> Vector2:
	var img := tex.get_image()
	if img == null:
		return tex.get_size() * 0.5
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h - 1, -1, -1):
		var sum_x := 0.0
		var count := 0
		for x in range(w):
			if img.get_pixel(x, y).a > 0.0:
				sum_x += float(x)
				count += 1
		if count > 0:
			return Vector2(sum_x / float(count) + 0.5, float(y) + 0.5)
	return tex.get_size() * 0.5

func is_floor_trap() -> bool:
	return type == GameData.DefenseType.GLUE_TRAP

func apply_upgrade_level(new_level: int) -> void:
	var old_max := max_hp
	level = new_level
	max_hp = _calc_max_hp(level)
	hp = minf(max_hp, hp + (max_hp - old_max))

func get_damage() -> float:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	var dmg := float(def.get("damage", 0.0)) * (1.0 + 0.22 * level)
	if type == GameData.DefenseType.NEEDLE_CANNON:
		var tier := int(floor(float(level) / 10.0))
		dmg *= pow(1.45, tier)
	return dmg

func get_slow_factor() -> float:
	if type == GameData.DefenseType.GLUE_TRAP:
		var slow_pct := minf(0.80, 0.30 + 0.05 * float(int(floor(float(level) / 5.0))))
		return 1.0 - slow_pct
	return 1.0

func get_fire_rate() -> float:
	var def: Dictionary = GameData.DEFENSE_DEFS[type]
	return float(def.get("fire_rate", 0.0)) * (1.0 + 0.06 * level)

func get_pierce() -> int:
	if type == GameData.DefenseType.NEEDLE_CANNON:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return int(def.get("pierce", 2)) + int(floor(float(level) / 5.0))
	return 1

func get_knockback() -> float:
	if type == GameData.DefenseType.HOLE_PUNCH:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return float(def.get("knockback", 10.0)) + float(int(floor(float(level) / 5.0))) * 4.0
	return 0.0

func get_projectile_count() -> int:
	if type == GameData.DefenseType.SHARPENER:
		return 1 + int(floor(float(level) / 10.0))
	return 1

func get_heal_amount() -> float:
	if type == GameData.DefenseType.GLUE_REPAIR:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return float(def.get("heal", 8.0)) * (1.0 + 0.22 * level)
	return 0.0

func get_repair_radius() -> int:
	if type == GameData.DefenseType.GLUE_REPAIR:
		var def: Dictionary = GameData.DEFENSE_DEFS[type]
		return int(def.get("radius", 1)) + int(floor(float(level) / 10.0))
	return 0

func get_repair_targets() -> int:
	if type == GameData.DefenseType.GLUE_REPAIR:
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

func _update_visuals() -> void:
	if _visual_root == null:
		return
	_visual_root.scale = _squash_scale
	if _hit_flash > 0.0:
		_visual_root.modulate = Color(2.5, 2.5, 2.5, 1.0)
	elif type == GameData.DefenseType.GLUE_TRAP:
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		_visual_root.modulate = Color(1.0, 1.0, 1.0, lerpf(0.45, 1.0, ratio))
	elif type == GameData.DefenseType.ERASER_WALL:
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		_visual_root.modulate = Color.WHITE.lerp(Color(0.65, 0.55, 0.55, 1.0), 1.0 - ratio)
	else:
		_visual_root.modulate = Color.WHITE
	if _crank_sprite != null:
		_crank_sprite.rotation = _crank_angle

func update_defense(delta: float, has_enemy_in_lane: bool) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(delta * 10.0, 0.0, 1.0))

	if type == GameData.DefenseType.ERASER_WALL or type == GameData.DefenseType.GLUE_TRAP or type == GameData.DefenseType.GLUE_REPAIR:
		_update_visuals()
		queue_redraw()
		return

	if has_enemy_in_lane:
		if type == GameData.DefenseType.SHARPENER:
			_crank_angle += delta * 18.0
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			if type == GameData.DefenseType.HOLE_PUNCH and not _windup_active:
				_windup_active = true
				_windup_timer = 0.14
				_squash_scale = Vector2(0.85, 1.18)
			elif type != GameData.DefenseType.HOLE_PUNCH:
				_fire_sentry()
				_fire_timer = 1.0 / maxf(0.1, get_fire_rate())
	else:
		_fire_timer = minf(_fire_timer, 0.15)
		_windup_active = false

	if _windup_active:
		_windup_timer -= delta
		if _windup_timer <= 0.0:
			_windup_active = false
			_squash_scale = Vector2(1.2, 0.84)
			_fire_sentry()
			_fire_timer = 1.0 / maxf(0.1, get_fire_rate())

	_update_visuals()
	queue_redraw()

func update_repair(delta: float, grid_items: Dictionary) -> void:
	if type != GameData.DefenseType.GLUE_REPAIR:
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
		GameData.DefenseType.SHARPENER:
			proj_kind = Projectile.ProjKind.RAPID_CHIP
		GameData.DefenseType.NEEDLE_CANNON:
			proj_kind = Projectile.ProjKind.PAPER_PIN
		GameData.DefenseType.HOLE_PUNCH:
			proj_kind = Projectile.ProjKind.CONFETTI_SLUG
	var count := get_projectile_count()
	var spacing := 3.0
	for i in range(count):
		var offset_y := (float(i) - float(count - 1) * 0.5) * spacing
		fired_projectile.emit(proj_kind, position + Vector2(6.0, offset_y), Vector2.RIGHT * spd, dmg, kb, pierce)
	if _anim_sprite != null and _anim_sprite.sprite_frames != null and _anim_sprite.sprite_frames.has_animation("shoot"):
		_anim_sprite.stop()
		_anim_sprite.play("shoot")

func _draw() -> void:
	# Compact HP bar when damaged
	if hp < max_hp:
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-5, -8.5, 10, 1.5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-5, -8.5, 10 * ratio, 1.5), Color("#80ed99") if ratio > 0.4 else Color("#e63946"))
