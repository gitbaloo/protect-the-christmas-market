class_name Mug
extends Node2D
## A mug of mulled wine that somebody left on the ground. The bollard repairs itself
## by touching it, or earns points if it is already in perfect shape.

const LIFETIME := 9.0
const REACH := 36.0
const REPAIR := 25.0
const POINTS := 100

var game: Game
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
	if game.bollard.integrity < Bollard.MAX_INTEGRITY:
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
	draw_arc(Vector2(10, 1), 6, -PI / 2, PI / 2, 10, Color("8f1d24"), 4.0)
	draw_rect(Rect2(-10, -9, 20, 20), Color("b3262e"))
	draw_rect(Rect2(-10, -1, 20, 4), Color("f3ead8"))
	draw_circle(Vector2(0, -9), 10, Color("d8434b"))
	draw_circle(Vector2(0, -9), 7.5, Color("4d0f1c"))
	for i in 3:
		var rise := fmod(age * 0.7 + i / 3.0, 1.0)
		var at := Vector2(-5 + i * 5 + sin(age * 3.0 + i * 2.0) * 2.0, -14 - rise * 20)
		draw_circle(at, 2.5 + rise * 2.5, Color(1, 1, 1, 0.5 * (1.0 - rise)))
