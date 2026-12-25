class_name Vehicle
extends Node2D
## A ramming vehicle. Warns first, then drives straight down one lane.

enum Kind { CAR, VAN, TRUCK, BIKE }

const RUN_UP := 340.0
const WRECK_TIME := 1.4
## size, speed, damage to an unplanted bollard, damage to a planted one, points
const STATS := {
	Kind.CAR: [Vector2(62, 32), 340.0, 15.0, 0.0, 100],
	Kind.VAN: [Vector2(80, 38), 300.0, 25.0, 3.0, 150],
	Kind.TRUCK: [Vector2(124, 46), 250.0, 40.0, 6.0, 250],
	Kind.BIKE: [Vector2(46, 16), 470.0, 10.0, 0.0, 150],
}
## Same order as the shout_1 to shout_4 sounds.
const SLOGANS: Array[String] = ["JIHAD!", "DEATH TO THE INFIDELS!", "FOR THE CALIPHATE!", "NO MERCY FOR UNBELIEVERS!"]
const SLOGAN_TIME := 2.2
const COLORS := [Color("4b4f57"), Color("d8d8d4"), Color("31507a"), Color("7a3d34")]

var game: Game
var kind := Kind.CAR
var heading := Vector2.RIGHT
var entry := Vector2.ZERO
var exit_distance := 0.0  # how far past the entry it is out of sight again
var size := Vector2.ZERO
var speed := 0.0
var warning := 0.0
var wreck_timer := 0.0
var wrecked := false
var smashed_through := false
var color: Color
var slogan := 0
var font := ThemeDB.fallback_font
var age := 0.0
var total_time := 0.0  # from the first warning until it reaches the market


func setup(owner_game: Game, edge: Vector2, direction: Vector2, vehicle_kind: Kind, wave: int) -> void:
	game = owner_game
	entry = edge
	heading = direction
	exit_distance = absf(Market.PLAZA.size.dot(heading)) + RUN_UP
	kind = vehicle_kind
	size = STATS[kind][0]
	speed = STATS[kind][1] * (1.0 + (wave - 1) * 0.03)
	warning = 2.1 - wave * 0.06
	color = COLORS.pick_random()
	slogan = randi() % SLOGANS.size()
	position = entry - heading * RUN_UP
	total_time = warning + (RUN_UP - size.x / 2) / speed
	rotation = heading.angle()


func _physics_process(delta: float) -> void:
	age += delta
	queue_redraw()
	if wrecked:
		wreck_timer -= delta
		modulate.a = clampf(wreck_timer / 0.5, 0.0, 1.0)
		if wreck_timer <= 0.0:
			queue_free()
		return
	if warning > 0.0:
		warning -= delta
		return
	position += heading * speed * delta
	_check_bollard()
	if not wrecked:
		_check_traffic()
	if wrecked:
		return
	for visitor: Visitor in game.visitors.get_children():
		if not visitor.is_hurt and overlaps(visitor.position, Visitor.RADIUS):
			visitor.get_hit(heading)
	if (position - entry).dot(heading) > exit_distance:
		queue_free()


## The area the vehicle covers the given number of seconds from now if nothing stops it.
func bounds_at(seconds: float) -> Rect2:
	var extent := size if heading.y == 0.0 else Vector2(size.y, size.x)
	var driven := maxf(0.0, seconds - maxf(0.0, warning)) * speed
	return Rect2(position + heading * driven - extent / 2, extent)


func overlaps(point: Vector2, radius: float) -> bool:
	var local := (point - position).rotated(-rotation)
	var nearest := local.clamp(-size / 2, size / 2)
	return local.distance_to(nearest) < radius


