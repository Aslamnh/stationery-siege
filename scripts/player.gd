class_name Player
extends Node2D

signal fired_projectile(kind: int, pos: Vector2, vel: Vector2, damage: float, knockback: float, pierce: int)

var move_speed: float = 68.0
var aim_angle: float = 0.0
var velocity_level: int = 0
var damage_level: int = 0

var _fire_cooldown: float = 0.0
var _recoil: float = 0.0
var _walk_bob: float = 0.0
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _using_mouse_aim: bool = true

func get_fire_rate() -> float:
	return 2.2 + velocity_level * 0.25

func get_proj_speed() -> float:
	return 165.0 + velocity_level * 14.0

func get_damage() -> float:
	return 12.0 + damage_level * 3.5

func get_barrel_count() -> int:
	return 1 + int(floor(float(velocity_level + damage_level) / 10.0))

func is_in_shop_zone() -> bool:
	var tile := GameData.world_to_tile(position)
	return tile.x == GameData.SHOP_ZONE_COL and GameData.is_playable_row(tile.y)

func _process(delta: float) -> void:
	var move_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if move_dir.length_squared() > 0.0:
		move_dir = move_dir.normalized()
		position += move_dir * move_speed * delta
		_walk_bob += delta * 14.0
		if not _using_mouse_aim:
			aim_angle = move_dir.angle()
	else:
		_walk_bob = 0.0

	var min_x := float((GameData.BASE_END_COL + 1) * GameData.TILE_SIZE) + 4.0
	var min_y := float(GameData.PLAYABLE_MIN_ROW * GameData.TILE_SIZE) + 6.0
	var max_y := float((GameData.PLAYABLE_MAX_ROW + 1) * GameData.TILE_SIZE) - 6.0
	position.x = clampf(position.x, min_x, float(GameData.VIEWPORT_W) - 6.0)
	position.y = clampf(position.y, min_y, max_y)

	var mouse_pos := get_global_mouse_position()
	if mouse_pos.distance_squared_to(_last_mouse_pos) > 0.5:
		_using_mouse_aim = true
		_last_mouse_pos = mouse_pos
	if _using_mouse_aim:
		aim_angle = (mouse_pos - position).angle()

	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_recoil = lerpf(_recoil, 0.0, clampf(delta * 18.0, 0.0, 1.0))

	if Input.is_action_pressed("shoot") and _fire_cooldown <= 0.0:
		_shoot()

	queue_redraw()

func _shoot() -> void:
	_fire_cooldown = 1.0 / get_fire_rate()
	_recoil = 2.0
	var barrels := get_barrel_count()
	var dir := Vector2(cos(aim_angle), sin(aim_angle))
	var perp := Vector2(-dir.y, dir.x)
	var spd := get_proj_speed()
	var dmg := get_damage()
	var spacing := 2.6
	for i in range(barrels):
		var offset_idx := float(i) - float(barrels - 1) * 0.5
		var spawn_pos := position + dir * 7.0 + perp * (offset_idx * spacing)
		fired_projectile.emit(Projectile.ProjKind.PENCIL_LEAD, spawn_pos, dir * spd, dmg, 0.0, 1)

func _draw() -> void:
	# Semi-transparent elliptical shadow for depth on desk
	draw_set_transform(Vector2(0, 4.5), 0.0, Vector2(1.2, 0.55))
	draw_circle(Vector2.ZERO, 4.5, Color(0.0, 0.0, 0.0, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bob_y := sin(_walk_bob) * 0.8

	# Simple character body (desk defender)
	draw_rect(Rect2(-3.5, -2.0 + bob_y, 7.0, 6.0), Color("#2a9d8f"))
	draw_circle(Vector2(0, -3.5 + bob_y), 3.2, Color("#f4d58d"))
	# Eyes toward aim side
	var eye_x := 1.0 if cos(aim_angle) >= 0.0 else -1.0
	draw_rect(Rect2(eye_x - 0.5, -4.0 + bob_y, 1.0, 1.0), Color("#1d3557"))

	# Mechanical Pencil Pistol (rotates toward cursor)
	draw_set_transform(Vector2(0, bob_y), aim_angle, Vector2.ONE)
	var rx := -_recoil
	# Compact pistol grip & slide
	draw_rect(Rect2(1.0 + rx, 0.5, 2.0, 2.5), Color("#6c757d"))
	draw_rect(Rect2(1.0 + rx, -1.8, 4.5, 2.8), Color("#e9c46a"))
	draw_rect(Rect2(1.8 + rx, -1.2, 3.0, 0.8), Color("#f4a261"))
	# Short barrel tip
	draw_rect(Rect2(5.5 + rx, -1.0, 2.0, 1.8), Color("#adb5bd"))
	draw_rect(Rect2(7.5 + rx, -0.5, 1.0, 1.0), Color("#2b2d42"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
