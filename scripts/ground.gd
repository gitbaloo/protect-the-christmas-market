extends Node2D
## Everything in the market that never changes: houses, streets, cobbles, stalls and
## the tree. It is drawn only once, because redrawing it every frame is by far the
## most expensive thing this game could do.

## Reaches past the screen edges, so that shaking never shows a gap.
const AREA := Rect2(-40, -40, 1360, 800)
const SNOW := Color("eef3fa")

var random := RandomNumberGenerator.new()
# Kept here because the drawing goes blank if its textures are thrown away.
var glow := _soft_disc([0.0, 1.0], [Color(1, 0.72, 0.36, 0.42), Color(1, 0.72, 0.36, 0)])
var vignette := _soft_disc([0.0, 0.62, 1.0], [Color(0, 0, 0.05, 0), Color(0, 0, 0.05, 0.05), Color(0, 0, 0.05, 0.5)])


func _draw() -> void:
	random.seed = 24  # the same town every time
	_draw_houses()
	_draw_streets()
	_draw_cobbles()
	_draw_snow_drifts()
	_draw_glow()
	var rows := Market.stall_rows()
	for i in rows.size():
		_draw_stalls(rows[i], i)
	_draw_tree(Market.CENTRE.get_center())
	# Darker towards the edges, which draws the eye to the market.
	draw_texture_rect(vignette, AREA.grow(180), false)


func _draw_houses() -> void:
	draw_rect(AREA, Color("1b2134"))
	var roofs: Array[Color] = [Color("4a5474"), Color("5b4a5c"), Color("3f5268"), Color("54506e")]
	for x in range(-40, 1320, 80):
		for y in range(-40, 760, 80):
			_draw_house(Rect2(x + 3, y + 3, 74, 74), roofs[random.randi() % roofs.size()])


func _draw_house(house: Rect2, roof: Color) -> void:
	# Seen from above: a ridge with a brighter and a darker side, both under snow.
	var lying := random.randf() < 0.5
	var half := Vector2(house.size.x, house.size.y / 2) if lying else Vector2(house.size.x / 2, house.size.y)
	draw_rect(Rect2(house.position, half), roof.lerp(SNOW, 0.38))
	draw_rect(Rect2(house.end - half, half), roof.lerp(SNOW, 0.12))
	var middle := house.get_center()
	if lying:
		draw_rect(Rect2(house.position.x, middle.y - 3, house.size.x, 6), SNOW.darkened(0.12))
	else:
		draw_rect(Rect2(middle.x - 3, house.position.y, 6, house.size.y), SNOW.darkened(0.12))
	if random.randf() < 0.45:
		var chimney := house.position + Vector2(random.randf_range(8, 24), random.randf_range(8, 24))
		draw_rect(Rect2(chimney + Vector2(3, 4), Vector2(12, 12)), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(chimney, Vector2(12, 12)), Color("6d3f38"))
		draw_rect(Rect2(chimney + Vector2(3, 3), Vector2(6, 6)), Color("1c1414"))
	if random.randf() < 0.4:
		draw_rect(Rect2(middle + Vector2(10, 12), Vector2(11, 14)), Color("ffcf6b", 0.85))  # somebody is home


func _draw_streets() -> void:
	var road := Color("2b2d36")
	var line := Color("8d8f96", 0.7)
	var width := Market.LANE_HALF * 2
	for x in Market.LANES_X:
		draw_rect(Rect2(x - Market.LANE_HALF, AREA.position.y, width, AREA.size.y), road)
		for y in range(0, 720, 40):
			draw_rect(Rect2(x - 2, y, 4, 20), line)
	for y in Market.LANES_Y:
		draw_rect(Rect2(AREA.position.x, y - Market.LANE_HALF, AREA.size.x, width), road)
		for x in range(0, 1280, 40):
			draw_rect(Rect2(x, y - 2, 20, 4), line)


func _draw_cobbles() -> void:
	draw_rect(Market.PLAZA, Color("54505a"))
	for row in 25:
		for col in 38:
			var corner := Market.PLAZA.position + Vector2(col * 20, row * 20)
			var stone := Color("6b6670").darkened(random.randf_range(0.0, 0.14))
			draw_rect(Rect2(corner + Vector2.ONE, Vector2(18, 18)), stone)