func _check_bollard() -> void:
	var bollard := game.bollard
	if game.state != Game.State.PLAYING or not overlaps(bollard.position, Bollard.RADIUS):
		return
	var planted := bollard.planted
	var perfect := bollard.is_perfect and not smashed_through
	if smashed_through and not planted:
		return  # a loose bollard is only run over once
	if not perfect:
		game.streak = 0
	# Half planted is better than nothing.
	var damage := lerpf(STATS[kind][2], STATS[kind][3], bollard.plant_progress)
	if perfect:
		damage = 0.0
	var knockback := heading * speed * 1.5
	if kind == Kind.TRUCK and not planted:
		# Too heavy for a loose bollard: it slows down but keeps going.
		smashed_through = true
		speed *= 0.6
		game.shake = 9.0
		game.sfx.play("crash")
	else:
		_wreck(planted, bollard.position, perfect)
		if perfect:
			bollard.repair(Bollard.PERFECT_REPAIR)
	game.effects.debris(bollard.position - heading * Bollard.RADIUS, -heading)
	# This comes last because it can end the game, and the points above must still count.
	bollard.take_hit(damage, knockback)


## Routes are planned so that vehicles miss each other, but a wreck or a slowed down
## truck can still be in the way. Driving into it wrecks both.
func _check_traffic() -> void:
	for other: Vehicle in game.vehicles.get_children():
		if other == self or other.warning > 0.0:
			continue
		var contact := bounds_at(0.0).intersection(other.bounds_at(0.0))
		if contact.has_area() and contact.intersects(Market.SCREEN):
			game.effects.debris(contact.get_center(), -heading)
			_wreck(false, position)
			if not other.wrecked:
				other._wreck(false, other.position)
			return


func _wreck(by_planted_bollard: bool, points_at: Vector2, perfect := false) -> void:
	wrecked = true
	wreck_timer = WRECK_TIME
	game.on_vehicle_stopped(STATS[kind][4], by_planted_bollard, points_at, perfect)


func _draw() -> void:
	if not wrecked and position.distance_to(entry) > 1.0 and (position - entry).dot(heading) < 0.0:
		_draw_warning()
		if age < SLOGAN_TIME:
			_draw_slogan()
	var half := size / 2
	var front := half.x - (10.0 if wrecked else 0.0)
	draw_rect(Rect2(-half + Vector2(3, 5), size), Color(0, 0, 0, 0.3))
	if kind == Kind.BIKE:
		draw_rect(Rect2(-half.x, -3, half.x + front, 6), Color("151515"))
		draw_rect(Rect2(-12, -6, 24, 12), color)
		draw_line(Vector2(11, -10), Vector2(11, 10), Color("8d8f96"), 3.0)
	else:
		for x: float in [-half.x * 0.65, half.x * 0.6]:
			draw_rect(Rect2(x - 7, -half.y - 3, 14, size.y + 6), Color("151515"))
		draw_rect(Rect2(-half.x, -half.y, half.x + front, size.y), color)
	var glass := Color("10151c")
	match kind:
		Kind.CAR:
			draw_rect(Rect2(-18, -half.y + 4, 34, size.y - 8), glass)
			draw_rect(Rect2(-11, -half.y + 4, 18, size.y - 8), color.lightened(0.12))
		Kind.VAN:
			draw_rect(Rect2(half.x - 26, -half.y + 4, 11, size.y - 8), glass)
		Kind.TRUCK:
			draw_rect(Rect2(-half.x, -half.y, size.x - 36, size.y), color.lightened(0.25))
			draw_rect(Rect2(half.x - 37, -half.y, 3, size.y), Color("151515"))
			draw_rect(Rect2(half.x - 18, -half.y + 4, 9, size.y - 8), glass)
	var seat := Vector2(-4, 0) if kind == Kind.BIKE else Vector2(minf(half.x - 22, 12), -half.y - 4)
	draw_set_transform(seat, 0.0, Vector2.ONE * 1.5)
	_draw_terrorist()
	draw_set_transform(Vector2.ZERO)
	if wrecked:
		for i in 5:
			var t := fmod(age * 0.9 + i * 0.2, 1.0)
			var at := Vector2(front + sin(i * 5.0) * 8 - t * 18, cos(i * 3.0) * 14)
			draw_circle(at, 6 + t * 16, Color(0.75, 0.75, 0.78, 0.5 * (1.0 - t)))
	else:
		for side: float in [-1.0, 1.0]:
			var lamp := Vector2(front, side * (half.y - 7))
			draw_circle(lamp, 4, Color("fff3b0"))
			draw_colored_polygon(PackedVector2Array([lamp, lamp + Vector2(80, -16), lamp + Vector2(80, 16)]),
				Color(1, 0.95, 0.7, 0.16))


