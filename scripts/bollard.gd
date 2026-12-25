class_name Bollard
extends Node2D
## The player. Slides around, and can plant itself to take a hit at full strength.

const RADIUS := 20.0
const MAX_SPEED := 430.0
const ACCELERATION := 2600.0
const BRAKING := 5200.0  # also for turning, so that corners can be taken precisely
const SLIDING := 1600.0  # right after being hit
const SLIDE_TIME := 0.25
const PLANT_TIME := 0.15
## Being planted for no longer than this when a vehicle hits is a perfect block.
const PERFECT_TIME := 0.35
const PERFECT_REPAIR := 10.0
## It also takes this long without being planted before, so that tapping blindly is no use.
const PERFECT_REST := 0.6
const MAX_INTEGRITY := 100.0
const START := Vector2(640, 500)

var game: Game
var velocity := Vector2.ZERO
var integrity := MAX_INTEGRITY
var plant_progress := 0.0
var planted_time := 0.0
var loose_time := 0.0
var is_rested := false
var flash := 0.0
var slide_left := 0.0

var planted: bool:
	get: return plant_progress >= 1.0

## A vehicle that hits right now would be blocked perfectly.
var is_perfect: bool:
	get: return planted and is_rested and planted_time <= PERFECT_TIME


func _ready() -> void:
	position = START


func reset() -> void:
	position = START
	velocity = Vector2.ZERO
	integrity = MAX_INTEGRITY
	plant_progress = 0.0
	slide_left = 0.0
	loose_time = 0.0


func repair(amount: float) -> void:
	integrity = minf(MAX_INTEGRITY, integrity + amount)


func take_hit(damage: float, knockback: Vector2) -> void:
	integrity = maxf(0.0, integrity - damage)
	flash = 1.0
	if damage > 0.0:
		var reason := ""
		if not planted:
			reason = "Too late! " if Input.is_action_pressed("plant") else "Not planted! "
		game.effects.float_text(position + Vector2(28, 62), "%s-%d" % [reason, roundi(damage)], Color("ff6b6b"), false)
	if not planted:
		velocity = knockback
		slide_left = SLIDE_TIME
	if integrity <= 0.0:
		game.game_over("The bollard crumbled to gravel.",
			"Hold Space right before impact: a planted bollard takes hardly any damage.")


func _physics_process(delta: float) -> void:
	flash = move_toward(flash, 0.0, delta * 4.0)
	queue_redraw()
	if game.state != Game.State.PLAYING:
		return
	var was_planted := planted
	var planting := Input.is_action_pressed("plant")
	plant_progress = move_toward(plant_progress, 1.0 if planting else 0.0, delta / PLANT_TIME)
	planted_time = planted_time + delta if planted and was_planted else 0.0
	if planted and not was_planted:
		is_rested = loose_time >= PERFECT_REST
	loose_time = 0.0 if planted else loose_time + delta
	if planted and not was_planted:
		game.sfx.play("plant")
	var direction := Vector2.ZERO
	if not planting:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var is_turning := velocity.normalized().dot(direction.normalized()) < 0.9
	var rate := ACCELERATION
	if slide_left > 0.0 and not planting:
		rate = SLIDING
	elif planting or is_turning:
		rate = BRAKING
	slide_left -= delta
	velocity = velocity.move_toward(direction * MAX_SPEED, rate * delta)
	var target := Market.resolve_circle(position + velocity * delta, RADIUS)
	# Keep only the movement the walls allowed, so that sliding along one is not slowed down.
	velocity = (target - position) / delta
	position = target


func _draw() -> void:
	if planted:
		# Glows for as long as a hit would be blocked perfectly.
		draw_circle(Vector2(0, 6), 32 if is_perfect else 29, Color("7be495", 0.9) if is_perfect else Color("ffd75e", 0.35))
		for i in 6:
			draw_circle(Vector2(0, 6) + Vector2.from_angle(i * TAU / 6) * 25, 3.5, Color("3a3a3a"))
	draw_circle(Vector2(4, 12), 21, Color(0, 0, 0, 0.3))
	var sink := 5.0 * plant_progress
	var top := -24.0 + sink
	var stone := Color("aeb0b3").lerp(Color.WHITE, flash)
	# Cylinder body with red and white reflective bands.
	draw_circle(Vector2(0, 8), RADIUS, stone.darkened(0.25))
	draw_rect(Rect2(-RADIUS, top, RADIUS * 2, 8 - top), stone.darkened(0.12))
	draw_rect(Rect2(-RADIUS, top + 20, RADIUS * 2, 5), Color("d62839"))
	draw_rect(Rect2(-RADIUS, top + 25, RADIUS * 2, 4), Color.WHITE)
	draw_circle(Vector2(0, top), RADIUS, stone)
	draw_circle(Vector2(0, top), RADIUS - 4, stone.lightened(0.2))
	# Determined little face, looking where it is going.
	var look := velocity / MAX_SPEED * 3.0
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(side * 7, top + 11) + look, 3.5, Color("1c1c1c"))
		draw_line(Vector2(side * 12, top + 4) + look, Vector2(side * 3, top + 8) + look, Color("1c1c1c"), 2.5)
	# Cracks appear as integrity drops.
	var damage := 1.0 - integrity / MAX_INTEGRITY
	for i in int(damage * 7.0):
		var a := Vector2.from_angle(i * 2.1) * 4 + Vector2(0, top)
		var b := Vector2.from_angle(i * 2.1 + 0.3) * 11 + Vector2(0, top)
		var c := Vector2.from_angle(i * 2.1 - 0.1) * 18 + Vector2(0, top)
		draw_polyline(PackedVector2Array([a, b, c]), Color("4c4c4c"), 2.0)
	_draw_hat(top - 9)


func _draw_hat(y: float) -> void:
	var sway := clampf(velocity.x, -MAX_SPEED, MAX_SPEED)
	var tip := Vector2(13 - sway * 0.03, y - 27 + absf(sway) * 0.012)  # trails behind
	var cloth := PackedVector2Array([Vector2(-15, y), Vector2(-9, y - 15), tip, Vector2(15, y)])
	draw_colored_polygon(cloth, Color("c81d2b"))
	draw_circle(tip, 5.5, Color.WHITE)
	draw_rect(Rect2(-14, y - 4, 28, 8), Color.WHITE)
	draw_circle(Vector2(-14, y), 4, Color.WHITE)
	draw_circle(Vector2(14, y), 4, Color.WHITE)
