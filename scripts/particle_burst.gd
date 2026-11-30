class_name ParticleManager
extends Node2D

# Lightweight procedural 1x1 and 2x2 pixel particle system
var _particles: Array[Dictionary] = []

func spawn_burst(
	pos: Vector2,
	color: Color,
	count: int,
	speed_min: float = 15.0,
	speed_max: float = 50.0,
	size_px: int = 1,
	lifetime: float = 0.35
) -> void:
	for i in range(count):
		var angle := randf() * TAU
		var speed := randf_range(speed_min, speed_max)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"color": color,
			"size": size_px,
			"life": lifetime * randf_range(0.7, 1.15),
			"max_life": lifetime,
		})

func _process(delta: float) -> void:
	if _particles.is_empty():
		return
	var i := _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p["life"] -= delta
		if p["life"] <= 0.0:
			_particles.remove_at(i)
		else:
			p["pos"] += p["vel"] * delta
			p["vel"] *= pow(0.08, delta)
		i -= 1
	queue_redraw()

func _draw() -> void:
	for p in _particles:
		var alpha := clampf(p["life"] / p["max_life"], 0.0, 1.0)
		var c: Color = p["color"]
		c.a = alpha
		var s: int = p["size"]
		var pos: Vector2 = p["pos"].round()
		draw_rect(Rect2(pos.x - s * 0.5, pos.y - s * 0.5, s, s), c)
