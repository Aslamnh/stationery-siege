class_name Player
extends Node2D

signal fired_projectile(kind: int, pos: Vector2, vel: Vector2, damage: float, knockback: float, pierce: int)

var move_speed: float = 68.0
var aim_angle: float = 0.0
var velocity_level: int = 0
var damage_level: int = 0

var _fire_cooldown: float = 0.0
var _recoil: float = 0.0
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _using_mouse_aim: bool = true

var _body_sprite: AnimatedSprite2D
var _weapon_sprite: AnimatedSprite2D

func _ready() -> void:
	_body_sprite = AnimatedSprite2D.new()
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var body_frames := SpriteFrames.new()
	_add_strip_frames(body_frames, "idle", "res://assets/player/player_idle.png", 8, 8.0, true)
	_add_strip_frames(body_frames, "run", "res://assets/player/player_run.png", 8, 12.0, true)
	if body_frames.has_animation("default"):
		body_frames.remove_animation("default")
	_body_sprite.sprite_frames = body_frames
	_body_sprite.play("idle")
	add_child(_body_sprite)

	_weapon_sprite = AnimatedSprite2D.new()
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weapon_sprite.z_index = 1
	var wep_frames := SpriteFrames.new()
	_add_strip_frames(wep_frames, "idle", "res://assets/player/weapon_idle.png", 1, 1.0, false)
	_add_strip_frames(wep_frames, "shoot", "res://assets/player/weapon_shoot.png", 4, 20.0, false)
	if wep_frames.has_animation("default"):
		wep_frames.remove_animation("default")
	_weapon_sprite.sprite_frames = wep_frames
	_weapon_sprite.play("idle")
	_weapon_sprite.animation_finished.connect(func() -> void:
		if _weapon_sprite.animation == "shoot":
			_weapon_sprite.play("idle")
	)
	add_child(_weapon_sprite)

func _add_strip_frames(
	frames: SpriteFrames,
	anim_name: String,
	tex_path: String,
	count: int,
	fps: float,
	loop: bool
) -> void:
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

func reset_visuals() -> void:
	aim_angle = 0.0
	_recoil = 0.0
	if _body_sprite != null:
		_body_sprite.flip_h = false
		_body_sprite.play("idle")
	if _weapon_sprite != null:
		_weapon_sprite.rotation = 0.0
		_weapon_sprite.flip_v = false
		_weapon_sprite.position = Vector2.ZERO
		_weapon_sprite.play("idle")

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
	var is_moving := move_dir.length_squared() > 0.0
	if is_moving:
		move_dir = move_dir.normalized()
		position += move_dir * move_speed * delta
		if not _using_mouse_aim:
			aim_angle = move_dir.angle()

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

	var facing_left := cos(aim_angle) < 0.0
	_body_sprite.flip_h = facing_left
	var target_anim := "run" if is_moving else "idle"
	if _body_sprite.animation != target_anim:
		_body_sprite.play(target_anim)

	if is_moving and absf(move_dir.x) > 0.01 and (move_dir.x * cos(aim_angle)) < -0.05:
		_body_sprite.speed_scale = -1.0
	else:
		_body_sprite.speed_scale = 1.0

	var aim_dir := Vector2(cos(aim_angle), sin(aim_angle))
	_weapon_sprite.z_index = -1 if sin(aim_angle) < 0.0 else 1
	_weapon_sprite.rotation = aim_angle
	_weapon_sprite.flip_v = facing_left
	_weapon_sprite.position = -aim_dir * _recoil

func _shoot() -> void:
	_fire_cooldown = 1.0 / get_fire_rate()
	_recoil = 2.0
	_weapon_sprite.play("shoot")
	_weapon_sprite.frame = 0

	var barrels := get_barrel_count()
	var dir := Vector2(cos(aim_angle), sin(aim_angle))
	var perp := Vector2(-dir.y, dir.x)
	var spd := get_proj_speed()
	var dmg := get_damage()
	var spacing := 2.6
	for i in range(barrels):
		var offset_idx := float(i) - float(barrels - 1) * 0.5
		var spawn_pos := position + dir * 11.0 + perp * (offset_idx * spacing)
		fired_projectile.emit(Projectile.ProjKind.PENCIL_LEAD, spawn_pos, dir * spd, dmg, 0.0, 1)
