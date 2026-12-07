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
var _lead_sprite: Sprite2D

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
	match kind:
		ProjKind.PENCIL_LEAD:
			radius = 2.5
			life = 1.8
			if _lead_sprite == null:
				_lead_sprite = Sprite2D.new()
				_lead_sprite.texture = load("res://assets/player/pencil_projectile.png")
				_lead_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_lead_sprite.offset = Vector2(-11.0, 2.0)
				add_child(_lead_sprite)
			_lead_sprite.rotation = vel.angle()
		ProjKind.RAPID_CHIP:
			radius = 2.0
			life = 1.6
			rot_speed = 12.0
		ProjKind.PAPER_PIN:
			radius = 3.0
			life = 2.2
			rot_speed = 14.0
		ProjKind.CONFETTI_SLUG:
			radius = 4.0
			life = 2.5

func _process(delta: float) -> void:
	_trail_pos = position.lerp(_trail_pos, pow(0.01, delta))
	position += vel * delta
	rot += rot_speed * delta
	life -= delta
	if life <= 0.0 or position.x > GameData.VIEWPORT_W + 12 or position.x < -12 or position.y < -12 or position.y > GameData.VIEWPORT_H + 12:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	match kind:
		ProjKind.PENCIL_LEAD:
			pass
		ProjKind.RAPID_CHIP:
			draw_set_transform(Vector2.ZERO, rot, Vector2.ONE)
			draw_rect(Rect2(-1.2, -1.2, 2.4, 2.4), Color("#ddb892"))
			draw_rect(Rect2(-0.6, -0.6, 1.2, 1.2), Color("#333533"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ProjKind.PAPER_PIN:
			var local_trail := _trail_pos - position
			if local_trail.length_squared() > 1.0:
				draw_line(Vector2.ZERO, local_trail.limit_length(8.0), Color(0.85, 0.9, 1.0, 0.45), 1.0)
			draw_set_transform(Vector2.ZERO, rot, Vector2.ONE)
			draw_line(Vector2(-2.5, 0), Vector2(2.5, 0), Color("#ced4da"), 1.0)
			draw_circle(Vector2(-2.5, 0), 1.5, Color("#e63946"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ProjKind.CONFETTI_SLUG:
			draw_circle(Vector2.ZERO, 3.2, Color("#f1faee"))
			draw_circle(Vector2.ZERO, 2.0, Color("#e63946"))
			draw_circle(Vector2.ZERO, 1.0, Color("#ffb703"))