## A masked man leans out of the side window and waves a black flag.
func _draw_terrorist() -> void:
	draw_circle(Vector2(0, 2), 7, Color("2b2f26"))  # shoulders
	draw_circle(Vector2(1, -2), 6.5, Color("0c0c0e"))  # balaclava
	draw_rect(Rect2(Vector2(3, -6), Vector2(3, 8)), Color("d9a77f"))  # eye slit, facing forward
	for eye: float in [-4.5, -0.5]:
		draw_circle(Vector2(5, eye), 1.1, Color.BLACK)
	if wrecked:
		return
	var hand := Vector2(-6, -4)
	var top := hand + Vector2(-5, -24)
	draw_line(hand, top, Color("8a6b45"), 2.5)
	var cloth := PackedVector2Array()
	for edge: float in [0.0, 17.0]:
		for i in 6:
			var step := i if edge == 0.0 else 5 - i
			cloth.append(top + Vector2(-step * 6, edge + sin(age * 14.0 - step) * step * 0.6))
	draw_colored_polygon(cloth, Color("08080a"))
	cloth.append(cloth[0])
	draw_polyline(cloth, Color(1, 1, 1, 0.75), 1.2)
	# A made-up emblem: two crossed sabres.
	var middle := top + Vector2(-15, 8.5 + sin(age * 14.0 - 2.5) * 1.5)
	for side: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([
			middle + Vector2(-side * 8, 5), middle + Vector2(side * 2, 1), middle + Vector2(side * 8, -6),
		]), Color.WHITE, 1.8)
		draw_line(middle + Vector2(-side * 7, 1.5), middle + Vector2(-side * 4, 6.5), Color.WHITE, 1.5)


## What the attackers shout, in a speech bubble next to their arrows.
func _draw_slogan() -> void:
	var text := SLOGANS[slogan]
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
	var at := entry - heading * 70
	var beside := Vector2(0, -76) if heading.y == 0.0 else Vector2(62 + width / 2, 0)
	var box := Rect2(at + beside - Vector2(width / 2, 14), Vector2(width, 28))
	box.position = box.position.clamp(Vector2(6, 50), Market.SCREEN.end - box.size - Vector2(6, 6))
	var tail := Vector2(clampf(at.x, box.position.x + 14, box.end.x - 14), box.end.y)
	var tip := tail + Vector2(0, 12)
	if heading.y != 0.0:
		tail = Vector2(box.position.x, box.get_center().y)
		tip = tail - Vector2(12, 0)
	var across := (tip - tail).orthogonal().normalized() * 6
	# The node is rotated and moves, but the bubble must not.
	draw_set_transform_matrix(transform.affine_inverse())
	draw_colored_polygon(PackedVector2Array([tail + across, tip, tail - across]), Color("0c0c0e"))
	draw_rect(box, Color("0c0c0e"))
	draw_rect(box, Color("ff4d4d"), false, 2.0)
	draw_string(font, box.position + Vector2(10, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The arrows light up one after the other, and blink once the vehicle is about to arrive.
func _draw_warning() -> void:
	var lit := 1.0 + 3.0 * age / total_time
	# Trucks differ in size as well as colour, for players who cannot tell red from orange.
	var is_truck := kind == Kind.TRUCK
	var tint := Color("ff2e2e") if is_truck else Color("ff9f1c")
	var half := 36.0 if is_truck else 22.0
	if kind == Kind.BIKE:
		tint = Color("fff04d")
		half = 13.0
	# The node is rotated, so +x is the driving direction.
	var tip := (entry - position).dot(heading) - 20.0
	for i in 3:
		var x := tip - i * (24.0 if is_truck else 20.0)
		var alpha := 0.25
		if lit >= 3.0:
			alpha = 0.75 + 0.25 * sin(age * 24.0)
		elif 3 - i <= int(lit):
			alpha = 1.0
		draw_polyline(PackedVector2Array([Vector2(x - half * 0.8, -half), Vector2(x, 0), Vector2(x - half * 0.8, half)]),
			Color(tint, alpha), 13.0 if is_truck else 8.0)
