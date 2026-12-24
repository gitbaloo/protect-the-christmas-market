class_name Visitor
extends Node2D
## A market guest who strolls between stalls and tries to dodge oncoming vehicles.

const RADIUS := 8.0
const HURT_TIME := 2.5

var game: Game
var cell := Vector2i.ONE
var target := Vector2.ZERO
var pace := randf_range(22.0, 42.0)
var alertness := randf_range(35.0, 135.0)
var pause := 0.0
var is_hurt := false
var hurt_timer := HURT_TIME
var slide := Vector2.ZERO
var coat := Color.from_hsv(randf(), randf_range(0.3, 0.7), randf_range(0.45, 0.85))
var hat := Color.from_hsv(randf(), 0.6, 0.8)
var skin: Color = [Color("f2cfb3"), Color("d9a77f"), Color("a56f49"), Color("6b4530")].pick_random()
var phase := randf() * TAU


func _ready() -> void:
	cell = Market.random_cell()
	position = Market.node_position(cell) + _jitter()
	_next_target()


func _jitter() -> Vector2:
	return Vector2(randf_range(-22, 22), randf_range(-22, 22))


func _next_target() -> void:
	cell = Market.random_neighbour(cell)
	target = Market.node_position(cell) + _jitter()


func get_hit(direction: Vector2) -> void:
	is_hurt = true
	slide = direction * 140.0
	scale = Vector2.ONE
	queue_redraw()
	game.on_visitor_hurt()


func _physics_process(delta: float) -> void:
	if is_hurt:
		position = Market.resolve_circle(position + slide * delta, RADIUS)
		slide = slide.move_toward(Vector2.ZERO, 300.0 * delta)
		hurt_timer -= delta
		modulate.a = clampf(hurt_timer, 0.0, 1.0)
		if hurt_timer <= 0.0:
			queue_free()
		return
	var dodge := _dodge_direction()
	if dodge != Vector2.ZERO:
		position += dodge * 95.0 * delta
		phase += delta * 20.0
	elif pause > 0.0:
		pause -= delta
	else:
		position = position.move_toward(target, pace * delta)
		phase += delta * 8.0
		if position.distance_to(target) < 2.0:
			_next_target()
			if randf() < 0.4:
				pause = randf_range(0.5, 3.0)
	_step_around_bollard(delta)
	position = Market.resolve_circle(position, RADIUS)
	scale.y = 1.0 + 0.1 * absf(sin(phase))  # a bouncy walk without having to redraw


func _step_around_bollard(delta: float) -> void:
	var centre := game.bollard.position
	var reach := RADIUS + Bollard.RADIUS
	if position.distance_to(centre) >= reach:
		return
	var away := centre.direction_to(position) if position != centre else Vector2.RIGHT
	var sideways := away.orthogonal()
	if sideways.dot(target - position) < 0.0:
		sideways = -sideways
	position = centre + away * reach + sideways * pace * delta
	if target.distance_to(centre) < reach:
		_next_target()


func _dodge_direction() -> Vector2:
	for vehicle: Vehicle in game.vehicles.get_children():
		if vehicle.wrecked or vehicle.warning > 0.0:
			continue
		var offset := position - vehicle.position
		var ahead := offset.dot(vehicle.heading) - vehicle.size.x / 2
		var side := vehicle.heading.orthogonal()
		var lateral := offset.dot(side)
		if ahead > -vehicle.size.x and ahead < alertness and absf(lateral) < vehicle.size.y / 2 + 14:
			return side * (1.0 if lateral >= 0.0 else -1.0)
	return Vector2.ZERO


func _draw() -> void:
	if is_hurt:
		draw_rect(Rect2(-11, -5, 15, 10), coat.darkened(0.2))
		draw_circle(Vector2(8, 0), 5, skin)
		draw_rect(Rect2(-2, -23, 4, 12), Color("ff4d4d"))
		draw_rect(Rect2(-6, -19, 12, 4), Color("ff4d4d"))
		return
	draw_circle(Vector2(1, 4), 8, Color(0, 0, 0, 0.25))
	draw_circle(Vector2(0, 1), 8, coat)
	draw_circle(Vector2(0, -5), 5.5, skin)
	draw_circle(Vector2(0, -8), 4.5, hat)
	draw_circle(Vector2(0, -13), 2, Color.WHITE)
