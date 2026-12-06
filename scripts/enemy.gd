class_name Enemy
extends Node2D

signal died(enemy: Enemy)
signal reached_base(enemy: Enemy, base_damage: int)
signal damaged(world_pos: Vector2, amount: float)

var type: int = GameData.EnemyType.DUST_BUNNY
var hp: float = 14.0
var max_hp: float = 14.0
var base_speed: float = 20.0
var dps: float = 8.0
var barrier_mult: float = 1.0
var base_damage: int = 10
var reward: int = 3
var score_reward: int = 10
var knockback_resist: float = 0.0
var slow_resist: float = 0.0
var trait_type: int = GameData.EnemyTrait.NONE
var lane_start: int = 0
var lane_count: int = 1
var body_size: Vector2 = Vector2(8, 8)

var _slow_timer: float = 0.0
var _slow_factor: float = 1.0
var _hit_flash: float = 0.0
var _hit_scale: Vector2 = Vector2.ONE
var _anim_time: float = 0.0
var _trap_tick: float = 0.0

func setup(p_type: int, p_lane: int, wave_num: int, p_difficulty: int = GameData.Difficulty.NORMAL) -> void:
	type = p_type
	var def: Dictionary = GameData.ENEMY_DEFS[type]
	lane_count = int(def["lanes"])
	lane_start = clampi(p_lane, GameData.PLAYABLE_MIN_ROW, GameData.PLAYABLE_MAX_ROW - lane_count + 1)

	# Scale enemy HP and DMG every 5 waves (wave 5, 10, 15, ...)
	var diff_def: Dictionary = GameData.DIFFICULTY_DEFS.get(p_difficulty, GameData.DIFFICULTY_DEFS[GameData.Difficulty.NORMAL])
	var tier := int(floor(float(wave_num) / 5.0))
	var hp_scale := pow(float(diff_def["hp_exp"]), tier)
	var dmg_scale := pow(float(diff_def["dmg_exp"]), tier)
	max_hp = float(def["hp"]) * hp_scale
	hp = max_hp
	base_speed = float(def["speed"])
	knockback_resist = 0.0

	if p_difficulty == GameData.Difficulty.HARD:
		match type:
			GameData.EnemyType.DUST_BUNNY:
				base_speed *= 1.0 + 0.05 * float(tier)
			GameData.EnemyType.SCISSORS:
				base_speed *= 1.12 + 0.14 * float(tier)
			GameData.EnemyType.BINDER:
				knockback_resist = clampf(0.25 + 0.15 * float(tier), 0.0, 0.90)
			GameData.EnemyType.ERASER_BOSS:
				base_speed *= 1.0 + 0.06 * float(tier)
				knockback_resist = clampf(0.50 + 0.15 * float(tier), 0.0, 0.95)

	dps = float(def["dps"]) * dmg_scale
	barrier_mult = float(def["barrier_mult"])
	base_damage = int(round(float(def["base_damage"]) * dmg_scale))
	reward = int(def["reward"]) + int(floor(float(wave_num - 1) / 3.0))
	score_reward = int(round(float(def.get("score", 10)) * (1.0 + 0.1 * float(tier))))
	body_size = def["size"]

	slow_resist = 0.0
	trait_type = GameData.EnemyTrait.NONE
	if p_difficulty == GameData.Difficulty.HARD and randf() < 0.15:
		var pool := [
			GameData.EnemyTrait.EMPOWERED,
			GameData.EnemyTrait.ARMORED,
			GameData.EnemyTrait.SWIFT,
			GameData.EnemyTrait.VOLATILE,
		]
		trait_type = pool[randi() % pool.size()]
		match trait_type:
			GameData.EnemyTrait.EMPOWERED:
				dps *= 1.5
				base_damage = int(round(float(base_damage) * 1.5))
				base_speed *= 1.15
			GameData.EnemyTrait.ARMORED:
				max_hp *= 1.6
				hp = max_hp
				knockback_resist = clampf(knockback_resist + 0.35, 0.0, 0.95)
			GameData.EnemyTrait.SWIFT:
				base_speed *= 1.45
				slow_resist = 0.5
		reward = maxi(reward + 1, int(round(float(reward) * 1.25)))
		score_reward = int(round(float(score_reward) * 1.5))

	var center_y := (float(lane_start) + float(lane_count) * 0.5) * GameData.TILE_SIZE
	position = Vector2(float(GameData.VIEWPORT_W) + 10.0, center_y)

func occupies_lane(lane: int) -> bool:
	return lane >= lane_start and lane < lane_start + lane_count

func get_hit_rect() -> Rect2:
	return Rect2(position - body_size * 0.5, body_size)

func apply_slow(factor: float, duration: float) -> void:
	var actual_slow_pct := (1.0 - factor) * (1.0 - slow_resist)
	_slow_factor = minf(_slow_factor, 1.0 - actual_slow_pct)
	_slow_timer = maxf(_slow_timer, duration)

