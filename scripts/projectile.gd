class_name Projectile
extends Node2D

enum ProjKind {
	PENCIL_LEAD,
	RAPID_CHIP,
	PAPER_PIN,
	CONFETTI_SLUG,
}

var kind: int = ProjKind.PENCIL_LEAD
var vel: Vector2 = Vector2.RIGHT * 120.0
var damage: float = 5.0
var knockback: float = 0.0
var pierce_left: int = 1
var hit_enemies: Array = []
var life: float = 2.0
var rot: float = 0.0
var rot_speed: float = 0.0
var radius: float = 2.5
var _trail_pos: Vector2 = Vector2.ZERO
var _sprite: Sprite2D

func setup(
	p_kind: int,
	p_pos: Vector2,
	p_vel: Vector2,
	p_damage: float,
	p_knockback: float = 0.0,
	p_pierce: int = 1
) -> void:
	kind = p_kind
	position = p_pos
	_trail_pos = p_pos
	vel = p_vel
	damage = p_damage
	knockback = p_knockback
	pierce_left = maxi(1, p_pierce)
	hit_enemies.clear()
	rot = vel.angle()
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	match kind:
		ProjKind.PENCIL_LEAD:
			radius = 2.5
			life = 1.8
			rot_speed = 0.0
			_sprite.texture = load("res://assets/player/pencil_projectile.png")
			_sprite.offset = Vector2(-11.0, 2.0)
		ProjKind.RAPID_CHIP:
			radius = 2.0
			life = 1.6
			rot_speed = 0.0
			_sprite.texture = load("res://assets/objects/sharpener-projectile.png")
			_sprite.offset = Vector2.ZERO
		ProjKind.PAPER_PIN:
			radius = 3.0
			life = 2.2
			rot_speed = 0.0
			_sprite.texture = load("res://assets/objects/needle-cannon-projectile.png")
			_sprite.offset = Vector2.ZERO
		ProjKind.CONFETTI_SLUG:
			radius = 4.0
			life = 2.5
			rot_speed = 0.0
			_sprite.texture = load("res://assets/objects/hole-punch-projectile.png")
			_sprite.offset = Vector2.ZERO
	_sprite.rotation = rot

func _process(delta: float) -> void:
	_trail_pos = position.lerp(_trail_pos, pow(0.01, delta))
	position += vel * delta
	rot += rot_speed * delta
	if _sprite != null and rot_speed != 0.0:
		_sprite.rotation = rot
	life -= delta
	if life <= 0.0 or position.x > GameData.VIEWPORT_W + 12 or position.x < -12 or position.y < -12 or position.y > GameData.VIEWPORT_H + 12:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var glow_color := Color(1.0, 0.95, 0.85, 0.18)
	var trail_color := Color(1.0, 0.95, 0.85, 0.32)
	var trail_len := 7.0
	var trail_width := 1.0

	match kind:
		ProjKind.PENCIL_LEAD:
			glow_color = Color(1.0, 0.94, 0.78, 0.18)
			trail_color = Color(1.0, 0.94, 0.78, 0.32)
			trail_len = 8.0
		ProjKind.RAPID_CHIP:
			glow_color = Color(1.0, 0.86, 0.45, 0.22)
			trail_color = Color(1.0, 0.86, 0.45, 0.35)
			trail_len = 6.0
		ProjKind.PAPER_PIN:
			glow_color = Color(0.75, 0.90, 1.0, 0.20)
			trail_color = Color(0.75, 0.90, 1.0, 0.40)
			trail_len = 9.0
		ProjKind.CONFETTI_SLUG:
			glow_color = Color(1.0, 0.92, 0.75, 0.22)
			trail_color = Color(1.0, 0.92, 0.75, 0.35)
			trail_len = 7.0
			trail_width = 1.5

	# Subtle ground shadow
	draw_circle(Vector2(0, 3.5), maxf(1.5, radius * 0.65), Color(0.0, 0.0, 0.0, 0.2))

	# Thin motion trail
	var local_trail := _trail_pos - position
	if local_trail.length_squared() > 1.0:
		draw_line(Vector2.ZERO, local_trail.limit_length(trail_len), trail_color, trail_width)

	# Soft highlight aura behind the sprite
	draw_circle(Vector2.ZERO, radius + 1.4, glow_color)
