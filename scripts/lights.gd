extends Node2D
## The blinking fairy lights on the stalls and the baubles in the tree. All of them
## share one small texture, which makes them cheap to redraw every frame.

const COLORS: Array[Color] = [Color("ffd75e"), Color("ff6b6b"), Color("7be495"), Color("7cc6ff")]
const BAUBLES := 14

var time := 0.0
var dot := GradientTexture2D.new()


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	dot.gradient = gradient
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	for row in Market.stall_rows():
		for i in int(row.size.x / 16.0):
			var color := Color(COLORS[i % 4], 0.6 + 0.4 * sin(time * 4.0 + i * 1.7))
			var x := row.position.x + 8 + i * 16
			_draw_dot(Vector2(x, row.position.y), 7.0, color)
			_draw_dot(Vector2(x, row.end.y), 7.0, color)
	for i in BAUBLES:
		var at := Market.CENTRE.get_center() + Vector2.from_angle(i * 2.4) * (18 + i * 2.6)
		_draw_dot(at, 9.0, Color.from_hsv(fmod(i * 0.21, 1.0), 0.65, 0.7 + 0.3 * sin(time * 3.0 + i)))


func _draw_dot(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(dot, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)