## Snow that was swept to the edges of the streets outside the market.
func _draw_snow_drifts() -> void:
	for side: float in [-Market.LANE_HALF, Market.LANE_HALF]:
		for x in Market.LANES_X:
			_draw_drift(Vector2(x + side, AREA.position.y), Vector2(x + side, Market.PLAZA.position.y - 5))
			_draw_drift(Vector2(x + side, Market.PLAZA.end.y + 5), Vector2(x + side, AREA.end.y))
		for y in Market.LANES_Y:
			_draw_drift(Vector2(AREA.position.x, y + side), Vector2(Market.PLAZA.position.x - 5, y + side))
			_draw_drift(Vector2(Market.PLAZA.end.x + 5, y + side), Vector2(AREA.end.x, y + side))


func _draw_drift(from: Vector2, to: Vector2) -> void:
	var length := from.distance_to(to)
	var along := (to - from) / length
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var phase := random.randf() * TAU
	for i in int(length / 3.0) + 1:
		var at := minf(i * 3.0, length)
		var bumps := Vector2(absf(sin(at * 0.11 + phase)), absf(sin(at * 0.083 + phase * 2.0)))
		var taper := clampf(minf(at, length - at) / 8.0, 0.1, 1.0)
		left.append(from + along * at + along.orthogonal() * (3.0 + 4.5 * bumps.x) * taper)
		right.append(from + along * at - along.orthogonal() * (3.0 + 4.5 * bumps.y) * taper)
	right.reverse()
	left.append_array(right)
	var shadow := left.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(2, 3)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	draw_colored_polygon(left, SNOW.darkened(0.1))


## Warm light from the stalls and the tree on the cobbles.
func _draw_glow() -> void:
	for row in Market.stall_rows():
		for i in int(row.size.x / 75.0):
			var x := row.position.x + (i + 0.5) * 75.0
			for y: float in [row.position.y, row.end.y]:
				if y > Market.PLAZA.position.y and y < Market.PLAZA.end.y:
					draw_texture_rect(glow, Rect2(x - 75, y - 62, 150, 124), false)
	draw_texture_rect(glow, Rect2(Market.CENTRE.get_center() - Vector2(170, 170), Vector2(340, 340)), false)


func _draw_stalls(block: Rect2, seed_index: int) -> void:
	var colors: Array[Color] = [Color("b3262e"), Color("1f7a45"), Color("c98a1b")]
	var count := int(block.size.x / 75.0)
	var width := block.size.x / count
	draw_rect(Rect2(block.position + Vector2(6, 9), block.size), Color(0, 0, 0, 0.3))
	for i in count:
		var roof := Rect2(block.position + Vector2(i * width + 4, 4), Vector2(width - 8, block.size.y - 8))
		draw_rect(roof.grow(3), Color("4a2f1d"))
		for stripe in 6:
			var w := roof.size.x / 6.0
			draw_rect(Rect2(roof.position + Vector2(stripe * w, 0), Vector2(w, roof.size.y)),
				colors[(i + seed_index) % 3] if stripe % 2 == 0 else Color("f3ead8"))
		var lower_half := Vector2(roof.size.x, roof.size.y * 0.45)
		draw_rect(Rect2(roof.end - lower_half, lower_half), Color(0, 0, 0, 0.13))
		draw_rect(Rect2(roof.position, Vector2(roof.size.x, 12)), Color("f7fbff"))
		for blob in 6:
			draw_circle(roof.position + Vector2((blob + 0.5) * roof.size.x / 6.0, 12), roof.size.x / 12.0, Color("f7fbff"))


func _draw_tree(centre: Vector2) -> void:
	draw_circle(centre, 62, Color("e9f1f7"))
	for layer in 4:
		var points := PackedVector2Array()
		var outer := 58.0 - layer * 14.0
		for i in 20:
			var r := outer if i % 2 == 0 else outer * 0.72
			points.append(centre + Vector2.from_angle(i * TAU / 20 + layer * 0.2) * r)
		draw_colored_polygon(points, Color("14532d").lightened(layer * 0.09))
	var star := PackedVector2Array()
	for i in 10:
		star.append(centre + Vector2.from_angle(i * TAU / 10 - PI / 2) * (13.0 if i % 2 == 0 else 5.5))
	draw_colored_polygon(star, Color("ffd75e"))


func _soft_disc(offsets: Array, colors: Array) -> GradientTexture2D:
	var disc := GradientTexture2D.new()
	disc.gradient = Gradient.new()
	disc.gradient.offsets = PackedFloat32Array(offsets)
	disc.gradient.colors = PackedColorArray(colors)
	disc.width = 128
	disc.height = 128
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	return disc
