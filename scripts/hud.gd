extends Control
## Score bar and overlay screens.

const GOLD := Color("ffd75e")

var game: Game
var font := ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	if game.state != Game.State.TITLE:
		_draw_status()
	match game.state:
		Game.State.TITLE:
			_draw_title()
		Game.State.PLAYING:
			if game.paused:
				_dim()
				_centered("Paused", 350, 56, GOLD)
				_centered("Press Esc, P or Enter to continue", 400, 22, Color.WHITE)
				_draw_key_hints()
			elif game.break_timer > 0.0:
				_draw_break()
		Game.State.WON:
			_dim()
			_centered("Merry Christmas!", 240, 64, GOLD)
			_centered("It is Christmas Eve, and the market is safe. The terrorists have been beaten.", 295, 24, Color.WHITE)
			var best := "New record!" if game.is_record else "Best %d" % game.best
			_centered("Score %d     %s" % [game.score, best], 370, 32, GOLD)
			_centered("Vehicles stopped: %d     Visitors hurt: %d" % [game.stopped, game.hurt], 410, 22, Color.WHITE)
			_centered("Press Enter to keep going for a higher score", 490, 26, Color.WHITE)
			_draw_key_hints()
		Game.State.OVER:
			_dim()
			_centered("Game over", 260, 64, Color("ff6b6b"))
			_centered(game.end_reason, 310, 24, Color.WHITE)
			var best := "New record!" if game.is_record else "Best %d" % game.best
			_centered("Score %d     %s" % [game.score, best], 375, 32, GOLD)
			_centered("Wave %d, vehicles stopped: %d" % [game.wave, game.stopped], 415, 22, Color.WHITE)
			_centered("Press Enter to try again", 490, 26, Color.WHITE)
			_draw_key_hints()


func _draw_break() -> void:
	draw_rect(Rect2(0, 330, 1280, 100), Color(0, 0, 0, 0.65))
	if game.wave == 0:
		_centered("Get ready!", 392, 34, GOLD)
		return
	_centered("Wave %d cleared!  +%d" % [game.wave, Game.WAVE_BONUS], 374, 34, GOLD)
	var back := "One visitor is" if game.recovered == 1 else "%d visitors are" % game.recovered
	back = back + " back on their feet" if game.recovered > 0 else ""
	if game.flawless:
		var line := "Nobody was hurt!  +%d     %s" % [Game.FLAWLESS_BONUS, back]
		_centered(line.strip_edges(), 412, 24, Color("7be495"))
	else:
		_centered(back, 412, 24, Color.WHITE)


func _draw_status() -> void:
	draw_rect(Rect2(0, 0, 1280, 44), Color(0.05, 0.07, 0.13, 0.85))
	var wave := maxi(game.wave, 1)
	_text(("Wave %d/%d" % [wave, Game.LAST_WAVE]) if wave <= Game.LAST_WAVE else "Wave %d" % wave, 20, 30, 22, Color.WHITE)
	_text("Score %d" % game.score, 160, 30, 22, GOLD)
	_text("Bollard", 400, 30, 22, Color.WHITE)
	var ratio := game.bollard.integrity / Bollard.MAX_INTEGRITY
	draw_rect(Rect2(490, 14, 200, 16), Color(1, 1, 1, 0.2))
	draw_rect(Rect2(490, 14, 200 * ratio, 16), Color("ff4d4d").lerp(Color("7be495"), ratio))
	_text("Visitors hurt %d/%d" % [game.hurt, Game.MAX_HURT], 750, 30, 22,
		Color("ff6b6b") if game.hurt >= Game.MAX_HURT - 3 else Color.WHITE)
	_text("Best %d" % maxi(game.best, game.score), 1100, 30, 22, Color.WHITE)


func _draw_title() -> void:
	_dim()
	_centered("Protect the Christmas Market", 210, 60, GOLD)
	_centered("Islamist terrorists are trying to ram vehicles into the crowd.", 270, 24, Color.WHITE)
	_centered("You are a concrete bollard. Hold out for %d waves, until Christmas Eve." % Game.LAST_WAVE, 302, 24, Color.WHITE)
	_centered("Move with WASD or the arrow keys", 360, 24, Color.WHITE)
	_centered("Hold Space to plant yourself. Do it right before impact and it repairs you!", 394, 24, Color.WHITE)
	_centered("Arrows show where vehicles will come from, and light up until they arrive", 428, 24, Color.WHITE)
	_centered("Big red arrows mean a truck: only a planted bollard stops it", 462, 24, Color("ffb3a8"))
	_centered("Mulled wine repairs you, gingerbread hearts bring back hurt visitors", 496, 24, Color.WHITE)
	_centered("Press Enter to start", 560, 32, GOLD)
	if game.best > 0:
		_centered("Best score: %d" % game.best, 600, 22, Color.WHITE)
	_draw_key_hints()


func _draw_key_hints() -> void:
	var hints := "M  sound %s        F11  full screen" % ("on" if game.muted else "off")
	if game.state == Game.State.TITLE:
		hints = "Esc  pause        %s        Gamepad: left stick or D-pad, A plants, Start" % hints
	_centered(hints, 690, 18, Color(1, 1, 1, 0.65))


func _dim() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.1, 0.78))


func _text(text: String, x: float, y: float, font_size: int, color: Color) -> void:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _centered(text: String, y: float, font_size: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 1280, font_size, color)
