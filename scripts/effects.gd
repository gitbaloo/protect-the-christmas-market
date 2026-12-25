class_name Effects
extends Node2D
## Short-lived feedback in the market: floating texts and flying debris.

const TEXT_TIME := 1.2
const RISE := 45.0
const TEXT_SIZE := 24

var texts: Array[Dictionary] = []
var font := ThemeDB.fallback_font


## The text is centred on the given position, or starts there.
func float_text(at: Vector2, text: String, color: Color, centered := true) -> void:
	texts.append({"at": at, "text": text, "color": color, "centered": centered, "age": 0.0})


## Throws a handful of splinters around, mostly in the given direction.
func debris(at: Vector2, direction: Vector2) -> void:
	var burst := CPUParticles2D.new()
	burst.position = at
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 20
	burst.lifetime = 0.7
	burst.direction = direction
	burst.spread = 80.0
	burst.gravity = Vector2.ZERO
	burst.initial_velocity_min = 60.0
	burst.initial_velocity_max = 280.0
	burst.damping_min = 250.0
	burst.damping_max = 350.0
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 6.0
	burst.color = Color("d5d8dc")
	burst.finished.connect(burst.queue_free)
	add_child(burst)


func clear() -> void:
	texts.clear()
	queue_redraw()
	for burst in get_children():
		burst.queue_free()


func _process(delta: float) -> void:
	if texts.is_empty():
		return
	for text in texts:
		text.age += delta
	texts = texts.filter(func(text: Dictionary) -> bool: return text.age < TEXT_TIME)
	queue_redraw()


func _draw() -> void:
	for text in texts:
		var progress: float = text.age / TEXT_TIME
		var alpha := clampf((1.0 - progress) * 2.5, 0.0, 1.0)
		var width := font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		var at: Vector2 = text.at - Vector2(width / 2 if text.centered else 0.0, 60 + RISE * progress)  # above the hat
		draw_string_outline(font, at, text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, 8, Color(0.05, 0.05, 0.1, alpha))
		draw_string(font, at, text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color(text.color, alpha))
