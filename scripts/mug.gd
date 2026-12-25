class_name Mug
extends Node2D
## Something good left on the ground: a mug of mulled wine, which repairs the bollard
## or earns points if there is nothing to repair, or a gingerbread heart, which brings
## hurt visitors back on their feet.

const LIFETIME := 9.0
const REACH := 36.0
const REPAIR := 25.0
const POINTS := 100
const VISITORS_HEALED := 2

var game: Game
var is_heart := false
var time_left := LIFETIME


func _physics_process(delta: float) -> void:
	time_left -= delta
	visible = time_left > 2.5 or fmod(time_left, 0.3) > 0.12  # blinks before it is gone
	queue_redraw()
	if time_left <= 0.0:
		queue_free()
	elif game.state == Game.State.PLAYING and position.distance_to(game.bollard.position) < REACH:
		_drink()


func _drink() -> void:
	if is_heart and game.hurt > 0:
		var healed := mini(game.hurt, VISITORS_HEALED)
		game.hurt -= healed
		game.effects.float_text(position, "%d back on their feet!" % healed, Color("7be495"))
	elif not is_heart and game.bollard.integrity < Bollard.MAX_INTEGRITY:
		game.bollard.repair(REPAIR)
		game.effects.float_text(position, "Repaired!", Color("7be495"))
	else:
		game.score += POINTS
		game.effects.float_text(position, "+%d" % POINTS, Color("ffd75e"))
	game.sfx.play("drink")
	queue_free()


func _draw() -> void:
	var age := LIFETIME - time_left
	draw_circle(Vector2.ZERO, 24 + 3 * sin(age * 5.0), Color(1.0, 0.85, 0.4, 0.28))
	if is_heart:
		_draw_heart()
		return
	draw_arc(Vector2(10, 1), 6, -PI / 2, PI / 2, 10, Color("8f1d24"), 4.0)
	draw_rect(Rect2(-10, -9, 20, 20), Color("b3262e"))
	draw_rect(Rect2(-10, -1, 20, 4), Color("f3ead8"))
	draw_circle(Vector2(0, -9), 10, Color("d8434b"))
	draw_circle(Vector2(0, -9), 7.5, Color("4d0f1c"))
	for i in 3:
		var rise := fmod(age * 0.7 + i / 3.0, 1.0)
		var at := Vector2(-5 + i * 5 + sin(age * 3.0 + i * 2.0) * 2.0, -14 - rise * 20)
		draw_circle(at, 2.5 + rise * 2.5, Color(1, 1, 1, 0.5 * (1.0 - rise)))


func _draw_heart() -> void:
	for layer: Array in [[1.0, Color("f3ead8")], [0.84, Color("9a5a2c")]]:
		var outline := PackedVector2Array()
		for i in 24:
			var t := i * TAU / 24
			outline.append(Vector2(pow(sin(t), 3) * 16, -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * layer[0])
		draw_colored_polygon(outline, layer[1])
	draw_rect(Rect2(-2.5, -9, 5, 15), Color.WHITE)
	draw_rect(Rect2(-7.5, -4, 15, 5), Color.WHITE)