func take_damage(amount: float, knockback: float = 0.0) -> void:
	hp -= amount
	_hit_flash = 0.1
	_hit_scale = Vector2(1.24, 0.8)
	damaged.emit(position, amount)
	var effective_kb := knockback * (1.0 - knockback_resist)
	if effective_kb > 0.0:
		position.x = minf(position.x + effective_kb, float(GameData.VIEWPORT_W) + 8.0)
	if hp <= 0.0:
		hp = 0.0
		died.emit(self)

func update_enemy(delta: float, blocking_defenses: Array, floor_traps: Array) -> void:
	_anim_time += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_hit_scale = _hit_scale.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))

	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_factor = 1.0

	# Floor trap interactions (slow + periodic damage)
	if not floor_traps.is_empty():
		var trap: DefenseItem = floor_traps[0]
		apply_slow(trap.get_slow_factor(), 0.25)
		_trap_tick -= delta
		if _trap_tick <= 0.0:
			_trap_tick = 1.0 / maxf(0.5, trap.get_fire_rate())
			take_damage(trap.get_damage(), 0.0)
			trap.take_damage(4.0)
			if hp <= 0.0:
				return

	# Blocked by defense item -> stop and attack
	if not blocking_defenses.is_empty():
		var target: DefenseItem = blocking_defenses[0]
		var mult := barrier_mult if target.type == GameData.DefenseType.BARRIER else 1.0
		target.take_damage(dps * mult * delta)
	else:
		var spd := base_speed * _slow_factor
		position.x -= spd * delta
		if position.x <= float((GameData.BASE_END_COL + 1) * GameData.TILE_SIZE):
			reached_base.emit(self, base_damage)
			return

	queue_redraw()

func _draw() -> void:
	# Semi-transparent elliptical shadow
	var shadow_y := body_size.y * 0.48
	draw_set_transform(Vector2(0, shadow_y), 0.0, Vector2(1.2, 0.5))
	draw_circle(Vector2.ZERO, body_size.x * 0.45, Color(0.0, 0.0, 0.0, 0.28))

	# Hard Mode Elite Aura ring
	if trait_type != GameData.EnemyTrait.NONE:
		var aura_c: Color = GameData.TRAIT_COLORS.get(trait_type, Color.WHITE)
		var pulse := 1.0 + sin(_anim_time * 7.0) * 0.12
		var r := maxf(body_size.x, body_size.y) * 0.58 * pulse
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(Vector2.ZERO, r, Color(aura_c.r, aura_c.g, aura_c.b, 0.22))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, Color(aura_c.r, aura_c.g, aura_c.b, 0.85), 1.0)

	draw_set_transform(Vector2.ZERO, 0.0, _hit_scale)

	var flash := _hit_flash > 0.0

	match type:
		GameData.EnemyType.DUST_BUNNY:
			var c := Color.WHITE if flash else Color("#d8d2c5")
			var c2 := Color.WHITE if flash else Color("#b5ada0")
			draw_circle(Vector2(-1.5, 0.5), 3.0, c2)
			draw_circle(Vector2(1.5, 0.5), 2.8, c)
			draw_circle(Vector2(0, -1.5), 3.0, c)
			draw_rect(Rect2(-2.0, -1.0, 1.0, 1.0), Color("#2b2d42"))
		GameData.EnemyType.BINDER:
			var c := Color.WHITE if flash else Color("#457b9d")
			draw_rect(Rect2(-6, -6.5, 12, 13), c)
			draw_rect(Rect2(-4, -5.5, 8, 11), Color.WHITE if flash else Color("#1d3557"))
			# Silver binder clip on top
			draw_rect(Rect2(-3, -8, 6, 2.5), Color.WHITE if flash else Color("#ced4da"))
		GameData.EnemyType.SCISSORS:
			var open := absf(sin(_anim_time * 7.5)) * 0.45
			var blade_c := Color.WHITE if flash else Color("#ced4da")
			var handle_c := Color.WHITE if flash else Color("#e63946")
			# Top blade
			draw_set_transform(Vector2(2, 0), open, _hit_scale)
			draw_line(Vector2(0, 0), Vector2(-7, -1), blade_c, 1.8)
			draw_set_transform(Vector2(2, 0), -open, _hit_scale)
			draw_line(Vector2(0, 0), Vector2(-7, 1), blade_c, 1.8)
			draw_set_transform(Vector2.ZERO, 0.0, _hit_scale)
			draw_circle(Vector2(3.5, -2.2), 2.0, handle_c)
			draw_circle(Vector2(3.5, 2.2), 2.0, handle_c)
		GameData.EnemyType.ERASER_BOSS:
			var wood_c := Color.WHITE if flash else Color("#bc6c25")
			var felt_c := Color.WHITE if flash else Color("#4a4e69")
			draw_rect(Rect2(-11, -14, 22, 28), wood_c)
			draw_rect(Rect2(-11, -14, 6, 28), felt_c)
			draw_rect(Rect2(-3, -10, 11, 20), Color.WHITE if flash else Color("#dda15e"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# HP bar when damaged or Boss
	if hp < max_hp or type == GameData.EnemyType.ERASER_BOSS:
		var bw := body_size.x + 2.0
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, -body_size.y * 0.5 - 3.5, bw, 1.5), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(-bw * 0.5, -body_size.y * 0.5 - 3.5, bw * ratio, 1.5), Color("#e63946"))
